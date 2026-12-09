# DESIGN.md — PaceKeong Design System

**Visual Direction:** Kinetic Daylight & Asphalt  
**Influences:** Strava (athletic clarity & shareable run cards) × Nike Run Club (high-contrast numeric hierarchy) × Astryx Stone (warm neutral layered tokens)  
**Target Platform:** Flutter Mobile (Android primary, iOS cross-platform)  
**Supported Modes:** Light (Daylight Outdoor) & Dark (Asphalt Night/OLED)

---

## 1. UI/UX Research & Design Principles for Running Apps

1. **Outdoor Glare Legibility First:** Runners check their phones immediately after finishing a run under bright sunlight or early morning darkness. Primary surfaces avoid harsh `#FFFFFF` glare by using warm stone off-white (`#FAF9F6`) in Light mode and deep low-glare asphalt (`#111317`) in Dark mode, with WCAG AA+ contrast (>= 4.5:1 for body, >= 7:1 for key metrics).
2. **Numbers Are the Hero (Tabular Figures):** Pace (`8'23"/km`), distance (`10.53 km`), heart rate (`152 bpm`), and countdown days (`187d`) must be scannable in under 1 second. Numeric displays use bold weights with tabular figures (`fontFeatures: [FontFeature.tabularFigures()]`) so splits tables align cleanly.
3. **Color Theory & Athletic Psychology:**
   - **Warm Neutral Foundation (60%):** Stone off-white (`#FAF9F6`) / Asphalt (`#111317`) keeps telemetry calm and reduces eye fatigue.
   - **Surface Elevation via Tone & 1px Hairline Border (30%):** Clean flat cards with subtle `1px` borders (`#E3E0D8` light / `#2F3542` dark) instead of heavy drop shadows or glassmorphism slop.
   - **Kinetic Burnt Orange Accent (10%):** `#D94414` (Light, 5.1:1 contrast with white) / `#FF6A3D` (Dark, 6.8:1 contrast with `#111317`). Orange communicates energy, momentum, and running heritage without the alarm connotation of pure red.
   - **Semantic Heart-Rate & Readiness Palette (Functional Only):**
     - **Zone 1–2 Aerobic / On-Track:** `#1E874B` (Emerald Green) — calm endurance & fat-burning zone.
     - **Zone 3 Tempo / Caution / Cardiac Drift:** `#C27803` (Amber Ochre) — controlled effort or drift alert.
     - **Zone 4–5 Threshold / Deload / Fatigue:** `#CC2E2E` (Crimson Red) — peak effort or overtraining warning.
     - **Recovery / Sleep / Wellness:** `#2563EB` (Cobalt Blue) — calm physiological recovery signals.
4. **One-Handed Thumb Ergonomics:** Bottom navigation bar (`68dp` height, 5 tabs max), primary actions placed in the lower third, minimum `48dp` touch targets on every interactive control.
5. **Honest States (Zero Fake Data):** Every data-driven screen defines Empty, Loading, Error, and Populated states cleanly.

---

## 2. Layered Token Architecture (Astryx-Inspired)

Tokens follow a strict two-layer separation: **Primitives** (raw palette & scale) → **Semantics** (Light/Dark theme roles). Never hardcode raw hex values in screens or components.

### Color Tokens

| Semantic Token | Light Mode (Daylight) | Dark Mode (Asphalt) | Usage |
| :--- | :--- | :--- | :--- |
| `color/bg/canvas` | `#FAF9F6` | `#111317` | Main scaffold background |
| `color/bg/surface` | `#FFFFFF` | `#1A1D24` | Cards, bottom nav, sheets |
| `color/bg/muted` | `#F1EFEA` | `#242833` | Secondary containers, pills, metric tiles |
| `color/border/default` | `#E3E0D8` | `#2F3542` | 1px card strokes, dividers |
| `color/text/primary` | `#16181D` | `#F4F5F7` | Headings, primary metrics |
| `color/text/secondary` | `#575B66` | `#A7AEBC` | Labels, units, timestamps |
| `color/brand/primary` | `#D94414` | `#FF6A3D` | Primary CTA, active nav, GPS route line |
| `color/status/aerobic` | `#1E874B` | `#34D399` | Zone 2, completed session, healthy load |
| `color/status/caution` | `#C27803` | `#FBBF24` | Cardiac drift warning, shoe > 80% mileage |
| `color/status/danger` | `#CC2E2E` | `#F87171` | Deload alert, pace surge anomaly |
| `color/status/recovery` | `#2563EB` | `#60A5FA` | Sleep, Resting HR, recovery sessions |

### Spacing & Radius Scale (4px Base Grid)

- **Spacing:** `xs = 4`, `sm = 8`, `md = 16`, `lg = 24`, `xl = 32`
- **Radius:** `sm = 8` (buttons, inputs), `md = 12` (cards, metric tiles), `lg = 16` (bottom sheets, preview canvas), `full = 999` (status chips, avatar)

---

## 3. Typography (`Plus Jakarta Sans`)

Chosen for its crisp geometric clarity at small mobile sizes, strong bold display presence for athletic numerals, and full Indonesian diacritic support.

| Role | Size / Line Height | Weight | Usage |
| :--- | :--- | :--- | :--- |
| `display/hero` | `36px / 40px` | ExtraBold (800) | Race countdown days, Run Share Studio primary distance |
| `title/screen` | `22px / 28px` | Bold (700) | Top AppBar screen titles |
| `title/section` | `16px / 22px` | Bold (700) | Card headers, section headings |
| `metric/value` | `20px / 24px` | Bold (700) | Pace, HR, weekly km values (tabular figures) |
| `body/default` | `14px / 20px` | Regular (400) | Coaching notes, empty states, descriptions |
| `label/meta` | `12px / 16px` | SemiBold (600) | Metric unit captions, chip labels, nav labels |

---

## 4. Core Mobile Screens & Information Architecture

1. **Home Dashboard (`/dashboard`):** Race Countdown Banner → Today's Workout Card (target distance, HR zone, recommended shoe) → Weekly Volume Progress Bar → Latest Synced Run Summary.
2. **Training Plan (`/plan`):** Phase Progress Pill (Base / Endurance / Peak / Taper) → Horizontal Week Selector → Daily Session Cards with status badges (Completed, Today, Upcoming, Missed).
3. **Runs & Analytics (`/activities`):** Synced run feed with pace/HR/drift pills → Activity Detail with Pace vs HR chart, per-km splits table (highlighting surge/run-walk), Shoe selector, and **"Share Run"** CTA.
4. **Run Share Studio (`/share-studio`):** Live 9:16 / 1:1 / Transparent Sticker preview canvas with photo background, readability scrim, crisp vector GPS polyline (`#FC4C02` / white / custom), draggable stat blocks, template switcher, metric toggles, and Save/Share HD button.
5. **Shoe Closet (`/shoes`):** Active rotation cards with visual foam mileage progress bars (`current_km / max_km`), assigned role tags (Easy, Tempo, Long Run, Race), and warning state at >= 80% wear.
6. **Profile & Settings (`/profile`):** Intervals.icu connection status + Sync Now, HR Zone thresholds, Appearance switcher (System / Light / Dark).
