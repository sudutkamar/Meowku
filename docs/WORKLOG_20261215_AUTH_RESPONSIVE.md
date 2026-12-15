# Worklog — Polish Login dan Responsif Mobile (2026-12-15)

## Masalah

Halaman login terlihat datar dan kurang memiliki hierarki visual. Pada layar sempit, layout split berisiko membuat form sulit dibaca atau menimbulkan overflow horizontal.

## Perubahan

- Memoles `src/features/auth/AuthPage.tsx` dengan struktur visual yang lebih jelas: brand mark, kicker, manfaat, security note, status ruang, ikon field, toggle visibility password, action group, dan privacy note.
- Mengganti styling login pada `src/auth-polish.css` dengan komposisi warm cream/orange dan brown hero yang tetap mengikuti logo serta ilustrasi Meowku yang sudah ada.
- Menambahkan breakpoint tablet/mobile: layout menjadi satu kolom, padding mengikuti safe area, label helper disederhanakan, action link menumpuk, dan input memakai `min-width: 0` untuk mencegah clipping.
- Memperbarui `tests/ui/scroll-overflow.test.mjs` dengan contract test untuk kontrol login dan safeguards viewport sempit.

Screenshot referensi dipakai sebagai acuan komposisi dan nuansa, bukan sebagai background atau sumber data.

## Verifikasi

- Visual QA localhost: PASS pada viewport mobile 390×844 dan desktop 1440×900.
- Mobile QA: effective viewport browser 355px; `scrollWidth` 341px, sehingga tidak ada horizontal overflow. Hero, card, footer, dan toggle password dapat digunakan; konten panjang tetap dapat discroll vertikal.
- Desktop QA: effective viewport browser 1309×818; `scrollWidth` 1295px. Shell dan form berada dalam viewport tanpa konten terpotong.
- `npm run typecheck`: PASS.
- `npm run lint`: PASS — contract lint lulus untuk 80 file source.
- `npm test`: PASS — 191 test.
- `npm run build`: PASS — Vite berhasil mentransformasi 1840 module.
- Tidak ada perubahan pada alur Supabase Auth, sumber data bisnis, atau kredensial. Tidak ada deploy internet.

## Catatan bug/keputusan

- Preferensi tema yang tersimpan membuat visual QA browser menampilkan tema gelap; override dark theme tetap diuji lewat screenshot dan contract test warna hero.
- Overflow vertikal pada halaman login adalah perilaku yang disengaja agar layar pendek tetap bisa mengakses seluruh form; horizontal overflow dicegah.

## Status fase

PASS untuk polish UI, responsif mobile, visual QA localhost, typecheck, lint, test suite, dan build.

## Follow-up — Kontras teks (2026-12-15)

Screenshot QA menemukan global light-theme typography rule yang lebih spesifik mengubah brand dan catatan hero menjadi hitam di atas gradient cokelat. `src/auth-polish.css` sekarang memiliki contrast lock khusus untuk brand, judul catatan, dan detail catatan hero.

- Light theme: brand dan seluruh catatan hero terbaca terang; warna form tetap gelap di atas surface terang.
- Mobile 390×844: effective viewport 355px, `scrollWidth` 341px; tidak ada overflow horizontal dan seluruh teks tetap terlihat.
- Desktop 1440×900: effective viewport 1309px, `scrollWidth` 1295px; tidak ada teks hero hitam yang tersisa.
- Regression contract test diperluas untuk mengunci warna brand dan catatan hero.

Status follow-up: PASS untuk kontras teks dan visual QA light theme.

## Follow-up — Desktop scroll (2026-12-15)

Overflow desktop diperbaiki dengan padding vertikal khusus untuk breakpoint dua kolom (`min-width: 1101px`). Layout tablet/mobile tetap menggunakan `overflow-y: auto` karena hero dan form sengaja ditumpuk.

- Desktop 1440×900: effective viewport 1309×818, document `scrollHeight` 818 dan `clientHeight` 818; tidak ada scroll kosong.
- Mobile 390×844: effective viewport 355×767, document `scrollHeight` 1255 dan `clientHeight` 767; scroll tetap tersedia untuk konten yang memang lebih tinggi dari layar.
- Horizontal: mobile `scrollWidth` 341 dan `clientWidth` 341; tidak ada clipping.

Status follow-up: PASS untuk desktop fit dan mobile vertical scrolling.

Final verification after scroll fix: `npm run typecheck` PASS, `npm run lint` PASS, `npm test` PASS (192 test), `npm run build` PASS (1840 module), dan `git diff --check` tidak menemukan whitespace error.

## Follow-up — Decorative overflow (2026-12-15)

Audit lanjutan menemukan sumber scroll kosong yang tersisa: pseudo-element dekorasi `auth-page::before` menggunakan rotasi dengan posisi keluar batas, sehingga area dekorasi ikut dihitung sebagai tinggi dokumen. Posisi dekorasi sekarang diberi inset responsif agar seluruh bounding box tetap berada dalam halaman.

- Desktop 1880×918: document `scrollHeight` 918 = `clientHeight` 918; body overflow dikunci tanpa memengaruhi form.
- Mobile 390×844: document `scrollHeight` 1183 karena konten hero + form memang lebih tinggi dari viewport; tidak ada area dekorasi kosong tambahan.
- Mobile horizontal: `scrollWidth` 375 = `clientWidth` 375.
- Tidak ada aksi logout atau perubahan session Auth yang dilakukan. Audit memakai port dev berbeda; Supabase memang menyimpan session per-origin sehingga port berbeda terlihat sebagai session baru.

Status follow-up: PASS untuk sumber overflow dekoratif dan verifikasi session safety.

Final verification after decorative-boundary fix: `npm run typecheck` PASS, `npm run lint` PASS, `npm test` PASS (192 test), dan `npm run build` PASS (1840 module).
