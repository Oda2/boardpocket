# tool/ — repository scripts

Maintenance scripts run from the repository root. None of them are
bundled into the app.

| Script | Purpose |
| --- | --- |
| `build_catalog.dart` | Builds the bundled lightweight index (`index.json`) from `assets/database/games.json` |
| `catalog_snapshot.dart` | Builds the downloadable full base in `catalog/snapshot/` (Brotli) + `snapshot` entry in the manifest; commit the `.br` files manually |
| `catalog_migration.dart` | Interactive online migration tool for games and scoring-rule presets (`--op upsert-rule` / `delete-rule`); regenerates the snapshot after 20 game migrations |
| `base64_assets.dart` | Manages base64 text assets in the repository (illustrations, icon mirror): list, verify integrity, encode and decode |
| `check_coverage.sh` | Coverage gate used by CI (`bash tool/check_coverage.sh 90`) |
| `_sha256.dart` | Pure SHA-256 used by the scripts above (no extra dependency) |

## Hybrid catalog: bundled index + downloadable base

The full base (`assets/database/games.json`, ~23 MB) is not shipped
in the bundle, not even compressed: the APK embeds only the
lightweight index (`index.json`, offline search). Description + rules
arrive through the downloadable snapshot
(`catalog/snapshot/games.json.br` + `index.json.br`, ~5.4 MB),
offered during onboarding and in Settings → Catalog, always with an
explicit tap.

```sh
# Regenerate the bundled index
dart run tool/build_catalog.dart

# Build the downloadable snapshot + manifest entry (manual commit)
make catalog-snapshot

# Check only, without writing anything: does the index match the
# base? Does the committed snapshot (if any) rebuild games.json
# byte for byte?
dart run tool/build_catalog.dart --check
```

Generation is reproducible (same input → same file, byte for byte)
and the snapshot verifies the round-trip before reporting success.
When updating the base outside a migration: replace `games.json`,
run `make catalog && make catalog-snapshot`, and commit `games.json`,
`index.json`, `catalog/snapshot/*.br` and `catalog/manifest.json`.
See `catalog/README.md` for details.

## Base64: manage text assets

```sh
dart run tool/base64_assets.dart list     # everything that exists, with sizes
dart run tool/base64_assets.dart verify   # decode everything + SHA-256
dart run tool/base64_assets.dart encode assets/illustrations/new.webp
dart run tool/base64_assets.dart decode assets/illustrations/owl_empty_state.webp.b64
```

Recognized groups: `assets/**/*.b64` (illustrations, line-wrapped
every 76 columns) and `tool/icon-b64/**/*.png.b64` when an icon
`--b64` bundle exists (committed icons have been plain PNG since
P3-04; `generate_icons.py` only writes `.b64` with `--b64`).
`verify` exits non-zero if anything fails to decode — useful to run
before committing a new asset.

- `play_release_notes.py` — Play Store release notes per locale from
  the CHANGELOG (`### pt-BR`/`en-US`/`es-ES` optional; without them,
  en/es get a localized generic line).
