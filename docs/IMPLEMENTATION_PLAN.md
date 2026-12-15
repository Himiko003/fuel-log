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

### Phase 2C.3: Add Service Screen
- Add/Edit/Delete Service Log UI with `ServiceCategory` chips, `Rp0` warranty/free support, and validation feedback.

### Phase 2C.4: Integration, Testing & Polish
- Wire `QuickAddSheet` and Home Quick Actions (`Catat BBM`, `Catat Servis`) to the logging screens, plus end-to-end tests.

---

## Phase 2D: Activity & Transaction Detail
**Goal:** Unified chronological stream of Fuel + Service logs, type filter chips, search, detail view, edit/delete.

---

## Phase 2E: Insights & Statistics
**Goal:** Visualize spending and efficiency trends with FL Chart (monthly expense bar chart, `km/L` line chart, `Rp/km` & category breakdown, timeframe filter).

---

## Phase 2F: Garage, Maintenance & Settings
**Goal:** Multi-vehicle CRUD in Garage, active vehicle management, basic maintenance preview, and Settings (theme mode persistence, preferences, app info).

---

## Phase 3: Remaining Core Functionality
**Goal:** Complete cross-tab integration, edge-case handling, and full-to-full dashboard/activity consistency.

---

## Phase 4: Analytics & Maintenance Integration
**Goal:** Complete Reminders CRUD (date-based, odometer-based, combined) and `flutter_local_notifications` scheduling & permissions.

---

## Phase 5: Testing & Polishing
**Goal:** Edge-case testing (zero vehicles, partial-only fuel logs, large numbers, dark mode contrast, 320–430dp responsiveness) and performance profiling.

---

## Phase 6: Release Preparation
**Goal:** App icon, splash polish, and release build verification for offline v1.0.
