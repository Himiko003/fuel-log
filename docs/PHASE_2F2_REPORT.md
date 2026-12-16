# Phase 2F.2 - Garasi dan Pemilihan Kendaraan

## Hasil implementasi

Tab Garasi menampilkan jumlah kendaraan nonarsip, akses Mode Tema pada header, tombol Tambah Kendaraan, dan satu kartu kendaraan aktif berwarna Deep Forest. Kartu memuat siluet sesuai tipe kendaraan, nama, brand/model yang tersedia, odometer, jenis BBM, dan kapasitas tangki jika tercatat. Kendaraan lain tampil pada daftar lazy dengan key berbasis ID dan tombol Jadikan aktif. Judul daftar disembunyikan saat hanya ada satu kendaraan.

Daftar arsip dibuka melalui kartu dengan jumlah arsip reaktif. Modal baca-saja memuat identitas dan status Diarsipkan, kondisi kosong, serta retry untuk kegagalan pemuatan. Daftar utama menangani loading dan retry secara mandiri. Jika semua kendaraan diarsipkan, layar menampilkan kondisi tanpa kendaraan aktif.

GarageScreen meneruskan pilihan ke ActiveVehicleIdNotifier Phase 2F.1. Hanya satu permintaan dari Garasi berjalan sekaligus. Tombol menampilkan status sementara dan kembali dapat dipakai setelah operasi selesai. Pesan kegagalan dapat dibaca pembaca layar, lalu pengguna dapat mencoba lagi. Hero dan tab lain membaca activeVehicleProvider, sementara locked vehicle ID saat Quick Add tetap ditentukan oleh form existing.

Tambah Kendaraan memakai VehicleSetupScreen lewat rute existing. Form menyimpan kendaraan dengan repository existing, memilihnya, lalu kembali ke Beranda sesuai kontrak rute. Flag onboarding tetap memakai alur existing. Mode Tema menggunakan themeModeProvider yang sama melalui dialog Sistem, Terang, dan Gelap.

## Cakupan QA

Matriks widget mencakup 320, 360, 390, 430, dan 1200 dp, skala teks 1,0x dan 1,25x serta tema terang/gelap. Assert mencakup nama panjang, odometer 9.876.543.210 km, tombol seleksi minimal 48 x 48 dp dan daftar arsip. Tes tambahan mencakup daftar 27 kendaraan, kondisi kosong, arsip reaktif, loading/error/retry, kegagalan seleksi, ketukan cepat, persisten pilihan, tema, dan registrasi dari Garasi. Tes lintas tab dengan dua kendaraan nonarsip dan satu kendaraan arsip memeriksa Beranda, Aktivitas, Analitik dan form BBM dari Quick Add.

## Berkas

- Baru: test/features/garage/presentation/garage_screen_test.dart dan laporan ini.
- Diubah: lib/features/garage/presentation/garage_screen.dart, test/widget_test.dart, dan docs/IMPLEMENTATION_PLAN.md.
- Skill: using-agent-skills, spec-driven-development, frontend-ui-engineering, incremental-implementation, test-driven-development, code-review-and-quality, documentation-and-adrs, antislop-ui, antislop-layoutmobile, antislop-human, antislop-copywriting.

Schema v2, kontrak preferensi, branding dan bottom navigation dipertahankan. Daftar arsip pada fase ini baca-saja. Edit, detail kendaraan serta aksi archive/restore UI berada di luar fase ini. Build dan UAT Android tidak dijalankan pada Phase 2F.2.

## Verifikasi otomatis

- dart format lib test memeriksa 108 file.
- flutter analyze --no-pub melaporkan 0 issue.
- flutter test --no-pub lulus 163/163, termasuk 134 baseline dan 29 tes widget Garasi baru.
- Tes navigasi baseline kini memeriksa kartu aktif dan jumlah kendaraan pada tab Garasi. Tahap RED gagal pada placeholder lama sebelum implementasi.
- git diff --check lulus dengan peringatan konversi LF/CRLF.

## Build dan runtime

- flutter build web --no-pub lulus dan menghasilkan build/web.
- Smoke test T3 Preview lulus di profil privat pada origin loopback terisolasi. Garasi kosong menampilkan 0 kendaraan. Onboarding membuat Mobil Uji, kemudian tombol di Garasi menambahkan Motor Uji melalui form existing. Jadikan aktif memindahkan Mobil Uji ke kartu aktif dan Aktivitas menampilkan Mobil Uji. Modal arsip menampilkan keadaan kosong. Setelah memilih tema Terang, refresh halaman desktop mempertahankan tema terang, pilihan Mobil Uji, dan jumlah dua kendaraan.
- Arsip berisi data, kegagalan selection, dan matriks layar/tema diperiksa melalui tes widget. Profil browser smoke test hanya berisi kendaraan nonarsip.

**GO menuju Phase 2F.3 setelah persetujuan pengguna.**
