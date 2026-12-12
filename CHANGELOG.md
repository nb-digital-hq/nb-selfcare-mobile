# Changelog

All notable changes to NB SelfCare Mobile are documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-11

First release of NB SelfCare Mobile.

### Added

- Five tabs (Home, Food, Body, Care and Nibi), with the profile in the avatar of every header and the running fast in
  a fixed bar.
- Home: day layout with sleep, pulse and load; a dashboard of cards that can be reordered, resized and hidden; journal
  with mood, energy, stress and photo; Sunday review with the WHO-5 index.
- Food: offline catalogue of about 165 foods, barcode scanner backed by the open food catalogue, typed or dictated
  meals, scalable combos, recipes by servings, suggested menu, balance, macros, minerals, NOVA processing level and
  water.
- Body: Bluetooth smart scale with 13 metrics, manual weight, tape measure, trend weight, false-gain detector,
  milestones, progress chart and workouts in seconds.
- Care: medication and supplements with stock and discreet reminders, custom habits, guided pelvic floor, active
  breaks and eye rest, vital signs, symptoms, preventive check-ups, alcohol and tobacco, and quit counters without
  guilt.
- Fasting with protocols, phases, safety notices and a lock-screen timer (Android).
- Nibi, a dragon that reflects your habits, with coins, streak shields, shop, wardrobe and guided breathing.
- Daily energy expenditure that adjusts itself every 14 days, weekly protocol, menstrual cycle, patterns between
  habits and a PDF report.
- The 100 suite themes and an app icon per theme (Android).
- Spanish, English and Portuguese interface with a language selector; the PDF report has its own typeface.
- Sync with NB SelfCare on the desktop over the local network: QR or text pairing, encrypted transport with a pinned
  certificate, stable identities and a readable review of simultaneous changes on both devices. No account and no
  cloud; it works without the computer and never in the background.
- Health Connect (Android), `.sqlite` backups verified before restoring, a copy before every migration and data only
  on your devices: no account, no cloud, no telemetry and a single network exit.
- Signed Android APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64` and universal) and in-app updates. The iOS edition is
  **untested on a real device** and has no Apple signature.
