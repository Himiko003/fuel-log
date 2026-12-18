# Phase 2F - QA dan Penutupan Garasi

**Phase 2F.1, 2F.2, 2F.3, dan 2F.4 berstatus COMPLETED.**

## Audit awal

Main dan origin/main berada pada baseline 1963970 dengan working tree bersih saat audit dimulai. Cakupan mencakup onboarding, Garasi dan daftar arsip, pemilih kendaraan di tiga tab, pemilihan persisten dan pemulihan preferensi, detail/riwayat per ID, form, repository transaksi, dan aturan odometer.

### Temuan

| Severity | Temuan dan akar penyebab | Perbaikan |
| --- | --- | --- |
| Sedang | Route dan UI menolak edit/hapus ketika kendaraan terarsip, tetapi pemeriksaan UI dapat kedaluwarsa sebelum mutation. Repository edit tidak meminta kendaraan tersedia, dan DELETE hanya memeriksa ID transaksi serta kendaraan. Reproduksi awal mengembalikan 1 row terhapus saat expected 0. | Pemeriksaan arsip edit berjalan di transaksi Drift yang sama dengan operasi tulis. DELETE memakai predikat SQL bertipe untuk kendaraan nonarsip di statement yang sama. Fuel dan service row yang terarsip tetap dapat dibaca. |

Archive/restore pada repository hanya menulis status dan updatedAt. Metadata update memiliki predikat kendaraan nonarsip dan tidak membawa kolom ID, createdAt, atau odometer. Foreign key, pemilik transaksi, schema v2, lokasi database, dan preferensi existing dipertahankan. Archive bukan operasi penghapusan row.

## Skenario A-H dan sumber bukti

| Skenario | Cakupan suite otomatis |
| --- | --- |
| A. Onboarding dan registrasi | First launch ke Beranda, tambahan dari Garasi, pilihan aktif bertahan, kegagalan simpan pilihan saat registrasi. |
| B. Pergantian kendaraan | Garasi, scope Beranda/Aktivitas/Analitik, Quick Add dan ID terkunci, penolakan ketukan berulang, restart container, serta isolasi fixture tiga kendaraan. |
| C. Detail dan edit | ID eksplisit, ringkasan dan riwayat per ID, validasi, metadata tanpa perubahan, konfirmasi draf, kapasitas dan snapshot BBM, odometer read-only. |
| D. Archive nonaktif | Konfirmasi, pemisahan daftar, pilihan aktif bertahan, histori baca-saja. |
| E. Archive aktif | Fallback oldest createdAt/ID, ketiga tab ikut berubah, pemulihan saat persistensi gagal. |
| F. Archive terakhir | Pilihan null, tanpa kendaraan dummy, splash membuka Garasi, daftar arsip tersedia. |
| G. Restore | ID dan odometer sama, histori BBM/servis/reminder utuh, pilihan aktif valid bertahan, pencatatan berfungsi kembali. |
| H. Stale routes/forms | ID invalid/hilang, URL edit arsip ditolak, perubahan status saat edit metadata, create BBM/servis tertolak dan edit/delete transaksi arsip dilindungi di repository. |

## Dataset dan responsif

Dataset A mencakup odometer 52.000 -> 52.300 km, BBM Rp137.500, servis Rp150.000, total Rp287.500, 3 pengisian dan 2 servis. Volume pembelian 11 L dan harga rata-rata Rp12.500/L. Jarak tercatat 300 km. Interval full-to-full 250 km dengan konsumsi 6 L menghasilkan 41,6667 km/L dan Rp300/km.

Fixture terisolasi juga memakai kendaraan B dengan Rp75.000, dua pengisian dan 25 km/L. Kendaraan C terarsip memiliki Rp12.500 dan satu pengisian. Tes membandingkan total Dashboard, Activity, dan Analytics allDates (sumber ringkasan Vehicle Detail) dengan angka independen sebelum/sesudah edit, arsip dan pulih. Tes UI detail terpisah memeriksa nominal dan transaksi berdasarkan ID rute.

Matriks baseline Garasi dan detail/edit memeriksa 320, 360, 390, 430 dan 1200 dp, kedua tema, serta skala teks 1,0x dan 1,25x. Cakupan tambahan memeriksa akses tombol simpan dengan inset keyboard tersimulasi pada layar 320 dp. Inset keyboard dalam suite ini disimulasikan. Ringkasan penggunaan Android fisik tercatat pada bagian UAT.

## Performa

Daftar kendaraan dan histori memakai builder lazy. Provider detail/histori/statistik memakai family autoDispose sesuai ID. ActivityRepository menutup subscription Drift saat stream dibatalkan. Penulisan pilihan aktif berjalan serial dan direkonsiliasi terhadap kendaraan nonarsip. Suite final mengukur agregasi 10.000 observasi ke 165 bucket dalam 310 ms di memori. Pengukuran ini tidak mencakup I/O Drift, rendering, atau latensi pergantian kendaraan pada Android.

## Manual Android UAT (35/35 PASS)

Pengguna menjalankan dan mengonfirmasi manual UAT dengan APK Release Phase 2F.4 pada perangkat Android fisik. Agent mencatat hasil yang dilaporkan pengguna. Verifikasi fisik independen oleh agent tidak dilakukan.

| Area | Hasil yang dikonfirmasi pengguna |
| --- | --- |
| Pembaruan dan pelestarian data | Update in-place berhasil tanpa uninstall. Data kendaraan dan transaksi lama tetap tersimpan. Odometer dan pengeluaran tetap konsisten. |
| Operasi offline | Aplikasi berjalan dalam mode pesawat. |
| Pengelolaan kendaraan | Tambah, edit, pemilihan kendaraan aktif, dan penyimpanan pilihan berfungsi. Vehicle Detail dan statistik kendaraan konsisten. |
| Integrasi lintas fitur | Dashboard, Activity, Analytics, dan Quick Add mengikuti kendaraan aktif. |
| Arsip dan pemulihan | Arsip dan restore berfungsi. Riwayat arsip dapat dibaca. Setelah kendaraan terakhir diarsipkan, aplikasi dapat dibuka kembali untuk pemulihan. Seluruh histori tetap utuh setelah restore. |
| Tampilan dan stabilitas | Light Mode dan Dark Mode berfungsi. Pengguna tidak melaporkan crash, overflow, atau regresi selama UAT. |

## Backlog final hardening

- Verifikasi cold start web offline.
- Tinjau ketergantungan CanvasKit pada CDN di origin browser pengujian.
- Ukur performa rendering Android secara kuantitatif.
- Siapkan production signing pada Release Preparation. APK UAT memakai signing debug baseline.

Skill yang digunakan: using-agent-skills, code-review-and-quality, doubt-driven-development, test-driven-development, debugging-and-error-recovery, security-and-hardening, performance-optimization, frontend-ui-engineering, documentation-and-adrs, shipping-and-launch, antislop-ui, antislop-layoutmobile, antislop-human dan antislop-copywriting. Chrome DevTools MCP tidak tersedia.

## Browser runtime

T3 Preview menggunakan profil privat pada origin loopback baru. Onboarding tampil, lalu Motor QA dan Mobil QA dibuat lewat form Garasi. Penambahan Mobil QA mempertahankan Motor QA sebagai pilihan aktif. Jadikan aktif memilih Mobil QA, lalu BBM Rp50.000 dan servis Rp150.000 tersimpan pada kendaraan tersebut. Nama diubah menjadi Mobil QA Edit dan Detail masih menunjukkan dua transaksi Rp200.000.

Pembuatan fixture dan pengeditan dilakukan saat build web disiapkan. Build final dimuat ulang untuk verifikasi lifecycle. Setelah Mobil QA Edit diarsipkan, Motor QA menjadi fallback. Setelah Motor QA juga diarsipkan, refresh melalui Splash membuka Garasi tanpa kendaraan aktif dengan dua arsip dan tema terang yang tetap tersimpan. Restore Mobil QA Edit melalui modal arsip mengembalikan histori Rp50.000 dan Rp150.000 pada ID yang sama. Pada origin privat kedua yang bersih dengan build final, startup membuka onboarding. Registrasi kendaraan pertama membuka Beranda dan menampilkan kendaraan baru sebagai aktif. Alur yang sama juga lulus di widget test. CanvasKit teramati dari CDN dan origin uji tidak memiliki service worker pengendali. Cold start tanpa jaringan belum diverifikasi.

Tes keyboard mula-mula memeriksa hit test sebelum scroll fokus selesai. Pengujian akhir menunggu fokus dan menggulir scrollable form secara eksplisit dengan inset tetap aktif.

## Verifikasi teknis

| Pemeriksaan | Hasil | Exit code |
| --- | --- | ---: |
| dart format lib test | 110 file diperiksa | 0 |
| flutter analyze --no-pub | PASS, 0 issue | 0 |
| flutter test --no-pub | PASS, 193 lulus dan 0 gagal. Seluruh 190 tes baseline dan 3 tes tambahan lulus. | 0 |
| flutter build web --no-pub | PASS, build/web | 0 |
| git diff --check | PASS | 0 |

Browser Runtime **PASS** untuk smoke test transaksi, registrasi, edit, arsip, refresh, restore dan tema yang dicatat di atas. Cold start offline tetap backlog.

## APK dan keputusan rilis

Android APK Release **PASS**. flutter build apk --release --split-per-abi --no-pub keluar dengan kode 0. Peringatan versi SDK XML muncul saat build. apksigner dan aapt2 lulus untuk ketiga APK. Application ID com.fuellog.fuel_log, version name 1.0.0, versi proyek 1.0.0+2.

Sebelum build, APK ARM64 Phase 2E.4 diverifikasi langsung. Ukurannya 27.094.569 byte dengan version code 2002 dan SHA-256 file C4097FC1196769079711EA9572ED39FC220CB2AEE62000170828ED76D7A2B419. SHA-256 sertifikat ketiga APK baru cocok dengan APK lama dan keystore existing, cc4c63785cd06c97ca9e7c34348218d588d519ecc5ca843ac2f48d112c5e4e2d.

| ABI | Version code | Ukuran byte | File di build/app/outputs/flutter-apk |
| --- | ---: | ---: | --- |
| arm64-v8a | 2002 | 27.160.249 | app-arm64-v8a-release.apk |
| armeabi-v7a | 1002 | 24.897.023 | app-armeabi-v7a-release.apk |
| x86_64 | 4002 | 28.611.974 | app-x86_64-release.apk |

Update Compatibility **VERIFIED ON METADATA**. Package ID, version code ARM64, ABI, dan sertifikat cocok untuk update in-place dari baseline yang diperiksa. Physical Android UAT **PASS, 35/35**. Pengguna mengonfirmasi update in-place dan pelestarian data pada perangkat yang diuji.

**Phase 2F COMPLETED.** GO menuju Maintenance Reminders & Notifications pada Phase 4 setelah persetujuan pengguna. Phase 4 berstatus **READY / NOT STARTED**.
