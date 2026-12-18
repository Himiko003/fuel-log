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
- **Reminders:** Target tanggal dan odometer wajib sesuai `triggerType`. Pengingat gabungan membutuhkan kedua target dan, jika berulang, kedua interval positif.

### 4.3 Schema Migrations
- `schemaVersion` is `2` (upgraded from `1`).
- `v1 -> v2`: Adds `vehicles.current_odometer` (deterministically backfilled as `MAX(initial_odometer, MAX(fuel_logs.odometer), MAX(service_logs.odometer))`) and `fuel_logs.fuel_type` (nullable, preserving historical rows without fabricating values).
- Verified with an in-memory migration test (`app_database_migration_test.dart`) with `PRAGMA foreign_keys = ON`.

### 4.4 Dashboard Period Assignment (Home)
- Full-to-full fuel efficiency (`km/L`) and fuel cost per kilometer (`Rp/km`) are assigned to the calendar month of the closing full-tank log (`interval.endDate`), so metrics reflect completed measurement intervals without dividing unrelated monthly totals.
- Recorded monthly travel distance uses logged odometer deltas (`maxInMonth - baselineBeforeMonth` or `maxInMonth - minInMonth` when >= 2 logs exist in the month), never treating `vehicles.initialOdometer` as traveled distance.

## 5. Insights data layer (Phase 2E.1)

`AnalyticsRepository` receives the same `ActivityRepository` as Activity. Both
Drift watches are filtered by vehicle ID. A Riverpod auto-disposed family keyed
by vehicle ID and initial odometer builds one `VehicleHistory` per live scope.
Changing dates reuses that history. Changing vehicles reads a separate family
entry. `activeVehicleAnalyticsProvider` combines the selected period, history
and overridable local reference date (refreshed at midnight). Loading and errors
are AsyncValue states. Data with no active vehicle is null. An existing vehicle
can have an empty summary and zero-spend months.

The report exposes immutable months, summary and comparison. Provider projections
for expense, price/volume, efficiency, distance, categories and comparisons read
the same report. No chart classes, extra tables, new dependencies or migrations.
Dashboard and Insights both use `VehicleHistory.between`, which calls
`ActivityQueryProcessor.summarize`. The full history is intentionally available
to find earlier fills, prior odometer observations and the current snapshot.
Sorting takes O(n log n) per changed history. Binary searches locate slice
boundaries, so monthly aggregation does not rescan all earlier rows per bucket.

### Calendar and comparison

- All windows use local [start, end) dates. Reuse Activity calendar bounds for
  current month, previous month and inclusive custom days. Reject reversed
  custom days. Rolling 3/6/12 calendar months include the current month.
- All dates spans the first through last recorded months, with no buckets when
  empty. Months use YYYY-MM, clipped to the selected window. Mark clipped and
  unfinished months as partial. Missing months have zero expenses, counts and
  purchased liters. Missing ratios and unsupported distances remain null.
- Summaries follow the selected calendar window like Dashboard. Comparisons
  have their own explicit boundaries. Completed presets compare adjacent blocks.
  For incomplete presets, compare through today and the matching day of the
  previous block's final month, clipping both days to the shorter month.
  Custom comparisons stop at today and use the preceding equal number of
  calendar days. All dates and future-only windows have no comparison.
- Delta = current − previous. Percent = delta / previous × 100. A zero baseline
  has no percentage. A missing measurement has no delta. Direction is numerical.

### Derived statistics and integrity

- Full-to-full samples sort by odometer, time, then ascending fuel row ID.
  Exclude the opening fill, include partial and closing fills. Attribute whole
  intervals to the closing date. Divide summed valid km by consumed liters, and
  matched fuel cost by those km. Never average ratios or include service costs.
- Divide stored fuel expense by purchased liters for weighted price, preserving
  receipt rounding. A null recordedName denotes unrecorded fuel, never a vehicle
  default. Preserve custom names and case. Service frequency and mean include
  free jobs. Rank categories by count then enum name. Zero spending has no
  percentage in analytics. Activity retains its existing zero-share convention.
- Recorded km uses the period maximum minus the last earlier observation
  (highest odometer for a time tie). Without an earlier observation, require
  two rows and subtract the minimum. Equal readings measure zero. Missing
  observations give null. Gaps are attributed to the next observed month, not
  interpolated. Current odometer is the all-time maximum including the initial
  baseline. Readings before vehicle creation can be lower. From creation onward
  the initial floor applies even if a historical log precedes the new reading.

### Handover regression checks

Before the fixes, an initial 100 km with an older 50 km log admitted 75 km
at creation. Reversing tied partial/full rows changed efficiency from 50 to
100 km/L. Both cases now have regression tests. Keeping history is a measured
performance consideration, not a demonstrated data defect. The synthetic
10,000-row test covers in-memory grouping and reconciliation, not storage I/O
or rendering. See `test/features/insights/` for isolated Drift and domain tests.

## 6. Insights presentation (Phase 2E.2)

Insights reads one vehicle-scoped AnalyticsReport per build. The expense hero,
comparison, monthly chart, and transaction statistics use report projections,
not duplicated domain calculations. The report adds a history-presence flag
so no-history and filtered-empty states differ. The history family is exposed
for targeted retry; no schema or persistence modifications.

The independent selectedAnalyticsPeriodProvider is updated only after the
period sheet returns an applied draft. Custom inclusive calendar bounds are
selected with the SDK's DateRangePicker in Indonesian (the existing transitive
flutter_localizations SDK dependency is now direct). Comparisons explicitly
show both comparable windows and never infer whether an increase is good or bad.

The chart uses fl_chart stacked bars (fuel emerald, service amber) and a paginated
viewport based on content width and text scale. All months remain available,
including zero buckets; the vertical scale uses the maximum across the whole
period, not each page. Amounts are exposed in tooltips, semantics and expandable
nominal details. Zero-total data has a nonzero axis extent, no fictitious bars
and no distribution percentage. Free services count in transaction statistics.
The existing four-tab shell, Quick Add and shared vehicle picker are unchanged.

Verification gate remains pending until full Flutter tests and web build can be
run with normal SDK access. No efficiency/price/distance trend UI in this phase.

## 7. Lifecycle kendaraan (Phase 2F.1)

Status arsip berada pada vehicles.isArchived di schema v2. Pilihan kendaraan untuk Beranda, Aktivitas, dan Analitik berasal dari activeVehicleProvider, yang memvalidasi pilihan SharedPreferences terhadap daftar kendaraan nonarsip. Fallback memakai createdAt terkecil lalu ID terkecil. Jika daftar kosong, hasilnya null.

Perubahan arsip hanya memperbarui baris kendaraan. Pemeriksaan arsip pada create BBM dan servis berjalan dalam transaksi Drift penyimpanan. Penulisan preferensi berjalan terpisah dan direkonsiliasi terhadap database. Registry kendaraan dan detail tersedia melalui provider reaktif. Lihat [laporan Phase 2F.1](PHASE_2F1_REPORT.md).

## 8. Detail dan histori kendaraan (Phase 2F.3)

Rute Garasi mengikat detail, edit, dan histori ke ID kendaraan. Ringkasan sepanjang riwayat memakai AnalyticsRepository dengan AnalyticsPreset.allDates. Daftar transaksi memakai ActivityRepository per ID. Scope ini tidak menulis preferensi aktif atau filter tab Aktivitas.

History arsip memakai kartu yang hanya bisa dibaca. Rute transaksi tetap memeriksa ketersediaan kendaraan, termasuk saat rute edit menerima transaksi sebagai payload. Edit metadata memakai predikat nonarsip pada UPDATE. Splash membuka Garasi jika semua kendaraan yang terdaftar ada di arsip. Lihat [laporan Phase 2F.3](PHASE_2F3_REPORT.md).

## 9. Data layer pengingat (Phase 4.1)

Pengingat menggunakan tabel `reminders` pada schema Drift v2. Repository membatasi baca dan mutasi menurut ID kendaraan. Stream melakukan join dengan `vehicles` agar status arsip dan `currentOdometer` masuk ke snapshot yang sama dengan pengingat. Riverpod memakai pilihan kendaraan aktif dari Garasi serta clock lokal yang dibaca pada setiap evaluasi.

Status jatuh tempo dihitung dari tanggal kalender lokal dan odometer, dengan OR untuk pengingat gabungan. Nilai sisa hari dan kilometer tetap terpisah. Status tersimpan `snoozed` mewakili pengingat yang dinonaktifkan. Arsip kendaraan menangguhkan pengingat aktif dan mempertahankan baris serta targetnya.

Penyelesaian memperbarui target dan waktu perawatan dalam transaksi yang sama. Pengingat berulang memakai waktu dan odometer perawatan aktual sebagai dasar siklus baru. Repository juga menerima ID servis yang sudah tersimpan dan memeriksa kepemilikannya. Kontrak lengkap tersedia di [laporan Phase 4.1](PHASE_4_1_REPORT.md).

## 10. Pengelolaan pengingat (Phase 4.2)

Rute pengingat membawa ID kendaraan dan, untuk detail atau mutasi, ID pengingat. Beranda memakai pilihan aktif saat membuka rute dan Garasi memakai kendaraan pada detail. Detail kendaraan arsip dapat membuka pengingat dalam mode baca. UI membaca prioritas dan selisih dari domain pengingat.

Alur Catat perawatan memakai AddServiceScreen dengan snapshot pengingat yang eksplisit. Repository pengingat membungkus penyimpanan servis, rekonsiliasi odometer, dan penyelesaian dalam satu transaksi Drift. Kegagalan penyelesaian membatalkan transaksi. Schema v2 menyimpan penyelesaian terakhir, sehingga edit dan hapus servis setelahnya tidak merekonsiliasi siklus pengingat.

Root aplikasi menyegarkan proyeksi tanggal saat resume dan melalui timer tengah malam selama foreground. Lifecycle tersebut tidak menjadwalkan notifikasi native. Lihat [laporan Phase 4.2](PHASE_4_2_REPORT.md).
