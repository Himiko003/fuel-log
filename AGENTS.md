# AGENTS.md — Engineering Guidelines for FuelLog

This file defines conventions and guardrails for AI coding agents and developers working in the `fuel-log` repository.

## 1. Project Identity
- **App:** FuelLog — Personal Vehicle Management App (v1.0).
- **Mode:** 100% offline-first. **Do NOT** add authentication, cloud sync, OCR, AI features, or paid APIs in v1.0.
- **Language & Units:** Indonesian (`id_ID`) UI copy, Indonesian Rupiah (`Rp`), kilometers (`km`), liters (`L`). Keep strings cleanly structured for future localization.

## 2. Tech Stack Rules
- **State Management:** Use `flutter_riverpod`. Prefer `NotifierProvider` / `AsyncNotifierProvider` / `StreamProvider` over legacy `StateProvider` where appropriate.
- **Database:** Use `drift` (SQLite). Always keep `PRAGMA foreign_keys = ON`. Never bypass Drift with raw unvalidated SQL strings when typed queries suffice.
- **Navigation:** Use `go_router`. All 4 primary tabs (`Home`, `Activity`, `Insights`, `Garage`) live inside the `StatefulShellRoute.indexedStack`.
- **Icons:** Use `lucide_icons_flutter` consistently.

## 3. Design & UI Rules
- Follow `docs/DESIGN_SYSTEM.md` strictly (Modern Automotive Minimalism).
- **No generic default Flutter styling:** Never leave raw unstyled `Card` or default purple Material 3 colors. Always use `Theme.of(context)` and `AppColors` / `AppSpacing` / `AppRadius` tokens.
- **No heavy shadows or excessive gradients:** Use `elevation: 0` with `1px` borders.
- **Support both Light and Dark themes:** Test every new widget in both modes.
- **Tabular figures:** Apply `tabularFigures` on numeric KPIs, odometers, and currency amounts.

## 4. Domain Integrity Rules
- **Fuel Efficiency (`km/L`):** Must ONLY be calculated across valid full-to-full intervals (`isFullTank == true` start and end, summing any intermediate partial fills). Never show an estimated `km/L` when fewer than 2 valid full-tank logs exist.
- **Odometer & Amounts:** Validate `odometer >= 0`, fuel `totalCost > 0`, `pricePerLiter > 0`, `volumeLiters > 0`, and service `totalCost >= 0`.

## 5. Code Quality & Verification
- Run `flutter analyze` and `flutter test` after every meaningful change.
- Run `dart run build_runner build --delete-conflicting-outputs` whenever Drift tables or generated files change.
- Keep documentation in `docs/` up to date when architecture, schema, or phase status changes.
- Never claim a feature or test works unless verified by running the tool/command.
