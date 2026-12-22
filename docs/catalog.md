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

## Decision: keep the 23 MB source in the repo, out of the bundle (P2-07)

Measured on the current base (3,653 games):

| Artefact | Size | Bundled? |
| --- | ---: | --- |
| `assets/database/games.json` (source of truth) | 23,206,854 B (~22.1 MiB) | **No** — never listed in `pubspec.yaml` |
| `assets/database/index.json` (search index) | 730,294 B (~0.7 MiB) | Yes |
| `games.json.gz.b64.part01..12` (full base, gzip+base64) | 9,363,724 B total, ≤ 819,200 B each | Yes |

Options considered:

- **Bundle the raw `games.json`** — rejected: +23 MB in every APK/AAB
  and web download for data that compresses to ~9.4 MB, and startup
  would still have to avoid parsing it.
- **Download the catalog on demand** — rejected for now: it needs a
  host we operate (or a third-party URL that can rot), breaks the
  offline-first promise on first use, and adds a network disclosure
  to the privacy policy. Revisit only if the base grows past what
  the compressed parts can reasonably ship (see the guard below).
- **Git LFS / external storage for the source** — rejected: the
  repo's text-only tooling (base64 assets, per-file limits) is why
  the parts exist; LFS would make clones and CI depend on LFS
  bandwidth/availability to regenerate anything.
- **Keep the source in the repo, ship compressed parts** — chosen.
  `games.json` stays versioned as the regenerable source of truth
  (do not delete it: `tool/build_catalog.dart` rebuilds `index.json`
  and every part from it, and `--check` proves the parts reconstruct
  it byte for byte), while the app bundle only carries the index
  plus the gzip/base64 parts, loaded lazily.

Guard: `test/plan_p2b_test.dart` fails if `games.json` is ever
added to the `pubspec.yaml` assets, if a listed part is missing or
grows past 900 KB, if the parts total passes 12 MB, or if the index
passes 1 MB — crossing one of those is the signal to re-open the
download-on-demand option instead of silently bloating the bundle.
