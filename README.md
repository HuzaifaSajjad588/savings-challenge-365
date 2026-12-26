<div align="center">

<img src="assets/icon/app_icon.png" alt="Gullak logo" width="88" />

# Gullak

**Save Rs 66,795 in 365 days — one calm, offline tile at a time.**

<p>
  <a href="https://huzaifasajjad588.github.io/savings-challenge-365/app/">
    <img src="https://img.shields.io/badge/Web%20App-Open%20PWA-D97757?style=for-the-badge" alt="Web App" />
  </a>
  <a href="https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/Gullak.apk">
    <img src="https://img.shields.io/badge/Android%20APK-Download-141413?style=for-the-badge&logo=android&logoColor=3DDC84" alt="Download Android APK" />
  </a>
  <a href="https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/GullakSetup.exe">
    <img src="https://img.shields.io/badge/Windows-Setup.exe-141413?style=for-the-badge&logo=windows&logoColor=0078D6" alt="Download Windows Installer" />
  </a>
  <a href="https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/Gullak.AppImage">
    <img src="https://img.shields.io/badge/Linux-AppImage-141413?style=for-the-badge&logo=linux&logoColor=FCC624" alt="Download Linux AppImage" />
  </a>
  <a href="https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/Gullak.dmg">
    <img src="https://img.shields.io/badge/macOS-Universal%20.dmg-141413?style=for-the-badge&logo=apple&logoColor=FFFFFF" alt="Download macOS DMG" />
  </a>
</p>

<p>
  <a href="https://github.com/HuzaifaSajjad588/savings-challenge-365/actions/workflows/deploy_web.yml">
    <img src="https://img.shields.io/github/actions/workflow/status/HuzaifaSajjad588/savings-challenge-365/deploy_web.yml?style=flat-square&label=Deploy%20PWA" alt="Deploy PWA status" />
  </a>
  <a href="https://github.com/HuzaifaSajjad588/savings-challenge-365/releases">
    <img src="https://img.shields.io/github/v/release/HuzaifaSajjad588/savings-challenge-365?style=flat-square&label=Release&color=D97757" alt="Latest Release" />
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-141413?style=flat-square" alt="MIT License" />
  </a>
</p>

</div>

---

<p align="center">
  <img src="docs/screenshots/laptop_home_light.png" alt="Gullak dashboard on laptop (light mode)" width="100%" />
</p>

<p align="center">
  <img src="docs/screenshots/phone_home_light.png" alt="Gullak Home screen on phone (light mode)" width="31%" />
  &nbsp;
  <img src="docs/screenshots/phone_tiles_dark.png" alt="Gullak Tiles grid on phone (dark mode)" width="31%" />
  &nbsp;
  <img src="docs/screenshots/phone_trends_light.png" alt="Gullak Trends charts on phone (light mode)" width="31%" />
</p>

---

## Why Gullak

Most savings trackers lock you into rigid daily amounts or require an account before you can even start. **Gullak** treats the 365-day challenge like a calm, offline to-do list: save big on payday, save small on quiet days, and keep full control of your data.

## Features

| Feature | What it does |
|---|---|
| **Flexible 1–365 Tiles** | Mark any tile on any date, in any order, with multi-select and instant Undo. |
| **I have Rs X** | Enter cash on hand and get the fewest unmarked tiles that match or come closest below it. |
| **Goal Card** | Set a personal goal name, optional target amount, and (on mobile) a photo. |
| **Payment Places** | Tag entries as **Cash**, **Easypaisa**, **JazzCash**, or **Bank** and view totals on Trends. |
| **Calendar & Trends** | Monthly saving heatmap, cumulative actual vs. on-plan line chart, and projected finish date. |
| **Optional Drive Sync** | Back up to your own private Google Drive `appDataFolder` on Web, with zero shared database. |

## How the challenge works

1. You start with **365 tiles** numbered `Rs 1` through `Rs 365`.
2. Each tile can be marked **only once**; saving all of them totals **Rs 66,795** (`365 × 366 / 2`).
3. Mark tiles in any order—even multiple tiles on the same day—and watch your streaks and progress grow.

## Privacy

- **Local-first by default:** All tiles, notes, and goals stay on your device (`SharedPreferences`).
- **No backend or tracking:** No developer server, ads, or analytics.
- **Optional Google Drive sync:** If you sign in on the Web App, your Google email identifies your account locally and syncs one JSON file (`savings_challenge_backup.json`) solely inside your own hidden Drive `appDataFolder`. See the [Privacy Policy](https://huzaifasajjad588.github.io/savings-challenge-365/privacy.html).

## Install

- **Web App (Phone & Desktop PWA):** Open [**huzaifasajjad588.github.io/savings-challenge-365**](https://huzaifasajjad588.github.io/savings-challenge-365/) and choose **Add to Home Screen** / **Install**.
- **Android:** Download [`Gullak.apk`](https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/Gullak.apk) from the [Latest Release](https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest).
- **Windows:** Download [`GullakSetup.exe`](https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/GullakSetup.exe) (unsigned installer: click *More info → Run anyway* if SmartScreen prompts).
- **Linux:** Download [`Gullak.AppImage`](https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/Gullak.AppImage) or [`Gullak-linux.tar.gz`](https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/Gullak-linux.tar.gz).
- **macOS (Intel & Apple Silicon):** Download [`Gullak.dmg`](https://github.com/HuzaifaSajjad588/savings-challenge-365/releases/latest/download/Gullak.dmg) (unsigned app: right-click → *Open* on first launch).

## Build from source

```bash
git clone https://github.com/HuzaifaSajjad588/savings-challenge-365.git
cd savings-challenge-365
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Documentation

- [Project Guide (Architecture & File Map)](docs/PROJECT_GUIDE.md)
- [Project Guide (PDF)](docs/365_Savings_Challenge_Guide.pdf)
- [Google Cloud & OAuth Verification Setup](docs/GOOGLE_CLOUD_SETUP.md)
