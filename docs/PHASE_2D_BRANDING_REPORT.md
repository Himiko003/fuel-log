# Phase 2D.5 Branding Report — App Branding & Launcher Icon

**Tanggal:** 2026-12-15  
**Proyek:** FuelLog (`D:\Dhika\Projek Pribadi\fuel-log`)  
**Branch:** `main`  
**Konsep Logo:** Fuel Minimalist — Concept A (Modern Automotive Minimalism)

---

## 1. Ringkasan Eksekutif & Rekomendasi

- **Status Phase 2D.5:** Selesai & terverifikasi.
- **Rekomendasi Phase 2E (Insights & Statistics):** **GO**.
- Seluruh branding default Flutter pada Android (launcher icon legacy/round/adaptive/monochrome, label aplikasi `FuelLog`, native splash Light/Dark & Android 12+), Web (favicon `16x16` & `32x32`, PWA `192`/`512`/maskable icons, `manifest.json`, `index.html`), dan in-app UI (`SplashScreen`, `OnboardingScreen`, `HomeScreen` brand header) telah diganti menggunakan aset resmi yang disetujui.

---

## 2. Inventaris Aset Branding

| Aset | Lokasi | Ukuran / Format | Keterangan |
|---|---|---|---|
| Logo Sumber | `assets/branding/fuellog_logo.png` | `1254 × 1254` RGBA | Aset sumber asli (dipertahankan utuh) |
| App Icon Sumber | `assets/branding/fuellog_app_icon.png` | `1254 × 1254` RGB | Aset sumber asli (dipertahankan utuh) |
| App Icon 1024 | `assets/branding/fuellog_app_icon_1024.png` | `1024 × 1024` RGBA | Varian teroptimasi dari `fuellog_app_icon.png` |
| Adaptive Foreground | `assets/branding/fuellog_adaptive_foreground.png` | `1024 × 1024` RGBA transparan | Safe-zone 62,5% terpusat |
| Monochrome Silhouette | `assets/branding/fuellog_monochrome.png` | `1024 × 1024` RGBA transparan | Siluet putih solid untuk Android 13+ themed icon |

---

## 3. Konfigurasi Android Launcher, Display Name & Native Splash

- **Launcher Icons (`android/app/src/main/res/`):**
  - Legacy & round icons pada `mipmap-mdpi` (`48px`), `hdpi` (`72px`), `xhdpi` (`96px`), `xxhdpi` (`144px`), `xxxhdpi` (`192px`).
  - Adaptive & monochrome icons pada `mipmap-anydpi-v26/ic_launcher.xml` dan `ic_launcher_round.xml` dengan `ic_launcher_background = #0B0F19`, `ic_launcher_foreground` (`108–432px`), dan `ic_launcher_monochrome` (`108–432px`).
- **Application Display Name:** `FuelLog` melalui `values/strings.xml` dan `AndroidManifest.xml` (`android:label="@string/app_name"`, `android:roundIcon="@mipmap/ic_launcher_round"`).
- **Native Splash:**
  - `drawable/launch_background.xml` & `drawable-v21/launch_background.xml` (`#F5F7F6` + `@drawable/launch_logo` terpusat).
  - `drawable-night/launch_background.xml` & `drawable-night-v21/launch_background.xml` (`#0B0F19` + `@drawable/launch_logo` terpusat).
  - `values-v31/styles.xml` & `values-night-v31/styles.xml` untuk kompatibilitas Android 12+ (`windowSplashScreenBackground` & `windowSplashScreenAnimatedIcon`).

---

## 4. Konfigurasi Web & In-App Branding

- **Web (`web/`):**
  - `web/favicon.png` (`32 × 32`), `web/icons/favicon-16x16.png` (`16 × 16`), `Icon-192.png` (`192 × 192`), `Icon-512.png` (`512 × 512`), `Icon-maskable-192.png` (`192 × 192`, safe-zone 72% pada `#0B0F19`), `Icon-maskable-512.png` (`512 × 512`, safe-zone 72% pada `#0B0F19`).
  - `web/index.html` & `web/manifest.json` diperbarui ke `FuelLog`, `theme_color: #10B981`, `background_color: #0B0F19`. Konfigurasi `sqlite3.wasm` dan `drift_worker.js` tetap utuh.
- **In-App Branding:**
  - `SplashScreen`, `OnboardingScreen`, dan `HomeScreen` (`_BrandHeader`) menampilkan `assets/branding/fuellog_logo.png`. Overflow header `OnboardingScreen` pada lebar `320dp` dengan `1.25x` text scale telah diperbaiki menggunakan `Expanded` + `Flexible`.

---

## 5. Identitas Aplikasi, Versioning & Kompatibilitas Update Android

- **Application ID:** `com.fuellog.fuel_log` (tidak diubah).
- **Version:** `1.0.0+2` (`versionName: 1.0.0`, `versionCode` dinaikkan dari `1` ke `2`; pada split-ABI `arm64-v8a` terverifikasi `versionCode='2002'` via `aapt2`).
- **Signing Fingerprint (`apksigner verify --print-certs`):**
  - `CN=Android Debug`, SHA-256 `cc4c63785cd06c97ca9e7c34348218d588d519ecc5ca843ac2f48d112c5e4e2d` (sama dengan APK sebelumnya dari mesin ini sehingga kompatibel untuk update in-place tanpa uninstall / menghapus data lokal).
- **Database Schema:** Tetap pada **schema version 2** tanpa perubahan tabel maupun lokasi penyimpanan.

---

## 6. Hasil Verifikasi & Build

| Pemeriksaan | Hasil |
|---|---|
| `dart.exe format --suppress-analytics lib test` | **Passed** (`91 files`) |
| `flutter analyze --no-pub` | **Passed** (`No issues found!`) |
| `flutter test --no-pub` | **Passed** (`81/81` tests passed — termasuk `branding_assets_test.dart`) |
| `flutter build web --no-pub` | **Passed** (`√ Built build\web`) |
| `flutter build apk --debug --no-pub` | **Passed** (`181.778.406` bytes) |
| `flutter build apk --release --split-per-abi --no-pub` | **Passed** |

### Output APK Release (`build\app\outputs\flutter-apk\`)
- `app-armeabi-v7a-release.apk` — `23.487.163` bytes (`22.4MB`)
- `app-arm64-v8a-release.apk` — `25.979.761` bytes (`24.8MB`)
- `app-x86_64-release.apk` — `27.365.954` bytes (`26.1MB`)

### Status Runtime Verification
- Pengujian runtime interaktif di browser maupun perangkat/emulator Android fisik untuk build Phase 2D.5 belum dijalankan pada sesi ini (`Pending`).

---

## 7. Keterbatasan yang Diketahui

1. `buildTypes.release` tetap menggunakan debug keystore mesin lokal (`signingConfigs.getByName("debug")`) untuk menjaga kompatibilitas update in-place dengan APK terpasang pengguna; keystore rilis Play Store dapat dikonfigurasi saat Phase 6 (Release Preparation).
2. Verifikasi visual langsung pada launcher/adaptive icon cropping di perangkat Android fisik menunggu pengujian pengguna.
