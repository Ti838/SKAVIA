# SKAVIA UI/UX Design System

## 1. Web Platform (`admin-web`)
- **Theme Foundation:** White-surface enterprise interface paired with blue (`--brand-primary`) and violet accent hierarchy (`design-tokens` CSS variables in `globals.css`), subtle neutral canvas/surface separation, clear typography (`Inter` + `Plus Jakarta Sans` + `Noto Sans Bengali` via `@fontsource-variable/*`).
- **Core Primitives (`admin-web/src/components/ui/`):** `KpiCard`, `DataTable`, `SideDrawer`, `ConfirmModal`, `StatusBadge`, `StatePanels` (`LoadingPanel`, `ErrorPanel`).
- **4 Independent Portals (`admin-web/src/components/shell/`):** `AdminShell`, `TopBar`, `CommandPalette`, `StepUpModal`, `SessionProvider` serving Super Admin, Company Admin, Branch Manager, and Staff cleanly.

## 2. Flutter Cross-Platform Design System (`lib/app/theme/` & `lib/shared/`)
- **Material 3 Tokens:** `AppColors`, `AppDimensions`, `AppTypography`, `SkaviaSurfaceTokens`, `AppThemeLight`, `AppThemeDark`.
- **Responsive Breakpoints:**
  - `< 760dp` (Android phones, iPhones): 5-tab `DashboardBottomNavBar` with WCAG pill active indicators.
  - `>= 760dp` (iPad, Android tablets, Windows & macOS desktops): Adaptive `DashboardNavigationRail` (compact `760–1119dp`, extended labels `>= 1120dp`) with `Ctrl+1..5` keyboard shortcuts and `maxWidth: 1200` centered content frame.
