# Product Requirements Document (PRD): FuelLog

**Version:** 1.0 (Phase 1 Foundation)  
**Product Name:** FuelLog — Personal Vehicle Management App  
**Platform:** Mobile (Android & iOS via Flutter)  
**Initial Language & Locale:** Indonesian (`id_ID`), IDR (`Rp`), Kilometers (`km`), Liters (`L`) — structured for future localization (`l10n`).  
**Operating Mode:** 100% Offline-first (no authentication, cloud sync, OCR, AI, or paid external APIs in v1.0).

---

## 1. Product Vision & Goals

FuelLog is a fast, modern, offline-first personal vehicle management application designed to help vehicle owners track fuel expenses, understand true fuel efficiency, record service history, and stay ahead of upcoming maintenance schedules.

### Core Objectives
1. **Speed & Simplicity:** Log a fuel fill-up or service record in seconds with minimal friction.
2. **Accurate Insights:** Calculate true fuel efficiency (`km/L`) using valid full-to-full tank intervals—never showing misleading numbers when data is incomplete.
3. **Proactive Maintenance:** Prevent missed oil changes, tax renewals, or routine servicing with odometer-based and date-based local reminders.
4. **Trustworthy Offline Storage:** All data persists locally in SQLite via Drift with relational integrity and safe schema migrations.

---

## 2. Target Users & Personas

- **Daily Commuters (Car & Motorcycle):** Want to know monthly fuel spending and whether their vehicle's fuel efficiency is dropping.
- **Multi-Vehicle Households:** Manage 2+ vehicles (e.g., family car + daily scooter) from a single app with quick vehicle switching.
- **Detail-Oriented Owners:** Track exact service history, workshops, parts replaced, and odometer milestones for resale value and reliability.

---

## 3. Non-Goals (Out of Scope for v1.0)

- User accounts, login, or cloud synchronization.
- Receipt OCR, AI assistants, or external fuel-price APIs.
- OBD-II / Bluetooth hardware integration.
- Fleet/commercial multi-driver billing.

---

## 4. MVP Feature Scope & Acceptance Criteria

### F1. Vehicle Onboarding & Management
- **Description:** First-launch onboarding prompts the user to add their first vehicle; users can create, view, edit, and archive/delete vehicles in Garage.
- **Fields:** Name/nickname, vehicle type (Car / Motorcycle / Other), brand/model, license plate (optional), fuel type (Pertalite, Pertamax, Solar, etc.), initial odometer (`km`), tank capacity (`L`, optional), active/default flag.
- **Acceptance Criteria:**
  - App handles zero-vehicle state gracefully with a clear onboarding CTA.
  - Initial odometer must be `>= 0`.
  - Deleting a vehicle warns the user and cascades or cleans up associated logs/reminders safely.

### F2. Multi-Vehicle Support
- **Description:** Users can add multiple vehicles and switch the active vehicle context across Home, Activity, and Insights.
- **Acceptance Criteria:**
  - Switching active vehicle updates Dashboard, Activity, and Insights immediately.
  - Active vehicle selection persists across app restarts via Shared Preferences.

### F3. Fuel Logging with Automatic Volume Calculation
- **Description:** Record a fuel fill-up for a vehicle.
- **Fields:** Vehicle, date/time, odometer (`km`), total cost (`IDR`), price per liter (`IDR/L`), volume (`L`), full-tank flag (`isFullTank`), station/notes (optional).
- **Business Logic:**
  - Auto-calculation: If user enters `totalCost` and `pricePerLiter` (> 0), `volumeLiters = totalCost / pricePerLiter`. Conversely, if user enters `volumeLiters` and `pricePerLiter`, `totalCost = volumeLiters * pricePerLiter`.
- **Acceptance Criteria:**
  - Odometer must be `>= 0` and validated against prior logs (warn or block if lower than previous chronological odometer).
  - Cost, price per liter, and volume must be `> 0`.

### F4. Full and Partial Tank Tracking
- **Description:** Each fuel log explicitly marks whether the tank was filled to full (`isFullTank = true`) or partial (`isFullTank = false`).
- **Acceptance Criteria:**
  - Toggle is clear and defaults to `true` (Full Tank) with a brief helper explanation.
  - Partial fills are included in total cost/volume analytics and accumulated into the next full-tank interval.

### F5. Accurate Full-to-Full Fuel Efficiency Calculation
- **Description:** Compute `km/L` only across valid full-to-full measurement intervals.
- **Rules:**
  1. Sort fuel logs for the vehicle chronologically by odometer (and timestamp tie-breaker).
  2. An efficiency interval starts at a `Full Tank` log $A$ and ends at the next `Full Tank` log $B$.
  3. Any `Partial Tank` logs between $A$ and $B$ have their fuel volumes summed into the interval's total fuel consumed:
     $$\text{Efficiency (km/L)} = \frac{\text{Odometer}_B - \text{Odometer}_A}{\text{Volume}_B + \sum \text{Volume}_{\text{partial between } A \text{ and } B}}$$
  4. If $\text{Odometer}_B \le \text{Odometer}_A$ or total volume $\le 0$, the interval is invalid and excluded.
  5. **Never display misleading efficiency values:** When fewer than 2 full-tank logs exist (or no valid interval exists), display an explicit insufficient-data state (e.g., `"Butuh minimal 2 pengisian penuh untuk menghitung konsumsi BBM"`).

### F6. Service and Maintenance Logging
- **Description:** Record vehicle maintenance, repairs, and routine services.
- **Fields:** Vehicle, date/time, odometer (`km`), category (Oil Change, Tire, Brake, Engine, Electrical, Body, Tax/STNK, Other), title/description, total cost (`IDR`), workshop name (optional), notes (optional).
- **Acceptance Criteria:**
  - Total cost `>= 0` (allows free warranty/recall entries).
  - Odometer `>= 0`.

### F7. Unified Transaction History (Activity)
- **Description:** Chronological feed combining Fuel Logs and Service Logs for the active vehicle (or all vehicles).
- **Acceptance Criteria:**
  - Filterable by type (All / Fuel / Service) and searchable by notes/workshop/station.
  - Tapping an item opens details with Edit and Delete actions.

### F8. Dashboard Overview (Home)
- **Description:** At-a-glance summary for the active vehicle.
- **Widgets:**
  - Active vehicle selector header & latest odometer.
  - Monthly fuel + service expense summary (`IDR`).
  - Latest valid fuel efficiency (`km/L`) or clear insufficient-data badge.
  - Next upcoming maintenance reminder card.
  - Recent 3–5 transactions.

### F9. Expense and Fuel Efficiency Analytics (Insights)
- **Description:** Visual charts powered by FL Chart.
- **Charts:**
  - Monthly expense breakdown (Fuel vs. Service stacked/grouped bar chart).
  - Fuel efficiency trend (`km/L` line chart over valid full-to-full intervals).
  - Cost per kilometer (`IDR/km`) and category breakdown.
- **Acceptance Criteria:**
  - Timeframe selector (e.g., 3M, 6M, 1Y, All).
  - Empty states when insufficient data exists.

### F10. Date-Based and Odometer-Based Maintenance Reminders
- **Description:** Create reminders triggered by a target date, a target odometer reading, or whichever comes first.
- **Fields:** Vehicle, title, type (`date`, `odometer`, `both`), target date, interval days (optional), target odometer (`km`), interval km (optional), status (`active`, `completed`, `snoozed`), notification enabled.
- **Acceptance Criteria:**
  - Date-based reminders schedule local notifications via `flutter_local_notifications`.
  - Odometer-based reminders evaluate against the vehicle's latest logged odometer and show progress/due badges in-app.
  - Completing a reminder can optionally create a recurring next reminder.

### F11. Application Settings
- **Description:** Configure theme mode (System / Light / Dark), currency/unit display preferences, notification toggles, and app info.
- **Acceptance Criteria:**
  - Settings persist locally in Shared Preferences.

### F12. Light and Dark Themes
- **Description:** Full Material 3 light and dark theme support using the Modern Automotive Minimalism palette.
- **Acceptance Criteria:**
  - Accessible contrast ratios (WCAG AA minimum) in both light and dark modes.
  - Instant theme switching without app restart.

---

## 5. Navigation Structure

- **4 Bottom Navigation Destinations:**
  1. `Home` (`/home`) — Dashboard overview
  2. `Activity` (`/activity`) — Unified transaction history
  3. `Insights` (`/insights`) — Expense & efficiency analytics
  4. `Garage` (`/garage`) — Vehicles, reminders & settings
- **Central Quick Add Action:**
  - Elevated center `+` button in the bottom navigation bar.
  - Opens a clean modal bottom sheet with two primary actions:
    - **Catat Pengisian BBM** (Add Fuel Log)
    - **Catat Servis & Perawatan** (Add Service Log)
