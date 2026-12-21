# Offline catalog

`assets/database/games.json` is the source of truth of the offline
suggestion catalog (search first, manual registration as fallback).
It is NOT bundled: it is ~23 MB raw. The app bundles
two generated layers instead:

- `assets/database/index.json` (~0.4 MB) — light search index
  (nome, slug, capa, jogadores, tempo, designer, bgg_id, ano);
- `assets/database/games.json.gz.b64.part01`, `part02`, ... (~9 MB
  total, ~800 KB each) — full base with description + rules,
  gzip-compressed, base64-encoded and split into parts so each
  asset stays text and under per-file size limits of text-only
  tooling (a raw `.gz` would be ~6.9 MB but binary). Parts are
  concatenated in order and decompressed in an isolate only when a
  game is added; each part is declared explicitly in `pubspec.yaml`
  (the raw `games.json` never is).
Each entry:

```json
{
  "nome": "10 Days in Europe",
  "slug": "10-days-in-europe",
  "descricao": { "en": "...", "ptbr": "..." },
  "regras_markdown": {
    "en": "---\nplayer_count: \"2-4\"\nplay_time: \"20-30 min\"\ndesigner: \"...\"\nbgg_id: 5867\n---\n\n## Components\n...",
    "ptbr": "..."
  },
  "ano_lancamento": null,
  "pais": "",
  "link_capa": "",
  "idioma_original": "en",
  "verificacao": "verified"
}
```

Notes:

- `player_count` / `play_time` / `designer` / `bgg_id` are read from the
  markdown frontmatter; the frontmatter itself is never rendered.
- Adding a game copies a localized snapshot of description + rules
  into the local database (`catalog_slug`, `description`,
  `rules_markdown` columns), so rules keep working offline, follow the
  app language (pt → ptbr, es → en) and travel with backups.
- The index is loaded lazily when the add flow opens, parsed in a
  background isolate (`compute`) and cached; startup never pays for it.
  Search is accent-insensitive over name + slug and uses only the
  index. The compressed full base is decompressed on first add.
- Add flow supports multi-select: mark several games and add them all
  at once (already-owned games are skipped).

## Updating the base

1. Replace `assets/database/games.json` with the new full base.
2. Run `dart run tool/build_catalog.dart` (or `make catalog`,
   `PART_SIZE=512 make catalog` for smaller parts) — regenerates
   `index.json` and the `games.json.gz.b64.partNN` parts, deletes
   stale parts from a larger previous base, rewrites the part list
   in `pubspec.yaml`, and verifies the parts reconstruct the base
   byte for byte.
3. Commit `games.json`, `index.json`, all parts and `pubspec.yaml`.

`dart run tool/build_catalog.dart --check` (or `make catalog-check`)
verifies without writing: committed parts must reconstruct
`games.json` byte for byte and the index must match the base —
run it after pulling a base update someone else committed. The
companion `tool/base64_assets.dart` lists/verifies every base64
asset in the repo (catalog parts included); see `tool/README.md`.
