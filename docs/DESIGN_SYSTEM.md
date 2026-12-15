# Design System: FuelLog — Modern Automotive Minimalism

## 1. Design Philosophy

FuelLog embodies **Modern Automotive Minimalism**: crisp instrument-cluster clarity, high-contrast scannable metrics, generous whitespace, subtle 1px borders, and restrained use of color so status indicators and primary actions stand out immediately.

### Principles
- **Clarity Over Decoration:** Avoid heavy drop shadows, glossy gradients, and visual clutter. Use surface elevation via subtle background shifts and `1px` borders.
- **Instrument-Cluster Typography:** Numbers (odometer, `IDR`, `km/L`) use tabular figures (`fontFeatures: [FontFeature.tabularFigures()]`) so columns and cards align cleanly.
- **Purposeful Color:** Emerald (`#10B981`) is reserved for primary actions, active states, and positive efficiency indicators. Amber and Red are reserved for maintenance warnings and destructive/error states.
- **Accessible by Default:** Minimum `48x48dp` touch targets and WCAG AA contrast in both Light and Dark modes.

---

## 2. Color Palette & Semantic Tokens

### Core Brand & Neutral Palette
| Token | Hex | Usage |
|---|---|---|
| `primary` | `#10B981` | Primary CTA, active nav indicator, positive trend |
| `deepForest` | `#064E3B` | Dark accent, primary container in dark mode, high-emphasis badges |
| `mint` | `#D1FAE5` | Soft primary container in light mode, selected chip fill |
| `lightBackground` | `#F5F7F6` | Light mode scaffold background |
| `darkSurface` | `#111827` | Dark mode scaffold/surface base |
| `success` | `#22C55E` | Completed service, healthy efficiency, active status |
| `warning` | `#F59E0B` | Approaching maintenance reminder, partial-tank notice |
| `error` | `#EF4444` | Overdue reminder, validation error, delete actions |

### Light Mode Surface & Text Hierarchy
- **Background:** `#F5F7F6`
- **Surface / Card:** `#FFFFFF`
- **Surface Variant / Subtle Fill:** `#ECF0EE`
- **Border / Divider:** `#E2E8E5`
- **Text Primary:** `#0F172A`
- **Text Secondary:** `#475569`
- **Text Muted:** `#64748B`

### Dark Mode Surface & Text Hierarchy
- **Background:** `#0B0F19`
- **Surface / Card:** `#111827`
- **Surface Variant / Subtle Fill:** `#1F2937`
- **Border / Divider:** `#273244`
- **Text Primary:** `#F8FAFC`
- **Text Secondary:** `#CBD5E1`
- **Text Muted:** `#94A3B8`

---

## 3. Typography

- **Font Family:** `Plus Jakarta Sans` (bundled locally in `assets/fonts/PlusJakartaSans.ttf` for 100% offline reliability).

### Type Scale
| Role | Size / Line Height | Weight | Usage |
|---|---|---|---|
| `displayLarge` | 32 / 40 | Bold (700) | Hero KPI (e.g., Monthly Total `Rp 1.250.000`) |
| `headlineMedium` | 22 / 28 | Bold (700) | Screen titles, large metric values |
| `titleLarge` | 18 / 24 | SemiBold (600) | Section headers, modal titles |
| `titleMedium` | 16 / 22 | SemiBold (600) | Card titles, vehicle names |
| `bodyLarge` | 15 / 22 | Regular (400) | Primary body copy, list titles |
| `bodyMedium` | 13 / 18 | Regular (400) | Subtitles, timestamps, secondary metadata |
| `labelLarge` | 14 / 20 | SemiBold (600) | Buttons, primary tabs |
| `labelSmall` | 11 / 14 | Medium (500) | Badges, bottom nav labels, unit tags |

---

## 4. Spacing, Radii & Layout Tokens

### Spacing Scale (`AppSpacing`)
- `xs`: `4.0`
- `sm`: `8.0`
- `md`: `12.0`
- `lg`: `16.0` (standard card padding & screen horizontal margin)
- `xl`: `24.0` (section separation)
- `xxl`: `32.0`

### Border Radii (`AppRadius`)
- `sm`: `8.0` (chips, small badges)
- `md`: `12.0` (inputs, buttons, list tiles)
- `lg`: `16.0` (cards, summary containers)
- `xl`: `24.0` (bottom sheets, modals)
- `full`: `999.0` (pills, Quick Add FAB)

### Elevation & Borders
- Cards use `elevation: 0` with a `1px` border (`BorderSide(color: borderToken, width: 1)`).
- Bottom navigation bar uses a subtle top `1px` border and clean surface background.

---

## 5. Core Reusable Components

1. **`AppCard`:** Standard rounded (`16px`) container with `1px` border, `16px` default padding, optional tap ripple.
2. **`MetricTile`:** Displays a concise label, prominent tabular value, unit/trend badge, and optional Lucide icon.
3. **`SectionHeader`:** Left-aligned title with optional right-aligned action link (`Lihat Semua`).
4. **`EmptyStateView`:** Centered icon container, clear Indonesian title, helpful explanation, and optional primary CTA button.
5. **`StatusBadge`:** Compact pill badge for semantic states (`success`, `warning`, `error`, `neutral`).
6. **`VehicleSelectorChip`:** Compact header pill showing active vehicle name + type icon with chevron to switch vehicles.
7. **`QuickAddSheet`:** Modal bottom sheet triggered by the central `+` button with Fuel Log and Service Log options.

---

## 6. Localization & Formatting Rules (Indonesian Initial)

- **Currency:** Indonesian Rupiah (`Rp 150.000`, no decimal places for whole IDR amounts).
- **Distance / Odometer:** Kilometers (`12.450 km`).
- **Volume:** Liters (`35,5 L` or `35.5 L` consistent with `id_ID` formatting).
- **Efficiency:** `14,2 km/L`.
- **Dates:** `id_ID` locale (e.g., `4 Des 2026`, `Min, 4 Des`).
- All user-facing strings should be structured cleanly so `flutter_localizations` / ARB files can be layered in without rewriting UI logic.

---

## 7. Brand Assets & App Icons

- **Logo Concept:** Fuel Minimalist — Concept A.
- **Source Assets (`assets/branding/`):**
  - `fuellog_logo.png` (`1254 × 1254` transparent RGBA) — used in `SplashScreen`, `OnboardingScreen`, `HomeScreen` brand header, Android native splash, and maskable/adaptive derivations.
  - `fuellog_app_icon.png` (`1254 × 1254` RGB) — source for launcher & web icons.
  - `fuellog_adaptive_foreground.png` & `fuellog_monochrome.png` (`1024 × 1024` RGBA, 62.5% safe-zone centered) — Android adaptive & themed monochrome icons over `#0B0F19`.
