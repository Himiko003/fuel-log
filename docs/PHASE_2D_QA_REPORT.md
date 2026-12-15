# Phase 2D QA Report — Integration, Quality Assurance & Final Polish

**Tanggal:** 2026-12-15  
**Proyek:** FuelLog (`D:\Dhika\Projek Pribadi\fuel-log`)  
**Branch:** `main`  
**Database Schema Version:** `2`

---

## 1. Ringkasan Eksekutif & Rekomendasi

- **Status Phase 2D (2D.1 – 2D.4):** Selesai.
- **Rekomendasi Phase 2D.5 (App Branding & Launcher Icon):** **GO**.
- **Rekomendasi Phase 2E (Insights & Statistics):** **GO**.
- Seluruh fondasi dan alur Phase 2D (unified activity feed, pencarian real-time, filter tipe/periode/sorting, detail transaksi berbasis composite identity `fuel:<id>` / `service:<id>`, edit BBM/servis dengan preservasi nilai struk, hapus transaksi, rekonsiliasi `currentOdometer`, dan pembaruan reaktif dashboard/full-to-full) telah terverifikasi melalui **79/79 automated tests passed**, `flutter analyze --no-pub` (**0 issues**), `flutter build web --no-pub` (**passed**), `flutter build apk --debug --no-pub` (**passed**), serta `flutter build apk --release --split-per-abi --no-pub` (**passed**).

---

## 2. Temuan Audit, Klasifikasi Severity & Perbaikan

| No | Severity | Area | Akar Masalah | Perbaikan |
|----|----------|------|--------------|-----------|
| 1 | **MEDIUM** | `TransactionDetailScreen` (`lib/features/activity/presentation/transaction_detail_screen.dart`) | Saat `_isDeleting == true` dan `deleteActivityByIdentity` selesai melakukan commit ke Drift, stream reaktif `watchActivityByIdentity` langsung meng-emit `null` sebelum `context.pop(true)` dieksekusi pada microtask berikutnya, sehingga UI berpotensi menampilkan kilasan layar `"Transaksi tidak ditemukan"` sesaat sebelum kembali. | Menambahkan guard `if (_isDeleting) return const Center(child: CircularProgressIndicator());` ketika `item == null` selama proses penghapusan berlangsung. |
| 2 | **LOW** | Helper uji `scrollTo` (`test/features/activity/presentation/transaction_detail_and_edit_test.dart`) | Helper uji sebelumnya memakai batas koordinat vertikal hardcoded `dy <= 440`. | Mengganti batas scroll menjadi viewport-aware berdasarkan tinggi aktual `RenderBox` dari scrollable (`viewportHeight - 96.0`). |

### Verifikasi Audit Tanpa Defect Tambahan
- **Activity Data & Identity:** `ActivityIdentity.tryParse` menolak tipe tidak dikenal, ID `<= 0`, dan format tidak lengkap; `fuel:1` dan `service:1` tetap terpisah; semua query diisolasi `vehicleId`.
- **Search, Filter & Sorting:** Pencarian *case-insensitive* + trim whitespace; pembatalan `ActivityFilterSheet` mempertahankan filter lama; `Reset filter` tidak menghapus query pencarian; summary periode tidak terpengaruh pencarian/filter tipe; mode biaya tidak memaksa date grouping.
- **Routing & `state.extra`:** `_EditTransactionRouteScreen` memvalidasi `seeded.vehicleId == vId && seeded.identity == id` sehingga `state.extra` yang tidak cocok diabaikan dan fallback reaktif ke `activityDetailProvider`.
- **Edit Integrity & Concurrent Mutation:** `AddFuelScreen` edit mode mem-prepopulate nilai struk asli (`_useReceiptExact = true`), mempertahankan legacy `null` `fuelType`, tidak menimpa harga dengan saran harga terbaru, dan mendeteksi no-op. `AddServiceScreen` mempertahankan judul kustom, kategori, dan `Rp0`. Update terhadap transaksi yang sudah terhapus mengembalikan `false` tanpa merekonstruksi record secara diam-diam.

---

## 3. Daftar File yang Dibuat & Dimodifikasi pada Phase 2D.4

- **Diperbaiki (Production Code):**
  - `lib/features/activity/presentation/transaction_detail_screen.dart`
- **Ditambahkan / Diperbarui (Tests):**
  - `test/features/activity/domain/phase_2d_reference_qa_test.dart` (baru — dataset referensi `52.000 km` & Skenario A–G)
  - `test/features/activity/presentation/transaction_detail_and_edit_test.dart` (helper `scrollTo` viewport-aware)
- **Dokumentasi:**
  - `docs/PHASE_2D_QA_REPORT.md` (baru)
  - `docs/IMPLEMENTATION_PLAN.md` (diperbarui: Phase 2D.4 selesai + menambahkan Phase 2D.5 Not Started)

---

## 4. Hasil Dataset Referensi Terintegrasi (Skenario A–G)

Diverifikasi pada database in-memory terisolasi (`test/features/activity/domain/phase_2d_reference_qa_test.dart`):
- **Baseline (`52.000 km`, 3 BBM + 2 Servis):** BBM `Rp137.500`, Servis `Rp150.000`, Gabungan `Rp287.500`, Volume `11 L`, Odometer `52.300 km`, Jarak bulanan `300 km`, Interval full-to-full `250 km` / `6 L` -> `41,6667 km/L`, `Rp300/km`, `5 transaksi`.
- **Skenario A (Edit biaya servis -> `Rp175.000`):** Gabungan `Rp312.500`; efisiensi (`41,6667 km/L`), volume (`11 L`), dan jumlah transaksi (`5`) tetap.
- **Skenario B (Edit volume Fuel 3 -> `5 L`):** BBM `Rp150.000`, Gabungan `Rp300.000`, Volume `12 L`, Interval `7 L` -> `35,7143 km/L`, `Rp350/km`.
- **Skenario C (Hapus Fuel 2 parsial):** BBM `Rp112.500`, Gabungan `Rp262.500`, Volume `9 L`, Interval tersisa `4 L` -> tercatat `62,5 km/L`, `Rp200/km`, `4 transaksi`. *(Catatan: efisiensi mencerminkan transaksi tercatat yang tersisa, bukan konsumsi aktual sebelum penghapusan.)*
- **Skenario D (Hapus Fuel 3 full-tank penutup):** BBM `Rp87.500`, Gabungan `Rp237.500`, Volume `7 L`, data full-to-full tidak mencukupi -> `null` (tanpa angka palsu).
- **Skenario E (Hapus Service 1 berbayar):** Gabungan `Rp137.500`, Servis `Rp0`, `currentOdometer` tetap `52.300 km` karena Service 2 (`Rp0`) masih ada, `4 transaksi`.
- **Skenario F (Hapus kedua servis):** `currentOdometer` rekonsiliasi ke `52.250 km`, Gabungan `Rp137.500`, efisiensi tetap `41,6667 km/L`, `3 transaksi`.
- **Skenario G (Operasi lintas kendaraan & stale update):** Lookup, update, dan delete lintas `vehicleId` ditolak; update pada record yang sudah dihapus mengembalikan `false` tanpa membuat record baru.

---

## 5. Verifikasi Teknis & Build (Terverifikasi Otomatis)

| Pemeriksaan | Perintah | Exit Code | Hasil |
|---|---|---|---|
| Formatting | `dart.exe format --suppress-analytics lib test` | `0` | **Passed** (`90 files`, `2 changed` pada format test baru) |
| Static Analysis | `flutter analyze --no-pub` | `0` | **Passed** (`No issues found!`) |
| Automated Tests | `flutter test --no-pub` | `0` | **Passed** (`79/79` tests passed) |
| Web Build | `flutter build web --no-pub` | `0` | **Passed** (`√ Built build\web`) |
| Android Debug APK | `flutter build apk --debug --no-pub` | `0` | **Passed** (`211.757.227` bytes) |
| Android Release APK (Split ABI) | `flutter build apk --release --split-per-abi --no-pub` | `0` | **Passed** |

### Lokasi & Ukuran Output APK
- `D:\Dhika\Projek Pribadi\fuel-log\build\app\outputs\flutter-apk\app-debug.apk` — `211.757.227` bytes
- `D:\Dhika\Projek Pribadi\fuel-log\build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk` — `21.211.878` bytes (`20.2MB`)
- `D:\Dhika\Projek Pribadi\fuel-log\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk` — `23.671.712` bytes (`22.6MB`)
- `D:\Dhika\Projek Pribadi\fuel-log\build\app\outputs\flutter-apk\app-x86_64-release.apk` — `25.123.441` bytes (`24.0MB`)

---

## 6. Identitas Aplikasi Android & Pelestarian Data

- `applicationId`: `com.fuellog.fuel_log` (`android/app/build.gradle.kts`) — **tidak diubah**.
- `version`: `1.0.0+1` (`pubspec.yaml` -> `versionCode = flutter.versionCode`, `versionName = flutter.versionName`).
- `signingConfig` pada `buildTypes.release`: `signingConfigs.getByName("debug")` (konfigurasi existing dipertahankan tanpa modifikasi agar kompatibel untuk instalasi di atas APK terpasang; keystore produksi khusus dapat disiapkan pada fase rilis).
- Nama & lokasi database Drift (`schemaVersion = 2`) dan `SharedPreferences` dipertahankan utuh tanpa reset atau migrasi destruktif.

---

## 7. Pemisahan Status Pengujian (Automated vs Manual UAT vs Runtime)

1. **Verified Automated Behavior (Sesi Ini):**
   - `flutter analyze --no-pub` (`0 issues`), `flutter test --no-pub` (`79/79 passed`), `flutter build web --no-pub`, `flutter build apk --debug --no-pub`, dan `flutter build apk --release --split-per-abi --no-pub`.
2. **User-Reported Manual Android UAT (Sebelumnya pada APK Release Phase 2D.3):**
   - **15/15 checklist lulus** menurut pengujian langsung pengguna di perangkat Android fisik (splash & onboarding, setup kendaraan, Home Dashboard, catat BBM, catat servis, kalkulasi efisiensi BBM, riwayat aktivitas, pencarian, filter & sorting, detail transaksi, edit transaksi, hapus transaksi, light & dark mode, persistensi database setelah app ditutup, penggunaan offline).
3. **Independently Verified Runtime Behavior (Sesi Ini):**
   - Tidak dijalankan secara interaktif di browser maupun perangkat/emulator Android pada sesi QA ini.
4. **Pending Verification:**
   - Smoke test runtime untuk build terbaru pasca-fix `_isDeleting` pada perangkat Android fisik / emulator dan browser interaktif.

---

## 8. Keterbatasan yang Diketahui

1. **Android Launcher Icon:** Masih menggunakan logo default Flutter (dijadwalkan di **Phase 2D.5: App Branding & Launcher Icon**).
2. **Release Signing:** `buildTypes.release` masih menggunakan debug signing config default Flutter template.
3. **Label Tanggal Lintas Tengah Malam:** Label relatif `Hari ini` / `Kemarin` dievaluasi saat provider dihitung ulang dan tidak memakai timer otomatis tengah malam saat layar diam terbuka.
