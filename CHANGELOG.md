# Changelog

All notable changes to NB SelfCare Mobile are documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [1.1.1] - 2027-01-01

### Changed

- What you log reaches the linked computer about two seconds later, instead of twenty. That includes what you tick on the
  shopping list.
- In Spanish, the linked computer is now called "PC" everywhere.

### Fixed

- Logging something and putting the phone away right after no longer leaves it unsent until the app is opened again.
- Links from NB Hub and NB Spotlight close an open sheet or dialog instead of opening the new screen behind it.
- "Undo" and the other buttons on notices are readable with every theme and accent color.
- The notice shown after denying a permission goes away on its own.
- Closing the window for typing the computer's code no longer risks an error on screen.

## [1.1.0] - 2026-12-31

### Added

- **Shopping list** (Food): this week's and next week's list from NB SelfCare on the computer, by aisle, plus whatever
  you add by hand. It works offline; what you tick reaches the computer on the next sync.
- **Workouts** (Body): the ones you build on the computer and four ready to start, step by step with an animated figure,
  counted rests and an optional workout entry with the real time. The screen stays on during a session.
- **Home screen widgets** (Android): water with two one-tap glasses, the current fast, and today's doses with their
  checkbox. They follow the theme and language of the app, and the buttons work with the app closed.
- **Design languages:** Tonal, Soft and Crisp, as on the desktop, in Settings.
- The automatic daily backups are now listed in Settings and can be restored with a tap, and so can what you had before
  the last restore.
- Written meals understand the same sentences as the desktop.
- `nb-selfcare://` links from the NB suite (NB Spotlight results and the NB Hub dashboard) open the matching tab on
  Android and iOS; unknown sections open Home.
- NB Sound playlists for workouts and breathing in Settings → NB Hub, off by default and only available with NB Sound
  installed and its sharing switch on: names and song counts only, played in NB Sound.
- NB Hub Mobile bridge: a provider that checks the signature permission on every call (and refuses anything else with
  `SUITE_FORBIDDEN`) serves the NB Hub dashboard
  snapshot (today's goals, day ring and habits), suite search over local foods and recipes, `abrir`/`buscar` orders
  and the automatic daily `.nbexport` copies (five kept) that NB Hub Mobile relays to the computer.
- «Read» habit with NB Books (off by default, Settings → NB Hub): today's reading in NB Books Mobile, including what
  was read on the PC once synced, marks «Read» in My habits with its daily goal or 10 minutes, as on the desktop. It
  counts in the day's habits and in the NB Hub dashboard; only minutes and the streak are read.
- Settings → NB Hub explains what reaches the NB Hub ecosystem (dashboard goals, day ring, Life Agenda and suite
  search, all through NB SelfCare for desktop) and that the suite's single NB Mesh link is managed by NB Hub Mobile.

### Fixed

- On a 320 dp screen with enlarged text, fasting phases and selection chips no longer overflow, and no word is split in
  half in any language.
- The notes in Free say where the counters live now that they can sync with a linked computer.
- The app opens already in its theme and language, without a flash of the default ones.
- Updating from inside the app also works for those who installed the universal APK: every APK of a version now carries
  the same version code.
- With “Phone language” selected, the app follows a language change at once instead of waiting for the next start.
- The pairing help points to Devices, where the computer really shows the code.
- Nineteen icon buttons had no name for screen readers.
- “Done” on a medication reminder is applied at once when the app is open.
- NB Sound calls run off the interface thread, so a slow answer from NB Sound no longer freezes the screen.
- Denied permissions are never silent: dictation (microphone), reminders, active breaks and the fasting timer
  (notifications) show what stops working and an Open settings action.
- The smart scale reports a missing Bluetooth (nearby devices) permission with a button to the app settings instead
  of scanning without results.
- iOS permission texts: the Portuguese camera text was partly in Spanish, and the local network text names NB
  SelfCare.

### Security

- Each NB suite app is published with its own signing key, so a plain signature permission would never let them
  reach each other: the suite provider permission is now `signature|knownSigner` with the certificates of the
  NB mobile apps, including the upcoming NB Capital, NB Vault and NB Memory (Android 12 or later).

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
