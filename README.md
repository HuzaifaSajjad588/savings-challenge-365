<div align="center">

# Gullak — 365-Day Savings Challenge

**A calm, warm, 100% offline Flutter app to save Rs 66,795 one tile at a time.**

![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter)
![Dart](https://img.shields.io/badge/Dart-Null%20Safe-0175C2?style=flat-square&logo=dart)
![State](https://img.shields.io/badge/State-Riverpod-00A8E8?style=flat-square)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=flat-square&logo=android)
![Offline](https://img.shields.io/badge/Storage-100%25%20Offline%20JSON-D97757?style=flat-square)

</div>

---

## Overview

The **365-Day Savings Challenge** turns saving money into a flexible, calm to-do list. You have **365 tiles** (`Rs 1` to `Rs 365`), totaling **Rs 66,795** ($\frac{365 \times 366}{2}$). Mark any amount on any date in any order—even multiple tiles on the same day—while tracking streaks, payment places, and progress toward your personal goal.

---

## Features

| Feature | Highlights |
|---|---|
| **Home & Goal Card** | Custom goal name, optional photo & target amount (capped at 100%), animated total saved, progress bar, streaks, Today's Suggestion, Surprise Me, and Recent Entries. |
| **I have Rs X** | Enter cash on hand and get the **fewest unmarked tiles** that sum to `X` (or closest below `X`) via debounced 0/1 knapsack DP, with editable chips before marking. |
| **Tiles Grid** | Interactive `1..maxAmount` grid with `All / Pending / Done` filters, numeric search, single-tap mark/edit/undo sheets, and **Multi-Select** batch saving. |
| **Payment Places** | Tag every saving as **Cash**, **Easypaisa**, **JazzCash**, or **Bank** (older entries default to Cash), with totals broken down on Trends. |
| **Calendar** | Monthly heatmap shaded by daily saving totals; tap any non-future date to inspect entries or add a saving for that date. |
| **Trends** | Cumulative actual vs. on-plan line chart (`fl_chart`), monthly bar chart, ahead/behind plan in `Rs`, highest day, average per active day, and projected finish date. |
| **Settings & Backup** | Light / Dark / System theme, editable start date & max amount, optional daily local notification reminder, `.json` backup export/import (backward-compatible with v1 backups), and double-confirmed reset. |

---

## Design System

Warm, minimal Material 3 styling inspired by editorial paper interfaces:
- **Light:** `#FAF9F5` background · `#FFFFFF` cards · `#F0EEE6` secondary · `#E8E6DC` 1px borders
- **Dark:** `#262624` background · `#30302E` cards · `#1F1E1D` secondary · `#3D3D3A` 1px borders
- **Accent:** `#D97757` (Terracotta)
- **Typography:** Bundled `Source Serif 4` for headings & large totals, `Inter` for body & tile numbers.

---

## Project Structure

```text
lib/
├── core/
│   ├── services/        # NotificationService, GoalPhotoService
│   ├── theme/           # Single-source Light & Dark Material 3 theme
│   └── utils/           # Calendar-date math, formatters, TileMatcher (DP)
├── data/
│   ├── models/          # ChallengeConfig, SavingEntry, AppSettings
│   ├── providers/       # Riverpod Notifiers (ChallengeNotifier, SettingsNotifier)
│   └── repositories/    # SharedPreferences JSON storage & backup validation
├── features/
│   ├── home/            # Home screen + Goal Card
│   ├── tiles/           # 1..365 grid, filters, search, multi-select
│   ├── calendar/        # Monthly heatmap & day detail sheet
│   ├── trends/          # Line/bar charts, pace insights, payment place totals
│   ├── settings/        # Theme, config, reminders, JSON backup, reset
│   └── shell/           # 5-tab NavigationBar shell
└── widgets/             # SectionCard, AnimatedRupeeText, sheets
```

For a file-by-file walkthrough, see [`PROJECT_GUIDE.md`](PROJECT_GUIDE.md) or [`365_Savings_Challenge_Guide.pdf`](365_Savings_Challenge_Guide.pdf).

---

## Getting Started

```bash
# 1. Install dependencies
flutter pub get

# 2. Static analysis & tests
flutter analyze
flutter test

# 3. Run on a connected Android device
flutter run

# 4. Build release APK
flutter build apk --release
```

The release APK is generated at `build/app/outputs/flutter-apk/app-release.apk`.

---

## Verification

- `flutter analyze`: **0 issues**
- `flutter test`: **19 / 19 unit & widget tests passing**
- `flutter build apk --release`: **Built cleanly**
