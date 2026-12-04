# Implementation Plan: FuelLog

This document tracks the phased development roadmap for FuelLog v1.0.

---

## Phase 1: Foundation & Architecture (Current Phase)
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

## Phase 2C: Core Logging & Multi-Vehicle Garage
**Goal:** Implement Fuel Log & Service Log forms and full Garage vehicle management.
- Garage vehicle CRUD and active vehicle switcher.
- Add/Edit/Delete Fuel Log form with automatic volume/cost calculation and full/partial tank toggle.
- Add/Edit/Delete Service Log form with category chips.
- Repository & validation unit tests.

---

## Phase 3: Dashboard & Unified Activity History
**Goal:** Deliver the daily-use Home dashboard and Activity feed.
- Home Dashboard: active vehicle header, monthly expense KPI, latest valid `km/L` (with insufficient-data guard), next reminder preview, recent transactions.
- Activity Screen: unified chronological stream of Fuel + Service logs, type filter chips, search, detail view, edit/delete.
- Integration tests for full-to-full efficiency display on dashboard.

---

## Phase 4: Insights & Analytics
**Goal:** Visualize spending and efficiency trends with FL Chart.
- Monthly expense bar chart (Fuel vs. Service).
- Full-to-full fuel efficiency (`km/L`) line chart.
- Cost per km (`IDR/km`) and service category breakdown.
- Timeframe filter (3M, 6M, 1Y, All) and empty-state handling.

---

## Phase 5: Maintenance Reminders, Notifications & Settings
**Goal:** Proactive maintenance tracking and app preferences.
- Reminders CRUD (date-based, odometer-based, combined).
- `flutter_local_notifications` scheduling & permission handling.
- Odometer-based due calculation against latest vehicle odometer.
- Settings screen (Theme mode switcher, notification preferences, about/version).

---

## Phase 6: Polish, QA & Release Readiness
**Goal:** Final hardening for v1.0 offline release.
- Edge-case testing (zero vehicles, partial-only fuel logs, large numbers, dark mode contrast).
- Performance profiling and smooth transitions.
- App icon, splash screen, and release build verification.
