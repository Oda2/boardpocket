# AGENTS.md

Guidance for AI agents and contributors working on **BoardPocket**.

## Language and Git conventions

- **Commit messages must be in English.** Use the imperative mood, for example:
  - `feat: cache remote covers locally for offline use`
  - `fix: restore relative cover paths from backups`
  - `test: cover local cover download fallback`
  - `docs: update README for offline covers`
- **Pull requests must be written in English** (title and description). Include:
  - the goal/problem being solved;
  - a concise summary of the changes;
  - validation commands and results;
  - any relevant trade-offs or follow-up notes.
- Create branches from `main` with a descriptive prefix such as `feat/...` or `fix/...`.
- Keep commits focused and reviewable. Do not mix unrelated refactors with feature work.
- Never commit secrets, tokens, keystores, or local environment files.

## Required validation

Run these before committing or opening a PR:

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

For full CI parity (format + analyze + tests with the coverage gate):

```bash
make ci
```

### Coverage rule

**Never reduce project test coverage.** CI enforces a 90% line-coverage gate
(`tool/check_coverage.sh 90`). New behavior must come with tests; bug fixes
should include a regression test.

```bash
make coverage-check
# or
flutter test --coverage
bash tool/check_coverage.sh 90
```

Do not remove or skip existing tests to make a change pass.

## Architecture and Flutter best practices

BoardPocket is local-first and supports Android, iOS, desktop (Linux/macOS/
Windows) and web. Follow the existing architecture and keep changes small and
consistent with the surrounding code.

### Layers

```
lib/
  core/          theme, i18n, shared widgets, services, utils
  data/          models, repositories, database, catalog, domain services
  presentation/  providers, screens, widgets, viewmodels
  router/        go_router configuration
```

- **Screens and widgets** render UI and dispatch actions. They must not talk
  directly to SQLite or the filesystem.
- **Providers** (`presentation/providers`) hold UI state and coordinate
  repositories/services.
- **Repositories** (`data/repositories`) hide storage behind interfaces in
  `data/repositories/interfaces/`. Add capability interfaces when a feature is
  optional so small test doubles do not break.
- **Models** (`data/models`) own serialization (`toMap`/`fromMap`) and must stay
  tolerant of missing, legacy, or malformed fields.
- **Services** (`data/services`) contain reusable logic and platform bridges.
  Prefer pure Dart services that can be unit-tested without widgets.
- **Dependency injection** lives in `core/di/dependency_injection.dart`; tests
  override repositories via `overrideRepositories`.

### Flutter and Dart practices

- Use `const` constructors and widgets where possible.
- Keep `build` methods free of side effects and long-lived work; use state,
  providers, or services.
- Use Provider for app state, matching existing patterns.
- Dispose controllers, timers, focus nodes, and listeners properly.
- Avoid blocking the UI thread with heavy synchronous work; use async APIs or
  isolates where appropriate.
- Keep widgets accessible and responsive: test narrow screens, keyboard
  insets, and enlarged text when changing layouts.
- Follow `flutter_lints` and leave `flutter analyze` with zero issues.
- Match existing naming, comments, and file structure.

### Persistence and migrations

- Native uses SQLite (`sqflite`), web uses `SharedPreferences` storage, and
  interfaces abstract both. New persisted data must work on both platforms.
- When adding or changing database columns/tables:
  - update the schema creation and migration path in `native_database.dart`;
  - update the web column filter/storage in `web_database.dart`;
  - add/adjust model serialization and backups in `backup_service.dart`;
  - add migration/round-trip tests.
- Keep local files durable and portable: store relative paths in the database
  (for example `covers/<file>`), not absolute paths. Keep web safe by avoiding
  `dart:io` outside conditional `*_io.dart`/web stub files.

### Offline, privacy, and networking

- BoardPocket is local-first: no analytics, telemetry, accounts, or servers.
- Add network calls only when necessary and fail gracefully when offline,
  rate-limited, or blocked by CORS.
- Never log or include user secrets/tokens in backups.
- Persist remote assets locally when the product requires offline use, with a
  safe fallback if downloading fails.
- Avoid real network access in tests; inject `http.Client`/`MockClient` and
  fake repositories.

### Internationalization and UX

- User-visible strings must go through `AppLocalizations` and be added for
  **all** supported locales (`en`, `pt`, `es`).
- Screen readers, tooltips, keys for tests, and existing visual patterns should
  be preserved where applicable.

### Documentation

- Update `README.md` when user-facing behavior, supported platforms, privacy,
  or setup changes.
- Update `CHANGELOG.md` for notable user-facing changes when appropriate.

## Testing guidelines

- Add unit tests for services, models, parsing, scoring, migrations, and
  repositories.
- Add widget tests for screen flows, validation, dialogs, and layout edge cases.
- Reuse helpers in `test/helpers/` (`fake_repositories.dart`, `test_app.dart`,
  `mock_database_interface.dart`).
- Tests must be deterministic and independent: use temporary directories for
  files, clean them up, and mock external I/O.
- Cover both success and failure paths, including offline/fallback behavior.
