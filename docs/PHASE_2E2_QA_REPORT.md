# Phase 2E.2 — Insights & Expense Charts QA

## Scope and implementation

- Existing Phase 2E.1 local changes retained, on main. No commit/push.
- Replaced Insights placeholder. Vehicle name, optional brand/model, silhouette,
  shared switcher, independent period selector, Deep Forest total, expense
  split/share, comparison, monthly expense chart and transaction statistics.
- Report-level hasHistory metadata distinguishes no history from a selected
  empty date window. Retry invalidates the actual scoped history stream, or
  the vehicle stream when that source fails.
- Seven presets and localized date range picker; draft selection applies only on
  explicit confirmation. Actual bounds are displayed as inclusive dates.
- Comparison uses existing domain windows and MetricChange. A zero previous
  expense produces no percentage. Neutral direction labels, not good/bad colors.
- Chart uses existing fl_chart 1.3.2, one stack per actual bucket, common y-axis
  across a paginated viewport, tooltip with nominal amounts, semantics and an
  expandable textual alternative. No fake daily points or missing-month data.
- The already resolved Flutter SDK localization dependency is now directly
  declared for Indonesian date range picker. No package version upgrades.
- Schema v2, signing, branding, application ID, version, navigation and Garage
  untouched.

## Data integrity oracle

Existing Phase 2E.1 integration test verifies reference totals using the same
repository, Dashboard and Activity date bounds. New screen test checks the
rendered hero and chart values. Reference values (verified on 2026-12-16):

| Metric | Expected |
| --- | ---: |
| Fuel | Rp 137.500 |
| Service | Rp 150.000 |
| Combined | Rp 287.500 |
| Fuel / service share | 47.83% / 52.17% |
| Fuel / service / total transactions | 3 / 2 / 5 |
| Purchased volume | 11 L |
| Average service expense | Rp 75.000 |

No change to full-to-full, chronological odometer, or deterministic sorting.
Phase 2E.1 baseline 97 passing tests is provided by the handover and not a
newly verified Phase 2E.2 result.

## Test coverage authored

test/features/insights/insights_screen_test.dart: reference hero/chart,
zero-denominator comparison, custom picker and draft cancellation, Activity
filter independence, valid Rp0 service, CRUD updates, vehicle switching and
tab navigation, no vehicle/failed history retry, and matrix of 320, 360,
390, 430 and 1200 logical pixels at 1.25x text scale in both themes.
Legacy placeholder expectation in test/widget_test.dart now checks the actual
empty-history state. All existing regression cases are retained.

## Verifikasi T3 Code, 16 Desember 2026

Branch main, HEAD 9a2340b. Perubahan lokal 2E.1 dan 2E.2 belum di-commit. Flutter 3.47.5, Dart 3.13.4, Android platform 37, Build Tools 36.0.0 dan JDK 21.0.12. Kendala lockfile sebelumnya tidak muncul.

| Pemeriksaan | Hasil |
| --- | --- |
| flutter analyze --no-pub | 0 issue |
| flutter test --no-pub (reporter expanded) | 113/113 lulus, termasuk 16 skenario widget Insights |
| flutter build web --no-pub | Lulus, build/web |
| git diff --check | Lulus, peringatan LF/CRLF |
| flutter build apk --release --split-per-abi --no-pub | Lulus, tiga APK |
| Runtime browser | Belum diuji |
| Android fisik | Pengguna melaporkan pemeriksaan manual berjalan aman sejauh ini. Rincian per skenario belum dikonfirmasi. |

Tes integrasi juga mengonfirmasi Rp12.500/L, jarak tercatat 300 km, odometer 52.300 km dan interval penuh-ke-penuh 250 km dengan konsumsi 6 L (41,6667 km/L dan Rp300/km). Seluruh verifikasi lulus tanpa perbaikan source.

## APK untuk UAT

Sebelum build, sertifikat keystore debug lokal dan APK ARM64 lama cocok dengan baseline pengguna. Setelah build, apksigner verify berhasil pada ketiga APK. SHA-256 sertifikat: cc4c63785cd06c97ca9e7c34348218d588d519ecc5ca843ac2f48d112c5e4e2d. aapt2 mengonfirmasi application ID com.fuellog.fuel_log dan version name 1.0.0. Version code dasar 2 memperoleh offset per ABI.

| File di build/app/outputs/flutter-apk/ | Version code | Ukuran (byte) |
| --- | ---: | ---: |
| app-arm64-v8a-release.apk | 2002 | 26.963.497 |
| app-armeabi-v7a-release.apk | 1002 | 24.700.275 |
| app-x86_64-release.apk | 4002 | 28.415.226 |

## Checklist manual Android

- [ ] Catat kendaraan aktif, odometer, jumlah transaksi dan total bulan berjalan pada aplikasi lama.
- [ ] Buka APK sesuai ABI pada HP dan pilih Perbarui. Jika pembaruan ditolak, simpan pesan installer dan hentikan UAT.
- [ ] Buka aplikasi dalam mode pesawat. Periksa onboarding, kendaraan aktif, tema, riwayat dan detail transaksi lama. Cocokkan dengan catatan sebelum update.
- [ ] Bandingkan Beranda, Aktivitas dan Analitik untuk kendaraan dan periode yang sama. Ganti kendaraan dan periksa pemisahan data.
- [ ] Coba tujuh periode, batal/terapkan rentang khusus, periode kosong, tooltip dan paginasi untuk riwayat panjang.
- [ ] Periksa tema terang/gelap dan ukuran teks besar. Tambah, ubah dan hapus hanya transaksi uji. Periksa ketiga tab, lalu tutup dan buka kembali aplikasi.

Hasil UAT Android sudah diterima. Phase 2E.3 menunggu persetujuan pengguna untuk mulai.
