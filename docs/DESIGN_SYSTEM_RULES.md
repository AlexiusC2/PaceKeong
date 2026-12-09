# PaceKeong — Figma MCP Design System Rules

This document defines how the **PaceKeong** Flutter codebase maps to its Figma Design System so design-to-code and code-to-design workflows via Figma MCP stay 100% consistent.

---

## 1. Token Definitions

All design tokens live in `mobile/lib/core/theme/` as immutable Dart `abstract final class` constants and map 1:1 to Figma Variables:

- **Colors:** `mobile/lib/core/theme/app_colors.dart`
  - Light & Dark semantic colors are resolved inside `AppTheme._buildTheme(Brightness)` in `mobile/lib/core/theme/app_theme.dart` and exposed through `Theme.of(context).colorScheme`.
  - Figma Variable Collection: `Color` (modes: `Light`, `Dark`) aliased from `Primitives`.
- **Spacing & Radii:** `mobile/lib/core/theme/app_tokens.dart`
  - `AppSpacing`: `xs (4)`, `sm (8)`, `md (16)`, `lg (24)`, `xl (32)` → Figma Collection `Spacing`.
  - `AppRadius`: `sm (8)`, `md (12)`, `lg (16)` → Figma Collection `Radius`.
- **Typography:** Configured globally in `mobile/lib/core/theme/app_theme.dart` via `GoogleFonts.plusJakartaSansTextTheme(...)`.

```dart
// Access semantic tokens via Theme, never hardcode hex values in widgets.
final colors = Theme.of(context).colorScheme;
final textTheme = Theme.of(context).textTheme;

Container(
  padding: const EdgeInsets.all(AppSpacing.md),
  decoration: BoxDecoration(
    color: colors.surface,
    borderRadius: BorderRadius.circular(AppRadius.md),
    border: Border.all(color: colors.outline),
  ),
);
```

---

## 2. Component Library

- **Shared UI Components:** `mobile/lib/core/widgets/`
  - `app_shell.dart` — Persistent 5-tab `NavigationBar` shell (`StatefulNavigationShell`).
  - `empty_state_view.dart` — Standard empty-state container with icon tile, title, body, and optional primary `FilledButton`.
- **Feature Components:** Co-located inside each feature's `presentation/` or `presentation/widgets/` directory (e.g., `mobile/lib/features/share_studio/presentation/`).
- **Architecture:** Stateless widgets by default; `ConsumerWidget` / `ConsumerStatefulWidget` (Riverpod) when reading providers. No external storybook yet; visual QA is verified via Figma + Flutter widget tests (`mobile/test/`).

---

## 3. Frameworks & Libraries

- **UI Framework:** Flutter (Dart, Material 3 `useMaterial3: true`) targeting Android & iOS.
- **State Management:** `flutter_riverpod` (`NotifierProvider` / `AsyncNotifierProvider`).
- **Navigation:** `go_router` (`StatefulShellRoute.indexedStack` for persistent tabs, top-level routes for full-screen flows like `/share-studio`).
- **Typography:** `google_fonts` (`Plus Jakarta Sans`).
- **Note on Astryx:** `@astryxdesign/core` is a React 19 + StyleX web library and is **not** installed in Flutter; PaceKeong adopts its layered token architecture and warm-stone aesthetic directly in Dart & Figma.
- **Build System:** Flutter CLI / Gradle (`mobile/android/app/build.gradle.kts`) & Xcode (`mobile/ios/`).

---

## 4. Asset Management

- App icons and launch assets live in `mobile/android/app/src/main/res/` and `mobile/ios/Runner/Assets.xcassets/`.
- Future static Flutter assets (brand mark, SVGs) will live in `mobile/assets/` and be declared in `mobile/pubspec.yaml`.
- User photos in **Run Share Studio** are loaded locally via `image_picker` and rendered on-device via `RepaintBoundary` — never uploaded to a CDN or backend server.

---

## 5. Icon System

- Default UI icons use Flutter's built-in Material Symbols/Icons (`Icons.*_outlined` for inactive states, `Icons.*_rounded` for active/selected states).
- Custom running/route vector graphics (e.g., GPS polylines in Run Share Studio) are rendered via Flutter `CustomPainter` or crisp SVG paths (`24x24` viewBox in Figma).

---

## 6. Styling Approach

- Centralized Material 3 `ThemeData` (`AppTheme.light` and `AppTheme.dark`) wired in `mobile/lib/app.dart` and controlled by `themeModeProvider` (`mobile/lib/core/theme/theme_mode_provider.dart`).
- Both Light and Dark modes are first-class and must satisfy WCAG AA contrast (`>= 4.5:1` normal text, `>= 3:1` large text/UI).
- Responsive layout: single-column mobile-first layouts wrapped in `SafeArea`, `ListView` / `SingleChildScrollView`, and `ConstrainedBox` with minimum `48dp` touch targets.

---

## 7. Project Structure

```text
PaceKeong/
├── DESIGN.md                      # Brand direction, color theory & UI guidelines
├── docs/
│   ├── PRD.md                     # Product requirements
│   ├── TECH_BLUEPRINT.md          # Backend, Intervals.icu, ML & Flutter architecture
│   └── DESIGN_SYSTEM_RULES.md     # This Figma MCP integration guide
└── mobile/
    ├── analysis_options.yaml      # Strict Dart lints
    ├── lib/
    │   ├── main.dart              # ProviderScope entry point
    │   ├── app.dart               # MaterialApp.router + ThemeMode
    │   ├── core/
    │   │   ├── routing/           # app_routes.dart, app_router.dart
    │   │   ├── theme/             # app_colors.dart, app_tokens.dart, app_theme.dart, theme_mode_provider.dart
    │   │   └── widgets/           # Reusable core widgets (AppShell, EmptyStateView)
    │   └── features/              # Feature-first modules
    │       ├── activities/
    │       ├── dashboard/
    │       ├── profile/
    │       ├── share_studio/
    │       ├── shoes/
    │       └── training_plan/
    └── test/                      # Offline widget & unit tests
```
