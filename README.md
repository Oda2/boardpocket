# BoardPocket

<p align="center">
  <img src="assets/icon/ic_launcher.png" alt="BoardPocket Logo" width="120" height="120">
</p>

<p align="center">
  <strong>Your digital companion for board game nights</strong>
</p>

<p align="center">
  <a href="#-features">Features</a> •
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-installation">Installation</a> •
  <a href="#-getting-started">Getting Started</a> •
  <a href="#-tech-stack">Tech Stack</a> •
  <a href="#-contributing">Contributing</a> •
  <a href="#-license">License</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Dart-%230175C2.svg?style=for-the-badge&logo=dart&logoColor=white" alt="Dart">
  <img src="https://img.shields.io/badge/License-MIT-green.svg?style=for-the-badge" alt="License: MIT">
  <img src="https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Web-blue.svg?style=for-the-badge" alt="Platforms">
  <a href="https://github.com/Oda2/boardpocket/actions/workflows/ci.yml">
    <img src="https://img.shields.io/github/actions/workflow/status/Oda2/boardpocket/ci.yml?branch=main&style=for-the-badge" alt="CI Status">
  </a>
  <a href="https://coveralls.io/github/Oda2/boardpocket">
    <img src="https://img.shields.io/coverallsCoverage/github/Oda2/boardpocket?style=for-the-badge" alt="Coverage Status">
  </a>
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.oda2.boardpocket&hl=pt_BR">
    <img src="https://img.shields.io/badge/Google_Play-Available-414141?style=for-the-badge&logo=google-play&logoColor=green" alt="Get it on Google Play">
  </a>
</p>

<p align="center">
  <img src="https://img.shields.io/github/stars/oda2/boardpocket?style=social" alt="GitHub stars">
  <img src="https://img.shields.io/github/forks/oda2/boardpocket?style=social" alt="GitHub forks">
</p>

---

## 📱 Overview

**BoardPocket** is a comprehensive Flutter application designed for board game enthusiasts. It helps you manage your game collection, track plays, keep score for game nights, follow everyone's results with player profiles, and make nights more fun with built-in randomizers and decision-making tools.

Whether you're a casual player or a serious collector, BoardPocket provides everything you need to enhance your board gaming experience.

### 🎨 Visual identity

Since 0.2.0 the app wears a **European board-game box** look: cream paper
backgrounds (`#F7F0E1`) with a subtle paper texture, natural inks (terracotta,
sage green, mustard, petrol blue and wine), **Fraunces** serif titles with
**Plus Jakarta Sans** body text, and watercolor illustrations (the owl in the
empty states, the meeples banner in the Randomizer). Dark mode switches to a
deep green-brown (`#1E2A22`) that keeps the same warm, tabletop feel.

## ✨ Features

### 🎲 Game Collection Management
- **Digital Collection**: Keep track of all your board games in one place
- **Game Details**: Store comprehensive information including title, player count, play time, category, and complexity
- **Offline Catalog**: Search a bundled lightweight index of 3,653 games by name (works offline); the full base with descriptions and rules (~5.4 MB) is an optional one-time download offered on first open and in Settings. Catalog updates are manual: preview new, fixed and removed games before applying, and removing a catalog entry never deletes it from your collection
- **Barcode Scanner**: Scan or type a box EAN/UPC to identify the game (Open Products Facts) and jump straight to the catalog entry
- **Cover Images**: Upload high-resolution cover images for each game, or pick one from the offline catalog, the online cover search or Ludopedia; covers are downloaded into local app storage when chosen so they keep working offline, and local covers are embedded in JSON backups
- **Cover Search**: Type a game name and pick a cover from Openverse / Wikimedia Commons when you don't have the image handy; catalog covers use a larger-cover lookup in The Board Game Database when available
- **Statistics & Ranking**: Track total plays, win rates, best game, streaks, neutral plays, play time, favorite categories, recent 14-day activity and highlights
- **Optional Ludopedia integration**: On Android, iOS and desktop builds, connect a Ludopedia API `access_token` in Settings → Integrations to also search Ludopedia while adding games, sync covers/player count/play time/complexity/category/description of existing games, and — only when you explicitly opt in — mirror recorded plays to your Ludopedia account. Unavailable in the web build; the token stays on the device and is never included in backups. See the [Ludopedia setup guide](catalog/integration/ludopedia.md)
- **Categories**: Organize games by category with easy filtering
- **Search**: Quickly find games with the built-in search functionality

### 🎰 Game Night Tools
- **Dice Roller**: Pick exactly which dice you need (d4, d6, d8, d10, d12, d20, d100), roll realistic 3D dice together and see every result plus the total. On Android and iPhone, shake the device to tumble the dice and let go to roll them
- **Random Game Picker**: Can't decide what to play? Let the app choose for you!
- **Finger Picker**: Interactive tool to randomly select who starts by touching the screen
- **Name Draw**: Draw random names from your player groups
- **Challenge Mode**: Built-in mini-games and challenges to decide the winner

### 🧮 Score Keeper
- **Match Wizard**: Start a match in three steps — who is playing, which game and how to win, then review. Add people on the spot, mark one as "you", pick a target score or free play, choose from last-used or per-game rules, and set the seating order
- **Per-game scoring rules**: Standard points, lowest score wins, Catan (settlements, cities, VP cards, longest road and largest army), Flip 7-style card scoring and a **custom categories** rule where you define scoring items with their own name and points per unit (positive or negative), enter counts each round and see the total update live. Ready-made templates fill items for Ticket to Ride and Carcassonne (and you can edit/add/remove any item). Catalog presets fill the rule and target automatically (Catan 10, Flip 7 200), and manual changes are kept when navigating the wizard
- **Teams / groups**: In the wizard review step, turn on teams/groups to split players into Group 1, Group 2, etc. (add or remove groups and choose each person's group). Group totals are the sum of their members and drive the ranking, placements and winners; the round entry sheet groups the member fields and previews each group's round total. Groups are saved with the match, included in rematches and respected when finishing the game
- **Card reading from a photo**: On Android and iOS, tap the camera icon to photograph the round's cards. Google ML Kit reads the text **on the device** — photos never leave the phone. It recognizes numbered cards (0–100 for generic games, 0–13 for Flip 7-style), positive and negative modifiers (`+N`/`-N`, including upside-down cards), multiplication and division cards (`×N`/`÷N`), Lucky 13 and the seven-card +15 bonus, and avoids counting the same corner number twice. Generic games simply sum the recognized numbers. After reading, a full-screen confirmation shows the photo and every recognized card: change a card type or value, adjust it up/down, remove a misread card or add missing cards (like `-2` and `÷2`) manually; operator values up to 100 are supported, and Flip 7 busts are detected automatically
- **Flexible formulas**: When cards combine operators, choose a formula preset (operators on numbers only, modifiers before ×N/÷N, or everything before ×N/÷N), round up or down, or enter a custom formula with parentheses, precedence and signs. A quick-calculation row adds, subtracts, multiplies or divides the current result by any value — with a live preview of the round total before applying
- **Round points calculator**: Next to the camera icon on each points field, open an inline calculator that stays on the round entry screen. Basic mode (the default) only adds and subtracts — plus percentage — and keeps a running sequence across `=` (`1+1=2`, then `+1=3`, and so on); advanced mode unlocks multiplication, division, parentheses and free-form formulas with a live preview, then applies the result to the points field. A `?` button explains both modes with basic examples, including how percentage uses the value before it (`200×30%=60`, `100+30%=130`, `100−30%=70`); a percentage without a base value shows a hint instead of applying 0
- **Round-by-round match**: Add and undo rounds, see the target banner, finish the match, decide placements or continue for the next places, start a rematch, and keep the finished match in play history and game statistics
- **Analysis & statistics**: A cumulative score chart with round tooltips and a target line, plus a **Statistics** tab with match highlights (best round, final margin, rounds led, longest streak, average) and per-player numbers (average per round, best round, rounds won, standard deviation, rounds led and streak)
- **Match share card & reel**: at the end of a match (or from a finished match in history), share a 9:16 BoardPocket-framed photo with the champion's photo, game played, score and final standings, or export an animated vertical reel (MP4 on Android/iOS, animated GIF fallback) ready for Instagram and TikTok
- **Live score sharing over Wi-Fi**: Host a read-only scoreboard from your device for everyone on the same Wi-Fi or hotspot. Guests scan the QR code or open the link in any browser — no app, account or internet connection needed. Standings, last round, full round history, target and winner update in real time as rounds are added, undone or the match finishes. Sharing stays on your local network and stops when you stop it, leave the match or close the app (Android, iOS and desktop; not in the web build)

### 👥 People & Profiles
- **People roster**: Manage players in Settings → People (or add them directly in the match wizard), with one person marked as "you". Removing someone from the roster keeps their past matches in history
- **Avatars**: Pick a random Robohash icon or a photo from the gallery/camera for each person. Avatars are shown on the scoreboard, round cards, analysis and profile, saved locally and included in JSON backups
- **Person profile**: Matches, wins, win rate, podiums, best and average score, current win streak, performance by game and full match history

### 🛠 Tools Tab
- **Dedicated hub**: The Tools tab brings together the Score Keeper and Wishlist; the Randomizer keeps games, dice and draws, and People management lives in Settings

### 📋 Wishlist
- **Track Desired Games**: Keep a list of games you want to buy
- **Filter Options**: Organize by category or priority
- **Manual Prices**: Record the current price and a target price per item, with price history and a "at target" badge (no store scraping)
- **Easy Management**: Add, edit, and remove items seamlessly

### 🎨 Customization
- **Dark/Light Mode**: Choose your preferred theme
- **Multi-language Support**: Available in English, Portuguese, and Spanish
- **Responsive Design**: Works beautifully on phones and tablets

### 💾 Data Management
- **Export/Import**: Backup your collection, wishlist, people (with avatars), play records, score matches and settings as a single JSON file
- **Share Collection**: Render your collection as a shareable image
- **Cross-Platform**: Works on Android, iOS, Web and desktop (Linux, macOS, Windows)
- **Local Storage**: Your data stays on your device (with SQLite)

### 🔒 Privacy First
BoardPocket is **local-first**. There is no account, no server, no analytics
and no telemetry: your collection never leaves the device. Network use is
limited to:

- the optional catalog download and manual catalog updates (GitHub Raw, with a
  jsDelivr fallback mirror);
- downloading cover images when a game is added, edited or synced (catalog
  thumbnails, a larger-cover lookup in The Board Game Database, the optional
  Openverse / Wikimedia Commons cover search, and Ludopedia), after which
  they are stored locally and no longer fetched from the host each time;
- sending a scanned/typed barcode code to Open Products Facts;
- fetching a random person avatar icon from Robohash (saved locally after the
  first fetch);
- the Tutorial tab's public video search (YouTube in the app, a public Invidious
  instance on the web);
- the optional Ludopedia API integration (native/desktop only) after you paste
  an `access_token`: game search, metadata sync and opt-in play sharing to
  `ludopedia.com.br`. Nothing is sent to Ludopedia until you connect it, the
  token stays on the device, and it is never included in backups;
- fetching typefaces from Google Fonts and opening store links when you tap them.

Camera images used for barcodes, card reading and profile photos are processed
on the device (card text recognition runs with Google ML Kit on Android/iOS)
and are never uploaded. **Live score sharing** serves a read-only page from
your own device to the local Wi-Fi/hotspot network only: nothing is sent to the
internet, the link uses a random token, and sharing only runs while you keep it
enabled. Nothing about your collection is sent anywhere. The full, current
description is in the in-app privacy screen and in [`web/privacy.html`](web/privacy.html).

## 📸 Screenshots

Captured on a device running 0.3.1 (light theme, the default).

| Collection | Offline catalog | Random game |
| --- | --- | --- |
| <img src="assets/screenshots/collection.jpg" alt="Collection" width="220"> | <img src="assets/screenshots/catalog.jpg" alt="Add from the offline catalog" width="220"> | <img src="assets/screenshots/randomizer.jpg" alt="Random game picker result" width="220"> |
| **Finger Picker** | **Challenge** | **Ranking** |
| <img src="assets/screenshots/finger_picker.jpg" alt="Finger Picker with the winner highlighted" width="220"> | <img src="assets/screenshots/challenge.jpg" alt="Challenge mode" width="220"> | <img src="assets/screenshots/ranking.jpg" alt="Ranking and statistics" width="220"> |

> Game detail, wishlist and Score Keeper captures are still pending.

## 🚀 Installation

### Prerequisites
- Flutter SDK (>=3.50.0; CI pins 3.50.4) / Dart SDK (^3.14.0)
- Android Studio / Xcode (for mobile development)
- Chrome (for web development)
- JDK 21 (for Android builds — the version CI and the release workflow
  use; the app itself compiles to Java 17 bytecode)
- Xcode + a configured signing team (for iOS release builds)

Current version: see `version:` in [`pubspec.yaml`](pubspec.yaml) (it uses
`versionName+versionCode`, e.g. `1.2.3+12`). The release workflow refuses a
tag that does not match it.

### Clone the Repository

```bash
git clone https://github.com/Oda2/boardpocket.git
cd boardpocket
```

### Install Dependencies

```bash
flutter pub get
```

Or, with the Makefile:

```bash
make deps
```

### Run the App

```bash
# For Android
flutter run

# For iOS
flutter run -d ios

# For Web
flutter run -d chrome
```

Or:

```bash
make run                # or: make run ARGS="-d chrome"
```

## 🛠 Build & Compile

Everything is wrapped in a `Makefile`. Run `make help` for the full list.

| Command | What it does |
| --- | --- |
| `make deps` | `flutter pub get` |
| `make outdated` | Show dependencies with newer versions available |
| `make doctor` | Check the local Flutter / Android / iOS / desktop toolchain |
| `make format` | Format `lib/` and `test/` |
| `make format-check` | Fail if anything is unformatted (used by CI) |
| `make lint` / `make analyze` / `make lint-strict` | `flutter analyze` (fails on any issue) |
| `make test` | Run the full test suite |
| `make test-watch` | Run tests in watch mode |
| `make coverage` | Run tests with coverage into `coverage/lcov.info` |
| `make coverage-check` | Coverage with the 90% gate (`COVERAGE_MIN`) |
| `make catalog` | Regenerate the bundled catalog index from `assets/database/games.json` |
| `make catalog-check` | Verify the index matches `games.json` (and the snapshot, when present) |
| `make catalog-snapshot` | Generate the downloadable full-base snapshot in `catalog/snapshot/` |
| `make catalog-migration` | Interactive online catalog migration (snapshot regenerates every 20) |
| `make b64-list` / `make b64-verify` | List / decode+hash every base64 asset |
| `make run-web` | Run in Chrome (container-friendly flags) |
| `make ci` | `format-check` + `analyze` + `coverage-check` — the same checks CI runs |
| `make clean` | Remove build artefacts and generated files |

### Build for each platform

```bash
# Android: debug APK + release App Bundle (Play Store)
make build-apk
make build-appbundle
make build-android        # both of the above

# iOS (requires macOS + Xcode + signing configured)
make build-ios

# Desktop (build each platform on its own OS)
make build-linux          # requires Linux desktop toolchain
make build-macos          # requires macOS + Xcode
make build-windows        # requires Windows + Visual Studio

# Web
make build-web

# Android + iOS + Web
make build-all
```

Or straight from Flutter:

```bash
flutter build apk --debug          # build/app/outputs/flutter-apk/app-debug.apk
flutter build appbundle --release   # build/app/outputs/bundle/release/
flutter build ios --release        # build/ios/iphoneos/
flutter build linux --release      # build/linux/x64/release/bundle/
flutter build macos --release      # build/macos/Build/Products/Release/
flutter build windows --release    # build/windows/x64/runner/Release/
flutter build web --release        # build/web/
```

### Where the output goes

| Platform | Artefact |
| --- | --- |
| Android APK | `build/app/outputs/flutter-apk/app-debug.apk` |
| Android App Bundle | `build/app/outputs/bundle/release/app-release.aab` |
| iOS | `build/ios/iphoneos/Runner.app` |
| Linux | `build/linux/x64/release/bundle/` |
| macOS | `build/macos/Build/Products/Release/Board Pocket.app` |
| Windows | `build/windows/x64/runner/Release/` |
| Web | `build/web/` (serve it with any static file server) |

### Signing the Android release

Release signing reads its credentials from `.env` **in the repository
root** (git-ignored; `android/app/build.gradle.kts` loads
`rootProject.file("../.env")`), falling back to the environment variables
`KEY_ALIAS`, `KEY_PASSWORD`, `STORE_FILE` and `STORE_PASSWORD`:

```properties
# .env  (repository root, never committed)
BOARD_KEY_ALIAS=...
BOARD_KEY_PASSWORD=...
BOARD_STORE_FILE=boardpocket.keystore   # resolved relative to android/app/
BOARD_STORE_PASSWORD=...
```

`BOARD_STORE_FILE` goes through Gradle's `file()` inside `android/app/`, so
a relative value is relative to that directory — the release workflow
writes the keystore there and the `.env` at the root to match.

iOS builds need a normal Xcode signing setup (`flutter build ios --release` will
fail without a configured team and provisioning profile).

### Dependency versions

Direct dependencies are kept on their newest compatible releases, verified
with:

```bash
make outdated   # direct dependencies stay up to date
```

Some transitive packages (and `coverage`) can still appear there when the
Flutter SDK pins an exact version (for example `test_api`); they update
automatically with the next Flutter release.

Upgrading Flutter generally unblocks newer majors of several packages, because
they gate on the Dart SDK version. Check `make outdated` after a Flutter upgrade
and bump whatever it lists.

## 🚀 Releasing

Pushing a `v*` tag runs `.github/workflows/release.yml`, which:

1. **verifies the tag matches the `pubspec.yaml` version** and runs format,
   analyze and the full test suite — nothing is built if any of that fails;
2. builds a signed release **APK** and **App Bundle** and attaches them to the
   GitHub Release for that tag;
3. uploads the App Bundle to **Google Play** (production track), with release
   notes taken from the matching `CHANGELOG.md` section;
4. builds the web app and deploys it to GitHub Pages;
5. rewrites the GitHub Release notes if the release already exists (so re-running
   is safe).

A release version has two parts in `pubspec.yaml`: `version: X.Y.Z+N`, where
`X.Y.Z` is the tag (`vX.Y.Z`) and `N` is the Android `versionCode`, which must
be incremented for every upload to Google Play. Move the `CHANGELOG.md` entries
from the unreleased section into a `## X.Y.Z` section so the Play release notes
match.

```bash
# Example: releasing 1.2.3 with build number 12
# 1. pubspec.yaml: version: 1.2.3+12
# 2. CHANGELOG.md:  ## 1.2.3
# 3. commit, tag and push
git add pubspec.yaml CHANGELOG.md
git commit -m "chore: release 1.2.3"

# The tag MUST match the pubspec version (the workflow fails otherwise).
# `v1.2.3` is the standard form; bare `1.2.3` tags are also accepted.
git tag v1.2.3
git push origin main --follow-tags
```

> **Important:** the workflow file has to be on the **default branch** before
> the tag is pushed, otherwise GitHub has nothing to run. If a tag was pushed
> too early, delete it on the remote and push it again:
>
> ```bash
> git push origin :refs/tags/v1.2.3 && git push origin v1.2.3
> ```
>
> You can also trigger a release by hand from the **Actions** tab using the
> **Run workflow** button.

The APK and AAB land under the tag's **Assets** on the GitHub Releases page.

### Required secrets (Android signing)

Add these under **Settings → Secrets and variables → Actions**:

| Secret | Value |
| --- | --- |
| `KEYSTORE_BASE64` | `base64 -i boardpocket.keystore \| pbcopy` |
| `KEY_ALIAS` | The keystore alias, e.g. `boardpocket` |
| `KEY_PASSWORD` | Key password |
| `STORE_PASSWORD` | Keystore password |
| `PLAY_SERVICE_ACCOUNT_JSON` | Google Play service-account JSON key (see below) |

For the Play upload, create a Google Cloud service account with the
**Google Play Android Developer API** enabled, invite its e-mail in
**Play Console → Users and permissions** with release permission for
BoardPocket, and store its JSON key as `PLAY_SERVICE_ACCOUNT_JSON`.
Manual workflow runs only publish to Play when `publish_to_play` is checked
(Play rejects a `versionCode` it has already seen, so re-runs of an
already-published version must leave it off).

Create the keystore once and keep it safe:

```bash
keytool -genkey -v \
  -keystore ~/boardpocket.keystore \
  -alias boardpocket \
  -keyalg RSA -keysize 2048 -validity 10000
base64 -i ~/boardpocket.keystore | pbcopy   # paste into the secret
```

> **Keep this keystore forever, and back it up.**
> Android only accepts an update when it is signed with the same key as the
> installed version. If the key changes, the app cannot be updated in place and
> the user has to uninstall it — and because BoardPocket keeps the collection in
> a local database with no server, **uninstalling deletes their data**. This is
> also why the release job fails loudly when the secrets are missing instead of
> quietly generating a throwaway key.

Without the secrets you can still run the workflow manually with
`allow_unsigned: true`. The artifacts are then named
`*-UNSIGNED-do-not-distribute.*` so they are never mistaken for a real release.

### GitHub Pages setup

The web deploy pushes the build to the **`gh-pages` branch**, which is what
Pages serves in the usual **Settings → Pages → Source: Deploy from a branch**
configuration. Nothing needs to be changed in the repository settings.

The site is served from `https://<owner>.github.io/<repo>/` and the build sets
`--base-href` automatically. There is deliberately no `web/404.html` in the
repo: the release workflow generates `build/web/404.html` as a copy of the
built `index.html` (SPA fallback for deep links), which is the single
source of truth for that file. `web/privacy.html` is a plain static page
and carries no `<base>` placeholder — `$FLUTTER_BASE_HREF` is only
substituted in `index.html`.

> If you ever switch Pages to **Source: GitHub Actions**, this workflow will
> stop updating the site — that source ignores the `gh-pages` branch. Let me
> know and I will swap the deploy job to `actions/deploy-pages` instead.

## 🎯 Getting Started

### First Launch
1. Open the app and explore the **Collection** tab
2. Tap the **+** button to add your first board game
3. Fill in the game details and pick a cover (upload or search)
4. Explore the **Randomizer** tab for game night tools and **Tools** for the Score Keeper and Wishlist

### Adding a Game
1. Tap the **+** button in the Collection tab
2. Search the offline catalog (or scan the box barcode) and pick the game —
   description, rules and cover come with it; or register it manually
3. For a manual entry, pick a cover: upload one from your device, or tap
   **Search online** to look one up
4. Set player count (min and max)
5. Select play time and complexity
6. Choose a category
7. Save!

### Optional: Connecting Ludopedia

1. Sign in to [Ludopedia](https://ludopedia.com.br/) and create an application at
   [ludopedia.com.br/aplicativos](https://ludopedia.com.br/aplicativos). The
   application page generates an `access_token` for your own account — copy it.
   For another user's account, follow the OAuth authorization-code flow in the
   [Ludopedia integration guide](catalog/integration/ludopedia.md).
2. In BoardPocket (Android, iOS or desktop; the integration is disabled in the
   web build because Ludopedia rejects browser CORS preflights), open
   **Settings → Integrations → Ludopedia** and paste the `access_token`.
3. Saving calls `GET /api/v1/me` to validate the token; the token is stored only
   on the device, masked in the UI and excluded from backups. If your app name
   is blank, it is filled with the Ludopedia `usuario`.
4. Use **Sync games with Ludopedia** to update metadata of existing games, or
   turn on **Share plays with Ludopedia** (off by default) to send newly
   recorded plays to Ludopedia. Clearing the token also turns play sharing off.

The full reference — app registration, OAuth token exchange, API endpoints,
`POST /partidas` payload rules and error handling — lives in
[`catalog/integration/ludopedia.md`](catalog/integration/ludopedia.md).

### Using Randomizers
- **Dice Roller**: Go to Randomizer → Dice Roller, tap the dice you need (e.g. `d20`, `d20`, `d6`), then roll — or shake your phone to tumble them and stop to release the roll (Android/iPhone)
- **Random Game Picker**: Go to Randomizer → Random Game and tap the button
- **Finger Picker**: Everyone touches the screen, the app selects randomly
- **Name Draw**: Add player names and draw to see who goes first
- **Challenge**: Try the built-in challenges for extra fun

### Keeping Score
1. Open **Tools → Score Keeper** and start a new match
2. In the wizard, choose who is playing (or add someone), pick a game from your collection or type one, choose target or free play, and confirm the scoring rule and seating order
3. Each round, enter points, category counts or card values manually — or on Android/iOS tap the camera icon to read cards from a photo, then review cards and pick/enter the formula before applying. On points fields you can also open the inline calculator: basic mode adds/subtracts (with percentage) in a running sequence, and advanced mode handles multiplication, division, parentheses and custom formulas
4. Tap the **Share live** icon to show a QR code and link; everyone on the same Wi-Fi can follow the score in their browser
5. Finish the match to see standings, reopen the **Analysis** tab for the chart and **Statistics**, start a rematch, or check player profiles in **Settings → People**

## 🧪 Running Tests

### Run All Tests

```bash
flutter test
# or
make test
```

### Run with Coverage

```bash
# Generate coverage report (creates coverage/lcov.info)
make coverage
```

### Run a Specific Test File

```bash
flutter test test/your_test_file_test.dart
```

### What CI Runs

`.github/workflows/ci.yml` runs on every push and pull request to `main`:

- **`test`** — `dart format --set-exit-if-changed`, `flutter analyze`
  (any issue fails), then the test suite **once** with coverage, reported
  to Coveralls;
- **`validate`** — debug APK + web builds, so a broken platform build is
  caught before merge;
- **`build`** — on `main` only, uploads the debug APK as an artifact.

Locally, the same gates are:

```bash
make ci    # format-check + analyze + coverage-check (90% gate)
```

Formatting is checked with `make format-check`. The Dart formatter changes style
between SDK releases, so run `make format` once after a Flutter upgrade and commit
the result rather than mixing it into a feature change.

---

## 🛠 Tech Stack

- **Framework**: Flutter
- **Language**: Dart
- **State Management**: Provider
- **Navigation**: go_router
- **Database**: SQLite (sqflite; `sqflite_common_ffi` on Linux/Windows desktop; `sqflite_common_ffi_web` on web)
- **Storage**: path_provider, shared_preferences (settings + cover cache)
- **Image Handling**: image_picker; covers resolved through a
  conditional-import image provider (file on native, network/placeholder
  on web)
- **File Operations**: file_picker, share_plus, mobile_scanner (barcodes)
- **Card OCR**: google_mlkit_text_recognition (on-device, Android/iOS)
- **Live Score Sharing**: local HTTP server + Server-Sent Events (`dart:io`) and qr_flutter for the QR code
- **Networking**: http (external covers, cover search, barcode lookup, catalog downloads, optional Ludopedia API — see Privacy First above)
- **UI Components**: Material Design + Google Fonts
- **Internationalization**: intl (en / pt / es)

### Architecture

```
lib/
  core/          theme, i18n, shared components, services, utils
  data/          models, repositories, database, catalog, services
                 (backup, covers, barcode, share, score rules, OCR,
                 live score server) — native file access and platform
                 plugins stay behind conditional imports/stubs
                 (*_io.dart), so web builds keep working
  presentation/  providers (state), screens, viewmodels, widgets
  router/        go_router configuration
assets/database/ offline catalog: only the light index.json is bundled;
                 the full base is the optional catalog/snapshot download
                 and the 23 MB games.json source stays in the repo only
tool/            catalog/base64/icon generators and checks (tool/README.md)
```

State flows through Provider viewmodels/providers over repository
interfaces; screens never talk to SQLite or the filesystem directly.
Scoring rules, card parsing and statistics live in pure Dart services so
they stay unit-testable independently of the UI and platform plugins.

### Cover image search

Catalog covers are loaded from the external hosts named in their URLs
(BoardPocket hosts no cover binaries), and a larger cover is looked up by exact title/slug in
The Board Game Database, cached on device. When you tap **Search online**
on the cover picker, BoardPocket additionally queries two public APIs that
need **no API key and no account**:

| Source | Endpoint | Notes |
| --- | --- | --- |
| [Openverse](https://openverse.org) | `https://api.openverse.org/v1/images` | Creative Commons images, ~20 req/min anonymous |
| [Wikimedia Commons](https://commons.wikimedia.org) | `https://commons.wikimedia.org/w/api.php` | Public domain / CC images |

Results are meant as a **visual reference**, not an official box scan.
When a cover URL is chosen (manual registration, catalog/Ludopedia add or
sync, or the wishlist), BoardPocket downloads the image once and stores it in
the app's documents folder (`covers/<uuid>.<ext>`, with a relative path in the
database; on web, a data URI) so the cover works offline. If the download
fails (offline, rate limit, CORS), the URL is kept as a fallback. Local
covers are embedded as base64 in JSON backups and restored into local storage
on another device. Nothing is tracked, and the app sends no information about
your collection.

## 🤝 Contributing

We love contributions! Here's how you can help:

### Reporting Bugs
- Check if the bug has already been reported in [Issues](https://github.com/Oda2/boardpocket/issues)
- If not, create a new issue with a clear description and steps to reproduce

### Suggesting Features
- Open an issue with the label `enhancement`
- Describe the feature and why it would be useful

### Pull Requests
1. Fork the repository
2. Create a new branch (`git checkout -b feature/amazing-feature`)
3. Make your changes
4. Commit your changes (`git commit -m 'Add amazing feature'`)
5. Push to the branch (`git push origin feature/amazing-feature`)
6. Open a Pull Request

### Code Style
- Follow the existing code style
- Run `flutter analyze` before committing
- Ensure all tests pass (`flutter test`)

## 🗺 Roadmap

### Shipped
- [X] Board game statistics dashboard
- [X] Win/loss tracking per game
- [X] Enhanced ranking analytics (streaks, neutral plays, play time, categories, 14-day activity and highlights)
- [X] Dice roller with selectable dice types (3D dice and shake-to-roll)
- [X] Random game picker, finger picker, name draw and challenge mode
- [X] Cover image search (free, key-less APIs) and external large covers
- [X] Game session timer
- [X] Offline catalog (3,653 games, descriptions + rules) with optional full-base download and manual updates
- [X] Barcode scanner for quick game addition
- [X] Share collection as an image
- [X] Wishlist prices with target badge and history (manual entry)
- [X] Score Keeper with round-by-round matches, target/free play, undo, finish/placements, rematch and match history
- [X] Per-game scoring rules and catalog presets (standard, lowest wins, Catan, Flip 7-style cards)
- [X] Card reading from a photo with on-device OCR (Android/iOS), editable card confirmation and custom formulas
- [X] Round analysis with cumulative chart, tooltips, target line and match/player statistics tab
- [X] Live score sharing over Wi-Fi/hotspot with QR code and real-time read-only browser page
- [X] People roster with profiles, avatars (Robohash or gallery/camera) and per-player statistics
- [X] Desktop support (Linux, macOS and Windows) and a Tools hub for Score Keeper + Wishlist
- [X] Optional Ludopedia integration (token-based search, metadata sync and opt-in play sharing; disabled on web)

### Planned
- [ ] Game recommendations based on collection

> **Why there is no BoardGameGeek API integration here:** the BGG XML API
> requires a registered token. BoardPocket is deliberately local-first with
> no account, no server, and no third-party ownership of your data, so an
> account-gated catalog service does not fit the project's goals. The
> bundled offline catalog plus externally hosted covers (including the
> catalog's BGG-CDN thumbnails) cover the moment you are adding a game.

## 🌟 Support

If you find this project helpful, please consider:
- ⭐ Starring the repository
- 🐛 Reporting bugs
- 💡 Suggesting features
- 🔧 Contributing code

## 📜 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Thanks to all contributors who helped make this project better
- Flutter community for amazing packages and support
- Board game enthusiasts worldwide for the inspiration

## 📞 Contact

- **GitHub Issues**: [Create an issue](https://github.com/Oda2/boardpocket/issues)

---

<p align="center">
  <strong>Made with ❤️ for board game lovers</strong>
</p>

<p align="center">
  <a href="https://github.com/Oda2/boardpocket">
    <img src="https://img.shields.io/github/last-commit/oda2/boardpocket.svg" alt="Last Commit">
  </a>
  <a href="https://github.com/Oda2/boardpocket/graphs/contributors">
    <img src="https://img.shields.io/github/contributors/oda2/boardpocket.svg" alt="Contributors">
  </a>
</p>
