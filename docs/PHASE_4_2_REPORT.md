# Phase 4.2 — Pengelolaan pengingat

## Implementasi

Beranda menampilkan pengingat yang paling relevan untuk kendaraan aktif. Kartu, tombol lihat semua, dan ikon pengingat membuka rute yang membawa ID kendaraan. Detail kendaraan di Garasi membuka daftar untuk kendaraan pada rute tersebut. Navigasi utama tetap empat tab. Rute detail, edit, dan penyelesaian memeriksa identitas kendaraan dan pengingat.

Daftar menampilkan odometer, jumlah per kelompok, pengingat yang perlu perhatian, pengingat mendatang, dan pengingat lainnya. Prioritas domain berurutan dari terlambat, jatuh tempo, mendekati jatuh tempo, lalu mendatang. Jika prioritas sama, ID pengingat menentukan urutan. Target tanggal dan kilometer tetap terlihat sebagai ukuran terpisah. Detail menyediakan edit, nonaktifkan, aktifkan, hapus dengan konfirmasi, dan pencatatan servis. Kendaraan arsip tetap dapat membuka daftar dan detail dalam mode baca.

Form tambah dan edit berbagi komponen. Contoh nama mengikuti jenis kendaraan, dan nama kustom tersedia. Date picker berbahasa Indonesia. Target masa lalu dapat disimpan. Pengingat gabungan mengikuti target yang tercapai lebih dulu. Pengulangan dapat diatur dalam hari, kilometer, atau keduanya sesuai tipe pengingat. Perubahan yang belum disimpan dapat dikonfirmasi sebelum keluar. Edit yang identik melewati penulisan. Snapshot edit melindungi perubahan siklus dari form lama. Form mempertahankan input saat operasi simpan gagal.

Catat perawatan membuka form servis dengan kendaraan dan snapshot pengingat terkunci. Nama diprefill, kategori memakai preset ketika judul cocok, dan pengguna mengisi data servis aktual termasuk biaya Rp0. Pembuatan servis, rekonsiliasi odometer, dan penyelesaian pengingat masuk dalam satu transaksi Drift. Jika snapshot berubah atau penyelesaian gagal, perubahan servis dan odometer ikut dibatalkan. Pada pengingat berulang, domain menetapkan target berikutnya dari tanggal dan odometer servis aktual. Pengingat sekali jalan berpindah ke selesai.

Aplikasi menyegarkan proyeksi tanggal saat kembali ke foreground. Satu timer menuju tengah malam lokal berjalan ketika aplikasi aktif dan dibatalkan saat aplikasi keluar dari foreground atau root widget dilepas. Perubahan odometer memicu evaluasi melalui stream Drift.

## File dan skill

- Rute dan lifecycle ada di `lib/app/app.dart`, `lib/app/router/app_router.dart`, dan `lib/app/router/app_routes.dart`.
- Integrasi Beranda, Garasi, dan servis ada di `home_screen.dart`, `upcoming_maintenance_card.dart`, `vehicle_detail_screen.dart`, dan `add_service_screen.dart`.
- Reminder menambah `reminder_screen.dart`, `reminder_form_screen.dart`, dan `reminder_widgets.dart`. Repository pengingat, domain jadwal, dan provider pengingat diperluas dari Phase 4.1.
- Tes baru ada di `test/features/reminders/presentation/reminder_flow_test.dart`. Roadmap dan arsitektur turut diperbarui.

Skill yang diterapkan mencakup `using-agent-skills`, `spec-driven-development`, `frontend-ui-engineering`, `incremental-implementation`, `test-driven-development`, `code-review-and-quality`, `security-and-hardening`, `documentation-and-adrs`, `antislop-ui`, `antislop-layoutmobile`, `antislop-human`, dan `antislop-copywriting`.

## Verifikasi

- `dart format lib test`, `flutter analyze --no-pub` (0 isu), dan `git diff --check` lulus. Pemeriksaan whitespace juga mencakup file untracked.
- Suite penuh `flutter test --no-pub --reporter expanded` lulus 245/245 dengan 0 gagal. Ke-216 tes baseline dipertahankan. Dua tes validasi kalender dijalankan kembali setelah memperketat pemeriksaan pesan inline dan keduanya lulus.
- Matrix widget daftar pengingat mencakup 320, 360, 390, 430, dan 1200 dp dalam mode terang dan gelap pada skala teks 1,0× dan 1,25×. Skenario form tanggal dan gabungan diuji pada 320 dp, skala 1,25×, dan mode gelap.
- Perubahan awal penempatan tombol pengingat menggeser aksi arsip dan memicu dua kegagalan tes Garasi. Posisi aksi lama dipertahankan dengan meletakkan akses pengingat setelah aksi lifecycle. Suite final mengonfirmasi regresi tersebut tanpa perubahan pada assertion baseline.
- `flutter build web --no-pub` lulus termasuk Wasm dry run. Build JavaScript dari source final juga lulus dengan `flutter build web --no-pub --no-wasm-dry-run --output build/phase42_web_qa`.
- Smoke test Chromium menggunakan profil incognito di origin lokal khusus. Onboarding membuat Mobil Smoke QA, akses dari Beranda membuka daftar kosong, dan pengingat 1.200 km tampil sebagai mendekati jatuh tempo pada odometer 1.000 km. Penyelesaian melalui servis Rp0 mengubah pengingat menjadi selesai dan menambah satu transaksi. Akses dari detail kendaraan di Garasi membuka pengingat yang sama. Build final dimuat ulang pada origin dan profil yang sama, lalu posisi tombol final dan status pengingat yang tersimpan dikonfirmasi dari Garasi.
- Percobaan tes terfokus yang berjalan bersamaan dengan suite penuh sempat berbenturan pada `sqlite3.dll` di Windows. Putaran lanjutan dijalankan tanpa dua proses tes Flutter bersamaan.

## Keterbatasan

- Schema v2 menyimpan penyelesaian terakhir. Pengulangan memakai hari atau kilometer. Edit atau hapus catatan servis setelah selesai tidak menghitung ulang pengingat karena schema tidak menyimpan tautan permanen.
- Penjadwalan dan izin notifikasi Android menunggu Phase 4.3. APK release di luar cakupan Phase 4.2.

**Phase 4.2 COMPLETED. GO menuju Phase 4.3 setelah persetujuan pengguna.**
