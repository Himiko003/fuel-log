# Implementation Plan: FuelLog

This document tracks the phased development roadmap for FuelLog v1.0.

---

## Phase 1: Foundation & Architecture — Completed
**Goal:** Establish project documentation, dependencies, feature-first folder structure, design system, navigation shell, Drift database schema, and foundational tests.

### Checklist
- [x] Create `docs/PRD.md`, `docs/DESIGN_SYSTEM.md`, `docs/ARCHITECTURE.md`, `docs/IMPLEMENTATION_PLAN.md`, `AGENTS.md`.
- [x] Initialize Flutter project and configure compatible dependencies in `pubspec.yaml`.
- [x] Configure `analysis_options.yaml` with strict linting.
- [x] Implement design tokens (`AppColors`, `AppSpacing`, `AppRadius`, `AppTypography`) and `AppTheme` (Light & Dark Material 3).
- [x] Create foundational reusable widgets (`AppCard`, `MetricTile`, `SectionHeader`, `EmptyStateView`, `StatusBadge`).
- [x] Configure `GoRouter` with `StatefulShellRoute.indexedStack` (Home, Activity, Insights, Garage) and central Quick Add sheet.
- [x] Create clean placeholder screens for all 4 primary destinations.
- [x] Implement Drift database schema (`vehicles`, `fuel_logs`, `service_logs`, `reminders`) with foreign keys and code generation.
- [x] Implement pure utility foundations (formatters, validators, fuel efficiency calculator).
- [x] Write foundational unit & widget tests and verify `flutter analyze` and `flutter test` pass.

---

## Phase 2A: Splash, Onboarding & Vehicle Setup (Completed)
**Goal:** Deliver the first-launch experience, onboarding, and initial vehicle registration.
- [x] `SharedPreferences` persistence for onboarding completion, active vehicle ID, and theme mode.
- [x] `VehicleRepository` & Riverpod providers (`vehiclesStreamProvider`, `activeVehicleProvider`).
- [x] `SplashScreen` routing based on onboarding + vehicle presence.
- [x] `OnboardingScreen` (3-step flow with skip & progress indicator).
- [x] `VehicleSetupScreen` (validation, vehicle type selector, fuel type chips, initial odometer & tank capacity).
- [x] Cross-platform Drift connection (`NativeDatabase` on native, `WasmDatabase` with local `web/sqlite3.wasm` & `web/drift_worker.js` on web) + locally bundled `PlusJakartaSans.ttf`.
- [x] Repository & end-to-end onboarding flow tests (`flutter analyze`, `flutter test`, and `flutter build web` passing).

## Phase 2B: Premium Home Dashboard (Completed)
**Goal:** Deliver the active-vehicle Home Dashboard with reactive Drift queries, monthly expense overview, matched-interval metrics, vehicle switcher, maintenance preview, and recent activity.
- [x] `DashboardAggregator` & `DashboardRepository` (vehicle-scoped reactive streams, month filtering, full-to-full `km/L` & `Rp/km` interval assignment, recorded distance without `initialOdometer` fallback).
- [x] Home Dashboard UI sections A–G: Brand Header with reminder alert indicator, Deep Forest Hero Card with `VehicleSilhouette` & modal Vehicle Switcher, Monthly Expense Card with segmented bar, 2x2 Metrics Grid, Quick Actions (Phase 2C transitional notice), Upcoming Maintenance card, Recent Activity feed (`Lihat semua` -> Activity).
- [x] Unit & widget tests covering aggregation, vehicle isolation, reactive updates, 320–360dp responsiveness, and light/dark themes.
- [x] Phase 2B minor UI polish: scooter/motorcycle silhouette, 50dp quick action buttons, 24dp/11.5sp bottom navigation, and 25sp semibold `MetricTile` values.

## Phase 2C: Add Fuel & Add Service
**Goal:** Implement full end-to-end fuel and service transaction logging.

### Phase 2C.1: Repository, Data Layer & Business Logic — Completed
- [x] Roadmap & `google_fonts` cleanup.
- [x] Drift schema v2 migration (`vehicles.currentOdometer`, `fuel_logs.fuelType`) with deterministic backfill and migration test.
- [x] `FuelCalculator` (cost-based & volume-based, finite positive validation, rounding policy).
- [x] `OdometerConsistencyService` (shared cross-table validation & atomic `currentOdometer` reconciliation).
- [x] `FuelLogRepository` & `ServiceLogRepository` (vehicle-isolated CRUD + Riverpod providers).
- [x] Comprehensive unit & integration tests (`flutter analyze`, `flutter test`, `flutter build web` passing).

### Phase 2C.2: Add Fuel Screen — Completed
- [x] `AddFuelScreen` (sections A–H: header with unsaved-changes guard, locked active vehicle card, `Nominal`/`Liter` mode switching + receipt-exact toggle, fuel presets + custom type + latest price suggestion, real-time calculation summary, odometer/date/time/full-tank `false` default, SPBU/notes, save summary & tank-capacity warning).
- [x] Wired `HomeScreen` (`Catat BBM`) and `QuickAddSheet` (`Catat Pengisian BBM`) to `/add-fuel` route (`Catat Servis` remains on Phase 2C.3 notice).
- [x] Widget & integration tests covering modes, receipt rounding, tank warning, locked vehicle, duplicate submission guard, 320dp + 1.25x text scale, dark mode, and reactive dashboard updates.

### Phase 2C.3: Add Service Screen — Completed
- [x] `ServicePresets` catalog mapping 16 Indonesian maintenance presets to existing `ServiceCategory` enum with vehicle-type prioritization (`car`, `motorcycle`, `other`) and expandable additional categories.
- [x] `AddServiceScreen` (sections A–H: header with unsaved-changes guard, locked active vehicle card, `Rp0` warranty/free service support vs empty validation, responsive 2/3-column category grid, smart non-overwriting title auto-population, odometer/date/time, workshop/notes, save summary).
- [x] Wired `HomeScreen` (`Catat Servis`), `QuickAddSheet` (`Catat Servis & Perawatan`), and `/add-service` GoRouter route.
- [x] Widget & integration tests covering Home/QuickAdd/Activity-tab return, `Rp0` support, category switching, cross-table odometer validation, fuel metrics isolation, duplicate submission guard, 320dp + 1.25x text scale, and dark mode.

### Phase 2C.4: Integration, Testing & Polish — Completed
- [x] Integrated audit across `AddFuelScreen`, `AddServiceScreen`, repositories, `OdometerConsistencyService`, `FuelCalculator`, `FuelEfficiencyCalculator`, `DashboardAggregator`, and GoRouter.
- [x] Fixed `AddFuelScreen` off-screen form validation (`SingleChildScrollView` + `Column`) and tank-capacity dialog double-tap guard (`_isAwaitingConfirmation`).
- [x] Updated `ServicePresets` so CVT, V-belt, and chain categories remain accessible for cars and other vehicle types.
- [x] Added deterministic tie-breaker in `DashboardAggregator._buildRecentActivities` when `loggedAt`, `odometer`, and `id` match.
- [x] Added Phase 2C integrated reference test scenario and widget regression tests (`54/54` passing) and documented findings in `docs/PHASE_2C_QA_REPORT.md`.
- [x] **Android Build Compatibility Hotfix:** Configured `compileSdk = 37`, enabled `isCoreLibraryDesugaringEnabled = true` with `com.android.tools:desugar_jdk_libs:2.1.4` in `android/app/build.gradle.kts`, and set `kotlin.incremental=false` in `android/gradle.properties` for Windows cross-drive (`C:\` Pub Cache vs `D:\` workspace) compatibility; verified `flutter build apk --debug --no-pub` succeeds.

---

## Phase 2D: Activity & Transaction Detail
**Goal:** Unified chronological stream of Fuel + Service logs, type filter chips, search, detail view, edit/delete.

### Phase 2D.1: Unified Activity Data Layer — Completed
- [x] Unified `ActivityItem` sealed model (`FuelActivityItem`, `ServiceActivityItem`) and composite `ActivityIdentity` (`fuel:<id>`, `service:<id>`).
- [x] `ActivityRepository` combining `FuelLogRepository` and `ServiceLogRepository` with strict `vehicleId` isolation, reactive streams, and `getActivityByIdentity` / `deleteActivityByIdentity`.
- [x] Reusable `ActivityFilter`, `ActivityDateRange`, `ActivitySortOrder`, `ActivitySummary`, `ActivityDateGroup`, `ActivityQueryProcessor`, and Riverpod providers (`63/63` tests passing).

### Phase 2D.2: Activity Screen, Search & Filter — Completed
- [x] Replaced placeholder `ActivityScreen` with sliver-based `CustomScrollView` unified Activity UI (`Aktivitas` header, `showVehicleSwitcherSheet`, `_PeriodSummaryCard`, real-time search bar, `Semua`/`BBM`/`Servis` chips, result count & sort header, lazy list rendering).
- [x] Built `ActivityTransactionCard` with composite `ValueKey` (`fuel:<id>` / `service:<id>`), legacy nullable `fuelType` fallback, `Rp0` + `Gratis` service badge, and optional `onTap(ActivityIdentity)` contract for Phase 2D.3.
- [x] Built `ActivityFilterSheet` with draft state (`Bulan ini` default, `Bulan lalu`, `Semua tanggal`, `Rentang custom`, and 4 sort modes), `Reset filter`, and `Terapkan filter` without clearing active search queries.
- [x] Handled initial skeleton loading, no-transactions empty state, empty-period state, search/filter empty state, no-vehicle state, and error-retry state (`67/67` tests passing).

### Phase 2D.3: Transaction Detail, Edit & Delete — Completed
- [x] Added reactive `ActivityRepository.watchActivityByIdentity`, `activityDetailProvider`, `vehicleByIdProvider`, and GoRouter routes `/activity/:vehicleId/:identity` and `/activity/:vehicleId/:identity/edit`.
- [x] Built `TransactionDetailScreen` with hero summary, transaction-scoped vehicle card, fuel/service details (with legacy nullable `fuelType` and `Rp0` + `Gratis` support), `Edit Transaksi`, and `Hapus Transaksi` confirmation dialog.
- [x] Added explicit edit mode (`initialLog`) to `AddFuelScreen` (`Edit Pengisian`) and `AddServiceScreen` (`Edit Servis`) preserving exact stored receipt values, legacy null fuel types, custom titles, and no-op detection.
- [x] Connected `ActivityTransactionCard.onTap` and Home `RecentActivitySection` tiles to transaction detail navigation with full-to-full edit/delete regression tests (`70/70` passing).

### Phase 2D.4: Integration, Testing & Polish — Completed
- [x] Audited Phase 2D unified activity, search/filter/sorting, routing, edit integrity, delete race condition, odometer reconciliation, and full-to-full regression.
- [x] Fixed delete-transition flash in `TransactionDetailScreen` (`_isDeleting` guard) and replaced hardcoded viewport coordinate assumption in `transaction_detail_and_edit_test.dart`.
- [x] Added integrated reference dataset QA suite (`Skenario A–G`, `79/79` tests passing) and documented results in `docs/PHASE_2D_QA_REPORT.md`.

### Phase 2D.5: App Branding & Launcher Icon — Completed
- [x] Generated production branding variants (`fuellog_app_icon_1024.png`, `fuellog_adaptive_foreground.png`, `fuellog_monochrome.png`) from approved `assets/branding/` sources.
- [x] Configured Android legacy, round, adaptive, and monochrome launcher icons, `FuelLog` display label, and Light/Dark/Android 12+ native splash screens while preserving `applicationId` (`com.fuellog.fuel_log`) and incrementing `version` to `1.0.0+2`.
- [x] Updated web `favicon.png`, `favicon-16x16.png`, PWA/maskable icons, `manifest.json`, and `index.html`.
- [x] Integrated `fuellog_logo.png` in `SplashScreen`, `OnboardingScreen` (with `320dp` overflow fix), and `HomeScreen` (`81/81` tests passing, documented in `docs/PHASE_2D_BRANDING_REPORT.md`).

---

## Phase 2E: Insights & Statistics — COMPLETED
**Goal:** Visualize spending and efficiency trends with FL Chart (monthly expense bar chart, `km/L` line chart, `Rp/km` & category breakdown, timeframe filter).

### 2E.1: Analytics Data Layer & Statistical Calculations — COMPLETED
- [x] Vehicle-scoped reactive history, shared Dashboard metrics, seven period choices, monthly series, comparison, service and fuel breakdowns.
- [x] Historical odometer floor and deterministic fuel ID ordering, isolated reference and regression tests.
- [x] Provider projections with a testable reference date. No schema or UI changes.

### 2E.2: Insights Screen & Expense Charts — COMPLETED
- [x] Implemented Insights screen with shared vehicle switcher, seven period presets, a draft-only range picker, actual date bounds, expense hero and neutral comparable-period comparison.
- [x] Implemented fl_chart stacked monthly expense viewport with a consistent axis, actual-value tooltips, zero buckets, accessible nominal details, and compact transaction statistics.
- [x] Added widget/integration scenarios for reference data, empty and free-service states, period selection/cancellation, error retry, vehicle switching, reactive CRUD, navigation, and responsive Light/Dark layouts.
- [x] Verifikasi T3 Code 16 Desember 2026: Flutter analyze 0 issue, 113/113 tes lulus, build web dan APK per ABI lulus. Sertifikat cocok dengan baseline Phase 2D.5.
- [x] Hasil UAT Android diterima. Pengguna melaporkan pemeriksaan manual aman sejauh ini.
- [x] Persetujuan pengguna diterima untuk Phase 2E.3. Lihat [laporan QA](PHASE_2E2_QA_REPORT.md).

### 2E.3: Fuel Efficiency, Price & Distance Trends — COMPLETED
- [x] Ringkasan performa dan empat grafik bulanan mengikuti kendaraan aktif dan periode. Nilai kosong, jeda observasi dan perbandingan memakai kontrak domain 2E.1.
- [x] Verifikasi 116/116 tes, analyzer, build web dan smoke test browser. [Laporan Phase 2E.3](PHASE_2E3_REPORT.md).
- [x] Persetujuan pengguna diterima untuk 2E.4.

### 2E.4: Integration, Testing & Polish — COMPLETED
- [x] Audit lintas tab, QA responsif dan regresi. 127/127 tes lulus, analyzer 0 issue serta build web dan APK release per ABI berhasil.
- [x] Smoke test browser pada profil privat. Runtime PARTIAL karena cold start offline belum terverifikasi.
- [x] Pengguna menjalankan dan mengonfirmasi UAT Android fisik 25/25 PASS. Update tanpa uninstall berhasil dan data lama tetap tersimpan. [Laporan QA Phase 2E](PHASE_2E_QA_REPORT.md).

### Backlog final hardening

- [ ] Verifikasi cold start browser tanpa jaringan dan tinjau pemuatan CanvasKit dari CDN pada origin uji.
- [ ] Ukur performa render grafik Android secara kuantitatif.
- [ ] Siapkan production signing pada Release Preparation.

---

## Phase 2F: Garage & Multi-Vehicle Management (COMPLETED)

**Goal:** Multi-vehicle management in Garage, including active selection, vehicle detail, archive/restore, and theme settings.

### 2F.1 - Vehicle Data Layer & Lifecycle Management (COMPLETED)

- [x] Create/update metadata, lookup dan stream detail, archive/restore, serta daftar kendaraan nonarsip dan arsip pada Drift schema v2.
- [x] Validasi active selection, fallback berdasarkan createdAt dan ID, recovery preferensi, dan blokir transaksi baru untuk kendaraan arsip.
- [x] Flutter Analyze 0 issue dan 134/134 tes lulus, termasuk regresi onboarding, dan build web berhasil. [Laporan Phase 2F.1](PHASE_2F1_REPORT.md).

### 2F.2 - Garage UI (COMPLETED)

- [x] Garasi reaktif, kartu kendaraan aktif, daftar kendaraan lain, pemilihan persisten dan arsip baca-saja.
- [x] Registrasi lewat VehicleSetupScreen dan akses tema dari header.
- [x] 163/163 tes lulus, analyzer 0 issue, build web dan smoke test browser lulus. [Laporan Phase 2F.2](PHASE_2F2_REPORT.md).

### 2F.3 - Detail, Add/Edit dan Archive/Restore (COMPLETED)

- [x] Detail, statistik sepanjang riwayat, dan histori per ID, termasuk histori arsip baca-saja.
- [x] Tambah dari Garasi mempertahankan pilihan aktif yang valid. Edit metadata melindungi odometer, memiliki konfirmasi draft, dan menolak kendaraan arsip.
- [x] Archive/restore dengan konfirmasi dan fallback Phase 2F.1. Splash membuka Garasi saat semua kendaraan terarsip.
- [x] 190/190 tes lulus, analyzer 0 issue, build web lulus dan browser smoke test berhasil. [Laporan Phase 2F.3](PHASE_2F3_REPORT.md).

### 2F.4 - Integrasi dan QA Android (COMPLETED)

- [x] Audit lifecycle, protection edit/hapus arsip, 193/193 tes, analyzer, build web, dan smoke test browser.
- [x] Build APK split-ABI dan verifikasi metadata kompatibel dengan Phase 2E.4.
- [x] Pengguna menjalankan dan mengonfirmasi UAT Android fisik 35/35 PASS. Update in-place berhasil dan data lama tetap tersimpan. [Laporan QA Phase 2F](PHASE_2F_QA_REPORT.md).

---

## Phase 3: Remaining Core Functionality
**Goal:** Complete cross-tab integration, edge-case handling, and full-to-full dashboard/activity consistency.

---

## Phase 4: Analytics & Maintenance Integration

**Maintenance Reminders & Notifications (IN PROGRESS).**

- **4.1 — Reminder Data Layer & Scheduling Logic (COMPLETED).** Repository, status tanggal dan odometer, penyelesaian atomik, siklus berikutnya, dan integrasi Riverpod menggunakan schema Drift v2. Lihat [laporan Phase 4.1](PHASE_4_1_REPORT.md).
- **4.2 — Reminder UI (COMPLETED).** Daftar dan detail pengingat, form tambah/edit, serta penyelesaian melalui catatan servis. Lihat [laporan Phase 4.2](PHASE_4_2_REPORT.md).
- **4.3 — Local Notifications (NOT STARTED).** Mencakup izin, penjadwalan, pembatalan, dan penjadwalan ulang.

**Goal:** Complete Reminders CRUD (date-based, odometer-based, combined) and `flutter_local_notifications` scheduling & permissions.

---

## Phase 5: Testing & Polishing
**Goal:** Edge-case testing (zero vehicles, partial-only fuel logs, large numbers, dark mode contrast, 320–430dp responsiveness) and performance profiling.

---

## Phase 6: Release Preparation
**Goal:** App icon, splash polish, and release build verification for offline v1.0.
