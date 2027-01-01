# Ludopedia integration — knowledge base

Reference notes for the optional BoardPocket integration with the
[Ludopedia API](https://ludopedia.com.br/api/documentacao.html). The API is
OAuth 2.0 protected and currently documented as **alpha**, so endpoints can
change; re-check the official docs before adding new calls.

## 1. Getting a Ludopedia `access_token`

BoardPocket never creates or embeds Ludopedia credentials. The user obtains an
`access_token` on the Ludopedia side and pastes it into the app.

### Option A — app owner token (simplest, for your own account)

1. Sign in to your Ludopedia account.
2. Open <https://ludopedia.com.br/aplicativos> and create a new application
   (the form is also at <https://ludopedia.com.br/aplicativo>). Accept the API
   terms of use.
3. After the application is created, Ludopedia shows:

   | Field | Purpose |
   | --- | --- |
   | `app_id` | Public application/client id |
   | `app_key` | Secret application/client secret — keep it private |
   | `access_token` | Automatically generated token for the **application owner's own account** |

4. Copy the `access_token`. This owner token is enough for BoardPocket when the
   user wants to read and update their own Ludopedia data.

Official documentation: *"O `access_token` gerado automaticamente corresponde a
um token para acesso a dados do próprio usuário dono do aplicativo."*

> The `access_token` is a password-equivalent secret. Never commit it, paste it
> into an issue, or ship it inside an app build.

### Option B — authorized user token (OAuth 2.0 authorization code flow)

Use this only if you are building a service that acts on behalf of *other*
Ludopedia users. The secret `app_key` must stay on a server; never put it in
browser JavaScript or in an installed app.

1. Register a **Redirect URI** in the application page
   (<https://ludopedia.com.br/aplicativos>).
2. Send the user to:

   ```text
   https://ludopedia.com.br/oauth?app_id=<APP_ID>&redirect_uri=<REDIRECT_URI>
   ```

   The user approves or denies access on Ludopedia. On approval, Ludopedia
   redirects back to the registered URI with a `code` query parameter. On
   denial or error it sends `error` and `error_description` instead.
3. Exchange the `code` with a server-side `POST` to
   `https://ludopedia.com.br/tokenrequest`:

   ```bash
   curl -X POST https://ludopedia.com.br/tokenrequest \
     -d grant_type=authorization_code \
     -d code=<CODE> \
     -d client_id=<APP_ID> \
     -d client_secret=<APP_KEY> \
     -d redirect_uri=<REDIRECT_URI>
   ```

   The `code` expires in **2 minutes** and is single-use. The response is JSON
   containing the user `access_token`.
4. Paste that token into BoardPocket (Option A's flow is otherwise identical).

Notes from the official docs:
- `client_id` is the `app_id`; `client_secret` is the `app_key`.
- `redirect_uri` must match the one registered for the application.
- `client_secret` must never run in a browser or installed app.
- Optional scopes (for example store scopes) must be enabled in the app
  registration; without the corresponding scope the API answers `403`.

### API terms / attribution

Ludopedia grants free API access provided the project attributes Ludopedia as
the data source and links to the site where data is shown, for non-commercial
use, without building a Ludopedia clone. Ludopedia may block access if it
considers it necessary. Questions: `api@ludopedia.com.br`.

## 2. Using the token in BoardPocket

1. Open **Settings → Integrations → Ludopedia** on an Android, iOS or desktop
   build. The integration is intentionally unavailable in the web build because
   the Ludopedia API rejects browser CORS preflights.
2. Tap the Ludopedia tile, paste the `access_token`, and save.
3. BoardPocket validates the token with `GET /api/v1/me`:
   - `401` / `403` are rejected inline and the token is not saved;
   - a network failure still saves the token (the user may be offline);
   - if the app display name is blank, it is filled with the `usuario`
     returned by `/me`.
4. The token is stored only on the device (SharedPreferences), masked in the
   UI, excluded from JSON backups, never embedded in the app, and only sent to
   `ludopedia.com.br/api/v1/`.

### Opt-in play sharing

Sending recorded plays to Ludopedia is a **separate, opt-in** toggle in the same
Integrations section:

- default: **off**;
- requires a connected token (clearing the token also turns sharing off);
- unavailable on the web build;
- sending happens after the local play is saved, asynchronously, so a
  Ludopedia failure or timeout never blocks or rolls back local history.

## 3. API conventions used by BoardPocket

- Base URL: `https://ludopedia.com.br/api/v1/`
- Authentication header on every request:

  ```http
  Authorization: Bearer <access_token>
  ```

- Quick check:

  ```bash
  curl -H "Authorization: Bearer $LUDOPEDIA_ACCESS_TOKEN" \
    https://ludopedia.com.br/api/v1/me
  ```

  Example response: `{"id_usuario":1,"usuario":"Vegeta","thumb":"..."}`

### Endpoints currently used

| Method | Endpoint | Purpose in BoardPocket |
| --- | --- | --- |
| `GET` | `/jogos?search=<query>&tp_jogo=b&page=<n>` | Search Ludopedia while adding a game |
| `GET` | `/jogos/{id_jogo}` | Fetch full game sheet (cover, players, time, complexity, category, description) |
| `GET` | `/me` | Validate the token and obtain `id_usuario` / `usuario` |
| `POST` | `/partidas` | Create a play when the user enabled play sharing |

Search results are matched conservatively against the local title (normalized
exact/containment match). Matched games persist the Ludopedia `id_jogo` in the
local `Game.ludopediaId` field (database schema v17, included in web storage and
backups), so later play sharing does not need to search again. Games without a
stored id fall back to the same title search.

### `POST /partidas` payload notes

The documented `Partida` body is built by
`lib/data/services/ludopedia_play_sync_service.dart`:

```json
{
  "id_partida": 0,
  "qt_partidas": 1,
  "fl_digital": 0,
  "duracao": 45,
  "dt_partida": "2026-01-02",
  "descricao": null,
  "jogo": {"id_jogo": 397},
  "expansoes": [],
  "jogadores": [
    {
      "id_partida_jogador": 0,
      "nome": "Vegeta",
      "id_usuario": 7,
      "fl_vencedor": 1,
      "vl_pontos": 25,
      "observacao": null
    }
  ]
}
```

Important constraints from the API schema and docs:

- `id_partida: 0` means a new play (a non-zero id updates an existing play owned
  by the user).
- `dt_partida` uses `yyyy-mm-dd`.
- `duracao` is in minutes, nullable, maximum `1435`.
- `jogo` only needs `id_jogo`.
- `expansoes` is an array (empty when no expansion is tracked).
- `jogadores` requires at least one player, and the **logged user must be in the
  array** using `id_usuario` obtained from `/me`. Players without a Ludopedia
  account are sent with `nome` and `id_usuario: null`.
- New players use `id_partida_jogador: 0`; `fl_vencedor` is `0`/`1`;
  `vl_pontos` is nullable and limited to `-999..999`.
- Total plays recorded in one call are limited by `qt_partidas` (1–5);
  BoardPocket always sends one play per local record.

## 4. Error handling and code map

Every service returns a tolerant `LudopediaStatus` instead of throwing:

| Status | Meaning |
| --- | --- |
| `ok` | HTTP 200/201 with the expected JSON shape |
| `unauthorized` | HTTP 401 — missing, invalid or expired token |
| `forbidden` | HTTP 403 — token valid but lacks permission/scope |
| `networkError` | Offline, timeout, DNS or any other transport/5xx failure |
| `badResponse` | HTTP succeeded but the body did not match the documented shape |

Relevant files:

- `lib/data/services/ludopedia_service.dart` — HTTP client, `/jogos`, `/jogos/{id}`, `/me`, `/partidas`
- `lib/data/services/ludopedia_sync_service.dart` — catalog metadata sync and conservative title matching
- `lib/data/services/ludopedia_play_sync_service.dart` — opt-in `POST /partidas` payload, `/me` guard and gating
- `lib/data/repositories/settings_repository.dart` — local token and opt-in play-sharing preferences
- `lib/presentation/providers/settings_provider.dart` — settings state and token/play-sync toggles
- `lib/presentation/screens/settings_screen.dart` — Settings → Integrations UI
- `lib/presentation/screens/catalog_search_screen.dart` — Ludopedia search while adding a game
- `lib/presentation/screens/score_screen.dart` — passes score participants/points/winner into play sharing

For tests, use an injected `http.Client` / fake `BaseClient` and never call the
real Ludopedia API.
