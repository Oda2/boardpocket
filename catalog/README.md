# Online catalog (snapshot + migrations)

Hybrid catalog: the APK bundles only the lightweight index
(`assets/database/index.json`, offline search always available). The
full base (description + rules, ~5.4 MB including the index) is a
single optional download, offered during onboarding, in contextual
prompts and in Settings → Catalog — never in the background, never
blocking the app. It is served from
`https://raw.githubusercontent.com/Oda2/boardpocket/main/catalog/`:

- `snapshot/games.json.br` + `snapshot/index.json.br`: the base at
  the version listed in the `snapshot` entry of `manifest.json`
  (version, game count, bytes and SHA-256 for each file).
- `migrations/NNNN.json.br`: immutable numbered migrations after the
  snapshot. A fresh install downloads the snapshot + any migrations
  after it (usually none). Generate with `make catalog-migration`
  (interactive: insert/update/rename/delete). A published migration
  is never edited — fix it with a new one.
- The snapshot regenerates automatically in `make catalog-migration`
  once it crosses the threshold of 20 migrations since the last
  snapshot (not on every migration, to avoid inflating the history
  with a ~5 MB binary).

## Scoring presets (`game_rules_custom`)

The Score Keeper's preset table lives in
`assets/database/game_rules_custom.json` (bundled in the app, with a
synchronous Dart fallback in `scoring_preset_defaults.dart`) and is
backed by the `game_rules_custom` table for user-saved presets:

- Built-in presets: Catan, Flip 7, Ticket to Ride, Carcassonne.
- Each entry has `slug`, localized `nome`/`descricao`, `regra`
  (`standard`, `lowest`, `catan`, `cards`, `custom`), optional `meta`
  maximum score target, `entrada` card-entry display mode
  (`input`, `cards`, `cards_input`), optional `icone` key for the icon
  shown in the preset list, optional `jogo_slug`/`jogo_nome`
  linking the preset to a catalog/collection game (fills the match
  name and reuses the game cover in shares) and `categorias` (`id`,
  `pontos`, localized `rotulo`).
- New presets or edits can be published through normal catalog
  migrations with the `upsert_rule`, `patch_rule` and `delete_rule`
  ops. Example: `dart run tool/catalog_migration.dart --op
  upsert-rule --from regra.json --name add-preset --yes`. The tool
  updates the JSON table, writes an immutable migration and adds
  `min_app_version` so older apps stop before applying the rule op.
- User presets created from the "Custom" wizard step are stored in
  the local `game_rules_custom` table and travel in backups.

## Game metadata in the catalog

Each entry can declare, in addition to the search fields:

- `placar`: optional Score Keeper preset used to pre-select the
  game's rule and target when starting a match.
  E.g. `{"regra": "catan", "meta": 10}` or
  `{"regra": "cartas", "meta": 200}` (Flip 7-style card sum).
  Supported rules: `standard`, `lowest`, `catan`, `cards`.
- `apelidos`: optional list of alternative names used in search and
  when matching collection games (e.g. `["Flipper7", "Flip7"]` for
  Flip 7).

The lightweight index (`assets/database/index.json`) and the snapshot
copy these fields, so the Score Keeper works even before downloading
the full base. After changing `games.json`, run `make catalog` and
`make catalog-snapshot`.

## Manual step: publish the snapshot

The snapshot binary (~5 MB) is committed by hand, outside CI:

```sh
make catalog           # regenerates the bundled index if the base changed
make catalog-snapshot  # generates catalog/snapshot/*.br + manifest entry
git add catalog/snapshot/games.json.br catalog/snapshot/index.json.br \
        catalog/manifest.json
```

Merging to `main` publishes it. Without a published snapshot, the app
still works with the index alone and the download card honestly warns
that the base has not been published yet.
