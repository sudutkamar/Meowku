# Worklog — Rotasi Mingguan Persisten (2026-12-15)

## Masalah

Aturan petugas disimpan dengan `end_date` sekitar 30 hari. Saat occurrence baru dibuat setelah batas tersebut, query rotasi tidak menemukan aturan aktif sehingga petugas dapat kembali ke snapshot lama atau kosong. Dashboard juga membaca `schedule_occurrences` langsung, bukan resolver assignment dinamis.

## Perubahan

- Menambahkan migration `20261215000100_persistent_weekly_schedule_rotation.sql`.
- Menjadikan rotasi sebagai pola weekday ISO (Senin=1 sampai Minggu=7) yang berulang tanpa batas sampai diubah.
- Mengkanonisasi `end_date` konfigurasi aktif ke `9999-12-31` untuk kompatibilitas schema/export lama.
- Menyamakan resolver, generator occurrence, save rotation, repair, dan dashboard pada aturan yang sama.
- Histori occurrence masa lalu/archived tetap memakai snapshot immutable; override manual hanya untuk hari ini/masa depan.
- Menghapus field UI “Sampai” yang sebelumnya memberi kesan rotasi berhenti setelah 30 hari.
- Menambahkan regression tests pada `tests/domain/weekly-rotation-persistence.test.mjs`.

## Verifikasi

- `npm test` sebelum perubahan: PASS, 185 test.
- Visual QA screenshot: NOT RUN pada fase ini.
- Local Supabase migration/integration: BLOCKED; `supabase status` gagal menulis telemetry ke `C:\Users\cgnscr\.supabase\telemetry.json` (EPERM). Tidak ada reset database atau perubahan project remote.
- Typecheck: PASS.
- Lint contract: PASS.
- Test pasca-perubahan: satu contract assertion sudah diperbarui agar memverifikasi filter archived/inactive di RPC database setelah dashboard dipindahkan dari query snapshot langsung.
- Build: PASS.

## Status fase

PASS untuk kode, contract test, typecheck, lint, dan build. BLOCKED untuk eksekusi migration/integration pada Supabase lokal karena kendala telemetry CLI; tidak ada klaim PASS untuk verifikasi database runtime.
