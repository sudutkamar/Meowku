-- Weekly rotation is a recurring household rule, not a one-month batch.
-- The weekday mapping is stable across week and month boundaries:
-- ISO Monday = 1 ... Sunday = 7. Existing completed/archived/past
-- occurrences remain immutable snapshots.

-- Keep the legacy end_date column for compatibility with existing clients and
-- exports, but make every active rotation effectively perpetual.
update public.household_schedule_rotations
set end_date = date '9999-12-31', updated_at = now()
where is_active and end_date < date '9999-12-31';

create or replace function public.effective_assignee_for_occurrence(
  occurrence_id uuid,
  p_household_id uuid,
  local_date date,
  completed_at timestamptz,
  archived_at timestamptz,
  frozen_assignee_id uuid,
  frozen_assigned_to uuid
) returns table (assignee_id uuid, assigned_to uuid)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare
  v_today date;
  v_manual_id uuid;
  v_rotation public.household_schedule_rotations;
  v_day public.household_schedule_rotation_days;
  v_assignee public.household_assignees;
begin
  select (now() at time zone coalesce(nullif(h.timezone, ''), 'Asia/Jakarta'))::date
    into v_today
  from public.households h
  where h.id = p_household_id;

  -- Past and archived history must never be rewritten by a current rotation.
  if archived_at is not null or local_date < v_today then
    return query select frozen_assignee_id, frozen_assigned_to;
    return;
  end if;

  -- A deliberate one-off reassignment wins for today/future only.
  select o.manual_assignee_id
    into v_manual_id
  from public.schedule_occurrences o
  where o.id = occurrence_id
    and o.household_id = p_household_id;

  if v_manual_id is not null then
    select *
      into v_assignee
    from public.household_assignees a
    where a.id = v_manual_id
      and a.household_id = p_household_id
      and a.is_active;
    if v_assignee.id is not null then
      return query select v_assignee.id, v_assignee.linked_user_id;
      return;
    end if;
  end if;

  -- There is one active weekly rule per household. Its start date is the
  -- activation date; end_date is deliberately ignored for recurrence.
  select r.*
    into v_rotation
  from public.household_schedule_rotations r
  where r.household_id = p_household_id
    and r.is_active
    and r.start_date <= local_date
  order by r.start_date desc, r.updated_at desc
  limit 1;

  if v_rotation.id is null then
    return query select frozen_assignee_id, frozen_assigned_to;
    return;
  end if;

  select d.*
    into v_day
  from public.household_schedule_rotation_days d
  where d.rotation_id = v_rotation.id
    and d.weekday = extract(isodow from local_date)::smallint;

  if v_day.assignee_id is null then
    return query select frozen_assignee_id, frozen_assigned_to;
    return;
  end if;

  select *
    into v_assignee
  from public.household_assignees a
  where a.id = v_day.assignee_id
    and a.household_id = p_household_id
    and a.is_active;

  if v_assignee.id is null then
    return query select frozen_assignee_id, frozen_assigned_to;
    return;
  end if;

  return query select v_assignee.id, v_assignee.linked_user_id;
end;
$$;

-- Recreate generation so newly materialized rows after a month boundary use
-- the same weekday rule instead of becoming unassigned after end_date.
create or replace function public.generate_schedule_occurrences(
  requested_household_id uuid,
  range_start date,
  range_end date
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  inserted_count integer := 0;
begin
  if auth.uid() is null or not public.is_household_member(requested_household_id) then
    raise exception 'household_access_denied';
  end if;
  if range_end < range_start or range_end - range_start > 3660 then
    raise exception 'invalid_date_range';
  end if;

  insert into public.schedule_occurrences as occurrence
    (schedule_id, household_id, target_key, slot_id, local_date, scheduled_at, assigned_to, assignee_id)
  select
    schedule_row.id,
    schedule_row.household_id,
    coalesce(target_row.target_key, 'household'),
    slot_row.id,
    candidate.local_date::date,
    ((candidate.local_date::date::text || ' ' || slot_row.local_time::text)::timestamp
      at time zone coalesce(nullif(schedule_row.timezone, ''), 'Asia/Jakarta')),
    rotation_assignee.linked_user_id,
    rotation_assignee.id
  from public.schedules schedule_row
  join public.schedule_slots slot_row
    on slot_row.schedule_id = schedule_row.id
   and slot_row.is_active
  left join public.schedule_targets target_row
    on target_row.schedule_id = schedule_row.id
   and target_row.is_active
  cross join lateral generate_series(range_start, range_end, interval '1 day') as candidate(local_date)
  left join public.household_schedule_rotations rotation_row
    on rotation_row.household_id = schedule_row.household_id
   and rotation_row.is_active
   and rotation_row.start_date <= candidate.local_date::date
  left join public.household_schedule_rotation_days rotation_day
    on rotation_day.rotation_id = rotation_row.id
   and rotation_day.weekday = extract(isodow from candidate.local_date::date)::smallint
  left join public.household_assignees rotation_assignee
    on rotation_assignee.id = rotation_day.assignee_id
   and rotation_assignee.is_active
  where schedule_row.household_id = requested_household_id
    and schedule_row.status = 'active'
    and schedule_row.is_active
    and public.schedule_is_due(schedule_row, candidate.local_date::date)
  on conflict (schedule_id, target_key, local_date, slot_id) do update
    set scheduled_at = excluded.scheduled_at,
        assignee_id = excluded.assignee_id,
        assigned_to = excluded.assigned_to
  where occurrence.completed_at is null
    and occurrence.archived_at is null
    and occurrence.local_date >= (
      now() at time zone coalesce(
        nullif((select h.timezone from public.households h where h.id = occurrence.household_id), ''),
        'Asia/Jakarta'
      )
    )::date;

  get diagnostics inserted_count = row_count;
  return inserted_count;
end;
$$;

-- Save the weekly pattern and repair all incomplete today/future occurrences.
-- end_date_value remains accepted so older clients keep working; the stored
-- value is canonicalized to 9999-12-31 and is not used for recurrence.
create or replace function public.save_household_schedule_rotation(
  requested_household_id uuid,
  start_date_value date,
  end_date_value date,
  days_value jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  rotation public.household_schedule_rotations;
  entry jsonb;
  weekday_value smallint;
  assignee_value uuid;
begin
  if public.household_role(requested_household_id) not in ('owner', 'admin') then
    raise exception 'schedule_rotation_admin_required';
  end if;
  if end_date_value < start_date_value then
    raise exception 'invalid_rotation_range';
  end if;
  if jsonb_typeof(coalesce(days_value, '[]'::jsonb)) <> 'array' then
    raise exception 'invalid_rotation_days';
  end if;

  for entry in select value from jsonb_array_elements(coalesce(days_value, '[]'::jsonb)) loop
    weekday_value := nullif(entry->>'weekday', '')::smallint;
    assignee_value := nullif(entry->>'assignee_id', '')::uuid;
    if weekday_value is null or weekday_value not between 1 and 7 or assignee_value is null then
      raise exception 'invalid_rotation_day';
    end if;
    if not exists (
      select 1
      from public.household_assignees a
      where a.id = assignee_value
        and a.household_id = requested_household_id
        and a.is_active
    ) then
      raise exception 'assignee_not_active';
    end if;
    if (
      select count(*)
      from jsonb_array_elements(coalesce(days_value, '[]'::jsonb)) other_entry
      where (other_entry->>'weekday')::smallint = weekday_value
    ) > 1 then
      raise exception 'duplicate_rotation_day';
    end if;
  end loop;

  insert into public.household_schedule_rotations
    (household_id, start_date, end_date, is_active, created_by, updated_by)
  values
    (requested_household_id, start_date_value, date '9999-12-31', true, auth.uid(), auth.uid())
  on conflict (household_id) do update set
    start_date = excluded.start_date,
    end_date = date '9999-12-31',
    is_active = true,
    updated_by = auth.uid(),
    updated_at = now()
  returning * into rotation;

  delete from public.household_schedule_rotation_days
  where rotation_id = rotation.id;

  for entry in select value from jsonb_array_elements(coalesce(days_value, '[]'::jsonb)) loop
    insert into public.household_schedule_rotation_days
      (rotation_id, weekday, user_id, assignee_id)
    select rotation.id, (entry->>'weekday')::smallint, a.linked_user_id, a.id
    from public.household_assignees a
    where a.id = (entry->>'assignee_id')::uuid;
  end loop;

  update public.schedule_occurrences o
  set assignee_id = d.assignee_id,
      assigned_to = a.linked_user_id
  from public.schedules s
  join public.households h on h.id = s.household_id
  join public.household_schedule_rotation_days d on d.rotation_id = rotation.id
  join public.household_assignees a on a.id = d.assignee_id
  where o.schedule_id = s.id
    and o.household_id = requested_household_id
    and o.completed_at is null
    and o.archived_at is null
    and d.weekday = extract(isodow from o.local_date)::smallint
    and o.local_date >= rotation.start_date
    and o.local_date >= (
      now() at time zone coalesce(nullif(h.timezone, ''), 'Asia/Jakarta')
    )::date;

  insert into public.audit_events
    (household_id, actor_id, action, entity_type, entity_id, metadata)
  values (
    requested_household_id,
    auth.uid(),
    'updated',
    'schedule_rotation',
    rotation.id,
    jsonb_build_object(
      'rotation_mode', 'weekly',
      'start_date', rotation.start_date,
      'end_date', rotation.end_date,
      'days', coalesce(days_value, '[]'::jsonb)
    )
  );

  return public.get_household_schedule_rotation(requested_household_id);
end;
$$;

-- Repair rows already generated beyond the old one-month boundary. This is
-- idempotent and only touches today/future unarchived rows.
do $$
declare
  h_id uuid;
begin
  for h_id in select h.id from public.households h loop
    perform public.repair_future_occurrence_assignments_internal(h_id);
  end loop;
end $$;

notify pgrst, 'reload schema';
