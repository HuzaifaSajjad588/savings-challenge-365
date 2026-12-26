# 365-Day Savings Challenge — Complete Project Guide

This document explains **every file, folder, class, package, and configuration** created in this project so you can easily understand, maintain, or extend the app.

---

## 1. High-Level Overview

- **Goal:** Track the 365-day money saving challenge (`Rs 1` to `Rs 365`, totaling `Rs 66,795`).
- **How it works:** You can mark **any amount on any date, in any order**, including multiple tiles on the same day. Each amount can only be saved once.
- **100% Offline:** All data is saved locally on your phone as JSON using `SharedPreferences`. No account, server, or internet connection is required.
- **State Management:** `flutter_riverpod` (`NotifierProvider`) keeps Home, Tiles, Calendar, and Trends in sync automatically whenever you mark, edit, or undo a tile.

---

## 2. Folder & File Breakdown

### Entry Point
- **`lib/main.dart`**
  - Initializes Flutter bindings, loads `SharedPreferences` before the app starts, initializes `NotificationService`, and wraps `SavingsChallengeApp` in Riverpod's `ProviderScope` (overriding `sharedPreferencesProvider`).
  - `SavingsChallengeApp` watches `settingsProvider` so switching between **Light**, **Dark**, and **System** theme updates the entire app immediately.

---

### `lib/core/` — Theme, Services & Utilities

- **`lib/core/theme/app_theme.dart`**
  - Single source of truth for all colors, fonts, card borders, buttons, inputs, and navigation bar styles.
  - `AppColors` (`ThemeExtension<AppColors>`): holds the Light and Dark color tokens (`background`, `surface`, `secondarySurface`, `accent`, `mainText`, `mutedText`, `border`), accessible anywhere via `context.appColors`.
  - `AppTheme.light()` / `AppTheme.dark()`: configures Material 3 with `SourceSerif4` for headings/large numbers, `Inter` for body text, 1px borders, 12–16px rounded corners, and zero heavy shadows or gradients.

- **`lib/core/services/notification_service.dart`**
  - `NotificationService.instance`: wraps `flutter_local_notifications` + `timezone` to schedule or cancel an offline daily reminder notification at the user's chosen hour and minute.

- **`lib/core/utils/date_utils.dart`**
  - `ChallengeDateUtils`: handles **calendar-date math** (ignoring hours/minutes and Daylight Saving Time shifts):
    - `normalize(dt)` — strips time-of-day to midnight.
    - `calendarDaysBetween(from, to)` — exact calendar day difference using UTC midnights.
    - `challengeDayNumber(startDate)` — 1-based day number (`Day 1 = startDate`).
    - `isFutureDate(date)` — prevents saving or tapping future dates.
    - `calculateStreaks(savedDates)` — computes `(current, best)` streaks in calendar days (a streak stays alive if you saved today or yesterday).

- **`lib/core/utils/formatters.dart`**
  - `AppFormatters`: formats numbers and dates consistently using `intl`:
    - `formatRupees(66795)` → `"Rs 66,795"`
    - `formatCompactAmount(1500)` → `"1.5k"` (used on calendar cells and chart axes)
    - `formatDate`, `formatShortDate`, `formatMonthYear`, `formatShortMonth`, `formatTime`.

---

### `lib/data/` — Models, Storage & State

- **`lib/data/models/challenge_config.dart`**
  - `ChallengeConfig`: stores `startDate` (normalized to calendar date) and `maxAmount` (default `365`).
  - `goal` getter computes `maxAmount * (maxAmount + 1) ~/ 2` (`66,795` when `maxAmount = 365`).
  - Includes `toJson()` and `fromJson()` with validation (`1 <= maxAmount <= 10000`).

- **`lib/data/models/saving_entry.dart`**
  - `SavingEntry`: represents one completed tile with `amount` (unique), `savedAt` (`DateTime`), and optional `note` (`String?`).
  - Includes `copyWith()`, `toJson()`, and `fromJson()`.

- **`lib/data/models/app_settings.dart`**
  - `AppSettings`: stores `themeMode` (`light` / `dark` / `system`), `reminderEnabled`, `reminderHour`, and `reminderMinute`.

- **`lib/data/repositories/challenge_repository.dart`**
  - `ChallengeRepository`: reads and writes JSON strings to `SharedPreferences`:
    - `loadChallengeData()` — safely decodes saved data; returns `null` if empty or corrupted so the app never crashes.
    - `saveChallengeData(...)` / `clearChallengeData()`
    - `loadSettings()` / `saveSettings(...)`
    - `exportBackupJson(...)` — creates a formatted `.json` backup string.
    - `parseBackupJson(...)` — strictly validates imported JSON (checks structure, positive amounts, `amount <= maxAmount`, no duplicate amounts, no future dates) and throws a `FormatException` if invalid **without overwriting existing data**.

- **`lib/data/providers/challenge_provider.dart`**
  - `ChallengeState`: immutable snapshot of `config` + `entriesByAmount` (`Map<int, SavingEntry>`).
    - `totalSaved` is **always calculated** by summing `entriesByAmount.values` (never stored separately).
    - Also provides `remainingAmount`, `tilesDoneCount`, `progress`, `entriesSortedDesc`, `entriesByDay`, `streaks()`, `suggestedTile()`, and `pendingAmounts`.
  - `ChallengeNotifier`:
    - `markTiles(amounts, savedAt, note)` — ignores duplicates and out-of-range amounts; persists and returns newly added entries for Undo.
    - `updateEntry(amount, savedAt, note)` — edits an existing entry's date or note.
    - `unmarkTiles(amounts)` / `restoreEntries(entries)` — powers Undo and deletion.
    - `updateConfig(startDate, maxAmount)` — updates challenge settings and trims entries above the new `maxAmount` (after UI confirmation).
    - `importBackup(data)` / `resetAll()`.

- **`lib/data/providers/settings_provider.dart`**
  - `SettingsNotifier`: manages `AppSettings` (`setThemeMode`, `setReminder`) and persists changes via `ChallengeRepository`.

---

### `lib/widgets/` — Reusable UI Components

- **`lib/widgets/section_card.dart`**
  - `SectionCard`: reusable 1px-bordered rounded card (`BorderRadius.circular(14)`) matching the calm theme.
- **`lib/widgets/animated_counter.dart`**
  - `AnimatedRupeeText`: uses `TweenAnimationBuilder<int>` to smoothly count up/down when `totalSaved` changes.
- **`lib/widgets/empty_state_view.dart`**
  - `EmptyStateView`: clean empty-state layout with icon, title, and subtitle.
- **`lib/widgets/saving_sheets.dart`**
  - `showMarkTilesSheet(...)`: bottom sheet to confirm 1 or multiple pending tiles with a date picker (capped at today) and optional note, triggers light haptic feedback, and shows an **Undo** snackbar.
  - `showEntryDetailSheet(...)`: bottom sheet for an already-saved tile to view time, edit date/note, or undo/remove it.
  - `showMarkedUndoSnackBar(...)`: floating snackbar with an **Undo** button that immediately reverts the mark.

---

### `lib/features/` — The 5 App Screens + Shell

- **`lib/features/shell/app_shell.dart`**
  - `AppShell`: hosts the top `AppBar`, `IndexedStack` (preserving scroll/filter state across tabs), and the 5-tab Material 3 `NavigationBar` (**Home**, **Tiles**, **Calendar**, **Trends**, **Settings**).
- **`lib/features/home/home_screen.dart`**
  - `HomeScreen`:
    - Hero card with animated `Total Saved`, `"of Rs 66,795"`, animated progress bar, percentage, and current challenge day.
    - 2×2 stat cards: **Remaining**, **Tiles Done**, **Current Streak**, **Best Streak**.
    - **Today's Suggestion** card: suggests the tile matching today's challenge day number (or the smallest unmarked tile if already done / past day 365), with **Mark as saved**, **Pick another amount**, and **Surprise me** buttons.
    - **Recent Entries** list (tap any row to edit or undo).
- **`lib/features/tiles/tiles_screen.dart`**
  - `TilesScreen`:
    - Responsive grid of all tiles from `1` to `maxAmount` with `AnimatedContainer` fill + check icon for completed tiles.
    - Numeric search bar + `All / Pending / Done` filter chips.
    - **Multi-select mode** (via **Select** button or long-press on a pending tile) with a live bottom bar showing selected count and total `Rs` before confirming.
- **`lib/features/calendar/calendar_screen.dart`**
  - `CalendarScreen`:
    - Monthly summary card (month total + active days) and monthly calendar grid.
    - Days with savings are shaded in terracotta (`#D97757`) with opacity scaled to that day's saving total, displaying the compact amount saved.
    - Future dates are disabled; tapping any past/current date opens a bottom sheet showing that day's entries and an **Add** button pre-filled with that date.
- **`lib/features/trends/trends_screen.dart`**
  - `TrendsScreen`:
    - Ahead/behind plan banner comparing actual total saved against the ideal on-plan total ($n(n+1)/2$).
    - **Cumulative Progress** line chart (`fl_chart`): actual saved curve vs. dashed on-plan curve.
    - **Monthly Savings** bar chart (`fl_chart`).
    - Insight cards: **Highest Day**, **Avg / Active Day**, and **Projected Finish Date**.
- **`lib/features/settings/settings_screen.dart`**
  - `SettingsScreen`:
    - **Theme**: `SegmentedButton` for Light / Dark / System.
    - **Challenge**: Change start date and maximum amount (warns and asks for confirmation if lowering `maxAmount` would delete completed tiles).
    - **Daily Reminder**: Toggle + time picker wired to `NotificationService`.
    - **Backup & Data**: Export `.json` backup via system share sheet (`share_plus` + `path_provider`), Import `.json` backup via `file_picker` with validation & preview confirmation, and **Reset all data** with double confirmation.

---

## 3. Assets & Android Configuration

- **`assets/fonts/`**
  - `SourceSerif4-Variable.ttf` (headings and large rupee totals)
  - `Inter-Variable.ttf` (body text, labels, tile numbers)
- **`assets/icon/app_icon.png`**
  - Minimalist terracotta (`#D97757`) and warm-paper (`#FAF9F5`) icon, generated into Android launcher & adaptive icons via `flutter_launcher_icons`.
- **`pubspec.yaml`**
  - Packages: `flutter_riverpod`, `shared_preferences`, `fl_chart`, `intl`, `flutter_local_notifications`, `timezone`, `file_picker`, `path_provider`, `share_plus`, and dev package `flutter_launcher_icons`.
- **`android/app/src/main/AndroidManifest.xml`**
  - App label set to `"365 Savings"` and `POST_NOTIFICATIONS` permission added for Android 13+ reminders.
- **`android/app/build.gradle.kts` & `android/gradle.properties`**
  - `compileSdk = 37` and `isCoreLibraryDesugaringEnabled = true` with `desugar_jdk_libs:2.1.4` (required by `flutter_local_notifications`).
  - `kotlin.incremental=false` in `gradle.properties` for reliable Windows release builds.

---

## 4. Tests & Build Output

- **`test/challenge_logic_test.dart`** (10 unit tests)
  - Verifies `Rs 66,795` goal & formatting, marking `Rs 365` on Day 1, marking all `1..365` tiles, duplicate-amount prevention, Undo + restore, Today's Suggestion fallback, calendar-date streaks across midnight & multiple entries per day, corrupted `SharedPreferences` resilience, invalid backup rejection, and valid backup round-trip.
- **`test/widget_test.dart`** (3 widget tests)
  - Verifies all 5 navigation tabs, marking Today's Suggestion + Undo snackbar on Home, and switching to Dark theme in Settings.
- **Release APK**
  - Built at `build/app/outputs/flutter-apk/app-release.apk` (`54.1MB`).
- **Quick Reference**
  - See `README.md` for standard `flutter analyze`, `flutter test`, `flutter run`, and `flutter build apk --release` commands.
