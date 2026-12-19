# Offline catalog

`assets/database/games.json` is the bundled suggestion catalog used by
the add-game flow (search first, manual registration as fallback).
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
- The catalog is loaded lazily when the add flow opens, parsed in a
  background isolate (`compute`) and cached; startup never pays for it.
  Search is accent-insensitive over name + slug.

## Scaling to ~1,676 games

Rules markdown is the bulk of the file. At ~10–20 KB per game (two
languages), the full base lands around 20–35 MB of JSON. That is fine
for lazy loading + isolate parsing, but it inflates the app bundle and
the web download. When the full base lands, prefer splitting it:

1. `assets/database/index.json` — one light row per game
   (nome, slug, players/time/designer, cover) for instant search;
2. `assets/database/games/<slug>.json` — description + rules per game,
   loaded only when that game is added or opened.

`CatalogService` already isolates loading behind an injectable loader,
so the split only changes the loader and the add/detail fetch, not the
UI. Keep `slug` stable across releases: collections reference it.
