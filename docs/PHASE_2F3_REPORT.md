# Phase 2F.3 - Detail, Form, dan Arsip Kendaraan

## Navigasi dan lifecycle

Kartu Garasi menuju detail berdasarkan ID. Detail menampilkan identitas, tipe, status lifecycle, metadata yang tersedia, odometer awal dan terkini, serta tanggal registrasi. Ringkasan Sepanjang riwayat memakai AnalyticsRepository dengan ID route dan periode allDates. Riwayat memakai ActivityRepository dan kartu transaksi existing. Pengambilan data detail tidak mengubah pilihan aktif atau filter Aktivitas.

Kendaraan arsip bisa dibuka dari daftar arsip. Riwayatnya tampil dalam mode baca-saja dan kartu transaksi tidak membuka aksi edit/hapus. Route detail transaksi memeriksa row kendaraan secara reaktif, dan route edit juga memeriksa arsip sebelum memakai transaksi yang diberikan sebagai payload. Aksi hapus dari dialog lama memeriksa ulang ketersediaan kendaraan setelah konfirmasi.

Archive dan restore memakai konfirmasi dengan nama kendaraan. Tombol menolak permintaan ganda selama dialog atau operasi berlangsung. Archive mempertahankan histori, odometer, dan reminder. Setelah archive atau restore, daftar dan pilihan aktif mengikuti provider Phase 2F.1. Kendaraan yang tersedia paling lama dipilih bila diperlukan, dengan ID sebagai pemecah seri. Bila hanya ada kendaraan arsip saat startup, Splash membuka Garasi.

## Tambah dan edit

Registrasi tambahan dari Garasi menggunakan form existing dan kembali ke Garasi setelah insert berhasil. Pilihan kendaraan aktif yang masih tersedia tetap dipertahankan. Jika belum ada pilihan valid, rekonsiliasi Phase 2F.1 menangani fallback. First-launch tetap menuju Beranda.

Edit memakai form yang sama dengan metadata terisi. Odometer awal dan terkini hanya dapat dibaca di form ini. Simpan tanpa perubahan menutup form tanpa UPDATE. Navigasi kembali meminta konfirmasi jika ada draft. Isian dipertahankan saat simpan gagal. Row kendaraan harus masih nonarsip saat UPDATE; perubahan status saat form terbuka mengganti form dengan pesan pemulihan. Metadata tidak menulis ulang histori atau odometer.

## Berkas dan skill

- Baru: lib/features/garage/presentation/vehicle_detail_screen.dart, test/features/garage/presentation/vehicle_detail_screen_test.dart, dan laporan ini.
- Diubah: app_routes.dart, app_router.dart, vehicle_repository.dart, garage_screen.dart, vehicle_setup_screen.dart, splash_screen.dart, transaction_detail_screen.dart, garage_screen_test.dart, IMPLEMENTATION_PLAN.md dan ARCHITECTURE.md.
- Skill: using-agent-skills, spec-driven-development, constraint-driven-development, frontend-ui-engineering, incremental-implementation, test-driven-development, code-review-and-quality, security-and-hardening, documentation-and-adrs, antislop-ui, antislop-layoutmobile, antislop-human, antislop-copywriting.

Schema Drift tetap v2. Build release dan UAT Android dijadwalkan di Phase 2F.4.

## Verifikasi otomatis

- dart format lib test memeriksa 110 file.
- flutter analyze --no-pub lulus dengan 0 issue.
- flutter test --no-pub lulus 190/190, termasuk 163 baseline dan 27 tes baru. Tes registrasi Garasi existing kini juga memeriksa bahwa pilihan aktif dipertahankan.
- Tes mencakup ID invalid/hilang, histori dan ringkasan per ID, perlindungan route transaksi arsip, validasi edit, no-op, draft guard, archive cancel, archive aktif/nonaktif/terakhir, restore, pelestarian histori, dan penolakan update setelah archive. Suite baseline mencakup isolasi provider lintas tab, reminder dan transaksi, pencegahan transaksi baru untuk arsip, serta kegagalan penyimpanan preferensi.
- Matriks detail dan form edit lulus pada 320, 360, 390, 430, dan 1200 dp. Kombinasi memakai skala teks 1,0x/1,25x dan kedua tema. Tes menggulir layar hingga aksi tampil dan dapat dijangkau.
- Uji awal menemukan dua kondisi yang diperbaiki: Splash perlu membuka Garasi saat semua kendaraan diarsipkan, dan BackButton form perlu memakai Navigator untuk mendeteksi stack tampilan. Tes widget diperbarui agar menggulir daftar lazy sebelum memeriksa konten di luar viewport.
- git diff --check lulus dengan peringatan LF/CRLF.

## Build dan runtime

- flutter build web --no-pub lulus dari source final dan menghasilkan build/web.
- Smoke test T3 Preview menjalankan onboarding, registrasi satu kendaraan uji, pembaruan nama, konfirmasi arsip, dan akses histori baca-saja pada build kandidat. Setelah memuat ulang build final, Splash langsung membuka Garasi dengan 0 tersedia dan 1 arsip. Pemulihan dari daftar arsip mengembalikan kendaraan ke hero aktif dan menurunkan jumlah arsip ke 0.
- Histori browser pada smoke test belum berisi transaksi. Perilaku histori dengan transaksi serta penolakan rute edit langsung diperiksa melalui widget test. Matriks lebar/tema juga diperiksa lewat widget test. APK dan perangkat Android belum diuji untuk Phase 2F.3.

**GO menuju Phase 2F.4 setelah persetujuan pengguna.**
