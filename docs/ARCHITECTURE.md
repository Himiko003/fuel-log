# Software Architecture: FuelLog

## 1. Architectural Overview

FuelLog uses a **feature-first layered architecture** built on Flutter, Riverpod, Drift (SQLite), and GoRouter. The design prioritizes clarity, testability, offline reliability, and zero unnecessary boilerplate.

```
lib/
├── main.dart
├── app/
│   ├── app.dart                  # Root MaterialApp.router + ThemeMode binding
│   ├── router/
│   │   ├── app_router.dart       # GoRouter configuration & StatefulShellRoute
│   │   └── app_routes.dart       # Route path & name constants
│   └── theme/
│       ├── app_colors.dart       # Brand & semantic color palette
│       ├── app_spacing.dart      # Spacing, radius, and sizing tokens
│       ├── app_typography.dart   # Plus Jakarta Sans text theme
│       └── app_theme.dart        # Light & Dark ThemeData (Material 3)
├── core/
│   ├── database/
│   │   ├── app_database.dart     # Drift database class, tables, migrations
│   │   ├── app_database.g.dart   # Generated Drift code
│   │   ├── connection/           # Conditional native (dart:io) / web (WasmDatabase) openers
│   │   └── tables/               # Table definitions (vehicles, fuel_logs, service_logs, reminders)
│   ├── constants/                # App-wide constants & defaults
│   ├── utils/
│   │   ├── formatters.dart       # IDR, km, L, km/L, date formatters (id_ID)
│   │   ├── validators.dart       # Input & domain validation helpers
│   │   └── fuel_efficiency.dart  # Pure full-to-full efficiency calculator
│   ├── providers/                # Core providers (database, sharedPrefs, themeMode, activeVehicle)
│   └── widgets/                  # Reusable UI components (AppCard, MetricTile, EmptyStateView, etc.)
└── features/
    ├── dashboard/                # Home tab (overview, KPIs, recent activity)
    ├── activity/                 # Activity tab (unified fuel + service history)
    ├── insights/                 # Insights tab (FL Chart analytics)
    ├── garage/                   # Garage tab (vehicles, reminders, settings)
    ├── fuel_log/                 # Add/Edit/Detail fuel log flows
    └── service_log/              # Add/Edit/Detail service log flows
```

Each feature folder grows as needed into:
- `presentation/` (screens, widgets, feature controllers/providers)
- `domain/` (pure models/calculators if distinct from Drift rows)
- `data/` (repositories wrapping Drift DAOs/queries)

---

## 2. Technology Stack & Responsibilities

| Layer | Technology | Responsibility |
|---|---|---|
| **UI & Design** | Flutter + Material 3 + Lucide Icons | Responsive UI, custom design tokens, light/dark themes |
| **State Management** | `flutter_riverpod` | Reactive providers, async state, dependency injection |
| **Navigation** | `go_router` | Declarative routing, `StatefulShellRoute.indexedStack` for 4-tab shell |
| **Local Database** | `drift` + `sqlite3` (native build hooks / WASM on web) | Type-safe SQLite queries, foreign keys, reactive streams, migrations, OPFS/IndexedDB on Web |
| **Preferences** | `shared_preferences` | Theme mode, active vehicle ID, onboarding status, notification flags |
| **Charts** | `fl_chart` | Expense bar charts and fuel efficiency line charts |
| **Notifications** | `flutter_local_notifications` | Local scheduled notifications for date-based reminders |
| **Formatting** | `intl` | `id_ID` currency (`Rp`), numbers, and date formatting |

---

## 3. Database Schema (Drift / SQLite)

Foreign keys are enabled on every SQLite connection via `PRAGMA foreign_keys = ON;`.

### 3.1 `vehicles`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `INTEGER` | `PK, AUTOINCREMENT` | |
| `name` | `TEXT` | `NOT NULL` | Display nickname (e.g., "Honda HRV") |
| `type` | `TEXT` | `NOT NULL` | `car`, `motorcycle`, `other` |
| `brand` | `TEXT` | `NULLABLE` | e.g., "Honda" |
| `model` | `TEXT` | `NULLABLE` | e.g., "HR-V SE" |
| `plateNumber` | `TEXT` | `NULLABLE` | Optional license plate |
| `fuelType` | `TEXT` | `NOT NULL DEFAULT 'Pertamax'` | Default fuel label |
| `initialOdometer` | `INTEGER` | `NOT NULL DEFAULT 0` | `>= 0` |
| `currentOdometer` | `INTEGER` | `NOT NULL DEFAULT 0` | Reconciled atomically from `initialOdometer` + logs (v2) |
| `tankCapacity` | `REAL` | `NULLABLE` | Liters, `> 0` if set |
| `isArchived` | `INTEGER (BOOL)` | `NOT NULL DEFAULT 0` | Soft archive support |
| `createdAt` | `DATETIME` | `NOT NULL` | |
| `updatedAt` | `DATETIME` | `NOT NULL` | |

### 3.2 `fuel_logs`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `INTEGER` | `PK, AUTOINCREMENT` | |
| `vehicleId` | `INTEGER` | `NOT NULL, FK -> vehicles.id ON DELETE CASCADE` | Indexed |
| `loggedAt` | `DATETIME` | `NOT NULL` | Transaction timestamp |
| `fuelType` | `TEXT` | `NULLABLE` | Fuel label for this fill-up (added in v2) |
| `odometer` | `INTEGER` | `NOT NULL` | Kilometers (`>= 0`) |
| `totalCost` | `REAL` | `NOT NULL` | IDR (`> 0`) |
| `pricePerLiter` | `REAL` | `NOT NULL` | IDR/L (`> 0`) |
| `volumeLiters` | `REAL` | `NOT NULL` | Liters (`> 0`) |
| `isFullTank` | `INTEGER (BOOL)` | `NOT NULL DEFAULT 1` | Full vs partial fill |
| `stationName` | `TEXT` | `NULLABLE` | e.g., "Pertamina", "Shell" |
| `notes` | `TEXT` | `NULLABLE` | Optional notes |
| `createdAt` | `DATETIME` | `NOT NULL` | |
| `updatedAt` | `DATETIME` | `NOT NULL` | |

### 3.3 `service_logs`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `INTEGER` | `PK, AUTOINCREMENT` | |
| `vehicleId` | `INTEGER` | `NOT NULL, FK -> vehicles.id ON DELETE CASCADE` | Indexed |
| `loggedAt` | `DATETIME` | `NOT NULL` | Service date |
| `odometer` | `INTEGER` | `NOT NULL` | Kilometers (`>= 0`) |
| `category` | `TEXT` | `NOT NULL` | `oil`, `tire`, `brake`, `engine`, `electrical`, `body`, `tax`, `other` |
| `title` | `TEXT` | `NOT NULL` | Short summary (e.g., "Ganti Oli Mesin") |
| `totalCost` | `REAL` | `NOT NULL` | IDR (`>= 0`) |
| `workshopName` | `TEXT` | `NULLABLE` | Workshop / Bengkel |
| `notes` | `TEXT` | `NULLABLE` | Parts/details |
| `createdAt` | `DATETIME` | `NOT NULL` | |
| `updatedAt` | `DATETIME` | `NOT NULL` | |

### 3.4 `reminders`
| Column | Type | Constraints | Notes |
|---|---|---|---|
| `id` | `INTEGER` | `PK, AUTOINCREMENT` | |
| `vehicleId` | `INTEGER` | `NOT NULL, FK -> vehicles.id ON DELETE CASCADE` | Indexed |
| `title` | `TEXT` | `NOT NULL` | e.g., "Servis Rutin 10.000 km" |
| `triggerType` | `TEXT` | `NOT NULL` | `date`, `odometer`, `both` |
| `targetDate` | `DATETIME` | `NULLABLE` | Required if `date` or `both` |
| `intervalDays` | `INTEGER` | `NULLABLE` | Optional recurrence |
| `targetOdometer` | `INTEGER` | `NULLABLE` | Required if `odometer` or `both` |
| `intervalKm` | `INTEGER` | `NULLABLE` | Optional recurrence |
| `status` | `TEXT` | `NOT NULL DEFAULT 'active'` | `active`, `completed`, `snoozed` |
| `notificationsEnabled` | `INTEGER (BOOL)` | `NOT NULL DEFAULT 1` | Local notification flag |
| `completedAt` | `DATETIME` | `NULLABLE` | |
| `notes` | `TEXT` | `NULLABLE` | |
| `createdAt` | `DATETIME` | `NOT NULL` | |
| `updatedAt` | `DATETIME` | `NOT NULL` | |

---

## 4. Core Business Logic & Validation Rules

### 4.1 Full-to-Full Fuel Efficiency
- Implemented as a pure, unit-tested Dart module (`core/utils/fuel_efficiency.dart`).
- Never relies on partial-to-partial estimates.
- Requires at least 2 `isFullTank == true` entries with strictly increasing odometer (`odometerB > odometerA`) and positive fuel volume.
- Partial fills between two full fills are summed into the denominator of the closing full fill interval.

### 4.2 Validation Rules
- **Odometer:** Must be a non-negative integer (`>= 0`). Chronological odometer anomalies (e.g., entering a reading lower than a prior dated log) trigger explicit user validation warnings.
- **Fuel Amounts:** `totalCost > 0`, `pricePerLiter > 0`, `volumeLiters > 0`.
- **Service Cost:** `totalCost >= 0`.
- **Reminders:** At least one of `targetDate` or `targetOdometer` must be present matching `triggerType`.

### 4.3 Schema Migrations
- `schemaVersion` is `2` (upgraded from `1`).
- `v1 -> v2`: Adds `vehicles.current_odometer` (deterministically backfilled as `MAX(initial_odometer, MAX(fuel_logs.odometer), MAX(service_logs.odometer))`) and `fuel_logs.fuel_type` (nullable, preserving historical rows without fabricating values).
- Verified with an in-memory migration test (`app_database_migration_test.dart`) with `PRAGMA foreign_keys = ON`.

### 4.4 Dashboard Period Assignment (Home)
- Full-to-full fuel efficiency (`km/L`) and fuel cost per kilometer (`Rp/km`) are assigned to the calendar month of the closing full-tank log (`interval.endDate`), so metrics reflect completed measurement intervals without dividing unrelated monthly totals.
- Recorded monthly travel distance uses logged odometer deltas (`maxInMonth - baselineBeforeMonth` or `maxInMonth - minInMonth` when >= 2 logs exist in the month), never treating `vehicles.initialOdometer` as traveled distance.
