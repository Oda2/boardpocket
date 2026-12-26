# BoardPocket - common tasks
#
# Run `make help` to see everything available.

FLUTTER ?= flutter
DART    ?= dart

# Extra flags forwarded to any target, e.g. `make run ARGS="-d chrome"`.
ARGS ?=

# Chromium inside a container/distrobox normally needs --no-sandbox, and a
# small /dev/shm needs --disable-dev-shm-usage. Set CHROME_FLAGS="" to pass
# none. If the binary is not on PATH, point CHROME_EXECUTABLE at it, e.g.
#   make run-web CHROME_EXECUTABLE=/usr/bin/chromium
CHROME_FLAGS ?= --no-sandbox --disable-dev-shm-usage

# Assembled in a variable so no target emits a dangling line continuation.
WEB_FLAGS = $(if $(strip $(CHROME_FLAGS)),--web-browser-flag="$(CHROME_FLAGS)") $(ARGS)

# Release signing reads these from android/.env or the environment.
ANDROID_APP_ID ?= com.oda2.boardpocket

.DEFAULT_GOAL := help
.PHONY: help deps outdated format format-check lint lint-strict analyze test \
        test-watch coverage coverage-check catalog catalog-check catalog-migration catalog-snapshot b64-list \
        b64-verify run run-web build-android build-apk \
        build-appbundle build-ios build-linux build-macos build-windows \
        build-web build-all clean clean-build doctor ci

help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'

## --- Setup -----------------------------------------------------------------

deps: ## Download dependencies
	$(FLUTTER) pub get

outdated: ## Show outdated dependencies
	$(FLUTTER) pub outdated

doctor: ## Check the local Flutter/Android/iOS/desktop toolchain
	$(FLUTTER) doctor -v

## --- Code quality ----------------------------------------------------------

format: ## Format the code
	$(DART) format lib test

format-check: ## Fail if the code is not formatted
	@echo "Note: the Dart formatter changes style between SDK releases, so this"
	@echo "can flag untouched files after a Flutter upgrade. Run 'make format'"
	@echo "once and commit the result."
	$(DART) format --output=none --set-exit-if-changed lib test

lint: analyze ## Alias for `analyze`

# The analyze backlog was cleared in P3-01 (zero issues), so warnings
# and infos are fatal again: new lint debt fails the gate immediately.
analyze: ## Static analysis; fails on any issue
	$(FLUTTER) analyze

lint-strict: ## Static analysis; fails on warnings and infos too
	$(FLUTTER) analyze

## --- Tests -----------------------------------------------------------------

test: ## Run every test
	$(FLUTTER) test

test-watch: ## Run tests in watch mode
	$(FLUTTER) test --watch

coverage: ## Run tests with coverage and print the summary
	$(FLUTTER) test --coverage
	@echo ""
	@echo "lcov report: coverage/lcov.info"
	@echo "html report: run 'genhtml coverage/lcov.info -o coverage/html' (needs lcov)"

# Minimum line coverage. Keep in sync with the Coveralls expectation:
# the gate exists so a drop fails locally/CI instead of only on Coveralls.
COVERAGE_MIN ?= 90

coverage-check: ## Run tests with coverage and fail below COVERAGE_MIN (90%)
	$(FLUTTER) test --coverage
	bash tool/check_coverage.sh $(COVERAGE_MIN)

## --- Assets / catalog ------------------------------------------------------

catalog: ## Regenerate the bundled catalog index (index.json)
	$(DART) run tool/build_catalog.dart

catalog-check: ## Verify index matches games.json (+ snapshot, when present)
	$(DART) run tool/build_catalog.dart --check

catalog-snapshot: ## Generate downloadable full-base snapshot in catalog/snapshot/ (commit the .br files + manifest)
	$(DART) run tool/catalog_snapshot.dart

catalog-migration: ## Interactive: insert/update/rename/delete catalog games (online migration)
	$(DART) run tool/catalog_migration.dart $(ARGS)

b64-list: ## List every base64 asset in the repo
	$(DART) run tool/base64_assets.dart list

b64-verify: ## Decode + hash every base64 asset (fails on corruption)
	$(DART) run tool/base64_assets.dart verify

## --- Run -------------------------------------------------------------------

run: ## Run the app (add `ARGS="-d chrome"` to pick a device)
	$(FLUTTER) run $(ARGS)

run-web: ## Run in Chrome with hot reload (CHROME_FLAGS="" to drop container flags)
	$(FLUTTER) run -d chrome $(WEB_FLAGS)

## --- Build -----------------------------------------------------------------

build-android: build-apk build-appbundle ## Build Android APK and App Bundle

build-apk: ## Build a debug Android APK
	$(FLUTTER) build apk --debug $(ARGS)

build-appbundle: ## Build a release Android App Bundle (Play Store)
	$(FLUTTER) build appbundle --release $(ARGS)

build-ios: ## Build a release iOS app (requires macOS + Xcode + signing)
	$(FLUTTER) build ios --release $(ARGS)

build-linux: ## Build a release Linux desktop bundle (requires Linux toolchain)
	$(FLUTTER) build linux --release $(ARGS)

build-macos: ## Build a release macOS app (requires macOS + Xcode)
	$(FLUTTER) build macos --release $(ARGS)

build-windows: ## Build a release Windows app (requires Windows + Visual Studio)
	$(FLUTTER) build windows --release $(ARGS)

build-web: ## Build the release web bundle
	$(FLUTTER) build web --release $(ARGS)

build-all: build-android build-ios build-web ## Build Android, iOS and Web

## --- Housekeeping ----------------------------------------------------------

ci: format-check analyze coverage-check ## Format + analyze + test with coverage gate, the same checks CI runs

clean: ## Remove build artefacts and generated files
	$(FLUTTER) clean
	rm -rf coverage build .dart_tool

clean-build: ## Remove only build artefacts
	rm -rf build
