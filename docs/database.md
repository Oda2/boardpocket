# Database schema, backup and migrations

BoardPocket is local-first: no account, no server. Native builds use
SQLite (`boardpocket.db`, via sqflite); the web build stores the same
collections as JSON in `SharedPreferences` (see
[web-storage.md](web-storage.md) for the IndexedDB evaluation).

## Schema v8 (native)

`NativeDatabase` opens the database at **version 8**
(`lib/data/database/native_database.dart`). Tables:

### `games`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | TEXT PK | UUID |
| `title` | TEXT NOT NULL | |
| `image_path` | TEXT | durable cover path or data URI (P0-05) |
| `players`, `time` | TEXT NOT NULL | display labels; `time` is canonical (`90m`) |
| `category` | TEXT NOT NULL | `''` when unknown (never invented) |
| `min_players`, `max_players`, `play_time` | INTEGER | nullable |
| `last_session_ms` | INTEGER | last timed-session duration |
| `complexity` | REAL | nullable |
| `total_plays`, `wins`, `losses` | INTEGER DEFAULT 0 | counters |
| `win_rate` | REAL DEFAULT 0.0 | fraction, not percent |
| `last_played` | INTEGER | epoch ms, nullable |
| `catalog_slug`, `description`, `rules_markdown` | TEXT | offline-catalog snapshot (v5) |
| `created_at`, `updated_at` | INTEGER NOT NULL | epoch ms |

### `play_records` (v6, `duration_ms` in v7)

`id` TEXT PK, `game_id` TEXT NOT NULL, `won` INTEGER NOT NULL DEFAULT 0,
`played_at` INTEGER NOT NULL (epoch ms), `duration_ms` INTEGER nullable.
Index `idx_play_records_game (game_id, played_at DESC)`. Deleting a game
cascades to its records in the same transaction (P0-04). Plays recorded
before v6 have counters only, no dated rows.

### `wishlist` (prices in v8)

`id` TEXT PK, `title` TEXT NOT NULL, `image_path`, `image_url`, `price`
(legacy free text, kept), `purchase_url`, `players`/`time` TEXT NOT NULL,
`tag`, `category`, `created_at` INTEGER NOT NULL,
`current_price_cents`/`target_price_cents` INTEGER (cents, never floats),
`price_history` TEXT (append-only JSON list of `{at, cents}`).

### `players` / `settings`

`players`: `id` TEXT PK, `name` TEXT NOT NULL, `created_at` INTEGER.
`settings`: `key` TEXT PK, `value` TEXT NOT NULL (seeded with
`dark_mode`, `language`, `initialized`). Theme/language/user name also
live in `SharedPreferences` via `SettingsRepository`.

## Migrations

`_upgradeDB` runs cumulative, PRAGMA-guarded steps so fresh installs and
partially-upgraded databases converge to the same shape:

- **v2** — `games.wins`, `games.losses`.
- **v3** — `games.last_session_ms`.
- **v4** — repair: fresh v3 installs created `games` without
  `last_session_ms`; add it when missing.
- **v5** — `games.catalog_slug`, `description`, `rules_markdown`.
- **v6** — `play_records` table + index.
- **v7** — `play_records.duration_ms`.
- **v8** — wishlist price columns + backfill of `current_price_cents`
  from the legacy `price` text when it parses as an amount.

Rules for new migrations: guard every `ALTER TABLE` with
`PRAGMA table_info`, never drop user data, add a migration test with a
database created at the old version, and bump `version:` here and in
this document together.

## Backup format (version 1)

Export (`BackupService.exportToJson`) writes one JSON object:

```json
{
  "version": 1,
  "games": [ { "id": "...", "...": "one row per game" } ],
  "wishlist": [ ],
  "players": [ ],
  "play_records": [ ],
  "settings": [ { "key": "...", "value": "..." } ],
  "user_name": "display name (P2-03)"
}
```

Import is **replace-all with explicit confirmation** (P0-03): the file is
validated first (version ≤ supported, section types, string ids), a
summary (games/plays/wishlist/players) is shown, and only then is the
data replaced — natively in one transaction with rollback, on web
atomically in memory before persisting. Unknown columns are filtered on
import, so newer backups degrade gracefully on older builds. A backup
without `user_name` keeps the current name; an empty string clears it.
Cancelling or an invalid file changes nothing.
