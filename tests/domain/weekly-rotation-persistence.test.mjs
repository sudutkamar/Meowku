import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(path, 'utf8');
const migration = read('supabase/migrations/20261215000100_persistent_weekly_schedule_rotation.sql');

test('weekly rotation persists across month boundaries and stays weekday-based', () => {
  assert.match(migration, /end_date = date '9999-12-31'/i);
  assert.match(migration, /r\.start_date <= local_date/);
  assert.doesNotMatch(migration, /r\.end_date >= local_date/);
  assert.match(migration, /extract\(isodow from local_date\)::smallint/);
  assert.match(migration, /rotation_mode.*weekly/);
});

test('future generation and save repair use the same perpetual rotation rule', () => {
  assert.match(migration, /rotation_row\.start_date <= candidate\.local_date::date/);
  assert.match(migration, /o\.local_date >= rotation\.start_date/);
  assert.match(migration, /o\.completed_at is null/);
  assert.match(migration, /o\.archived_at is null/);
});

test('history stays immutable before one-off overrides are resolved', () => {
  const historyGuard = migration.indexOf('if archived_at is not null or local_date < v_today then');
  const manualLookup = migration.indexOf('select o.manual_assignee_id');
  assert.ok(historyGuard >= 0 && manualLookup > historyGuard);
});

test('settings explains that the rotation repeats weekly', () => {
  const panel = read('src/features/members/ScheduleRotationPanel.tsx');
  assert.match(panel, /Rotasi mingguan otomatis/);
  assert.match(panel, /berulang setiap minggu/);
  assert.doesNotMatch(panel, /nextMonthDate/);
});

test('dashboard reads today assignments through the dynamic occurrence RPC', () => {
  const dashboard = read('src/features/dashboard/useDashboard.ts');
  assert.match(dashboard, /household_schedule_occurrences/);
  assert.doesNotMatch(dashboard, /from\(['"]schedule_occurrences['"]\)\.select/);
});
