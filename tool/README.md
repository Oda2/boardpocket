# tool/ — scripts do repositório

Scripts de manutenção, rodados da raiz do repo. Nenhum deles é
empacotado no app.

| Script | Para quê |
| --- | --- |
| `build_catalog.dart` | Gera os assets do catálogo a partir de `assets/database/games.json`: índice leve (`index.json`) + base completa em um único arquivo Brotli (`games.json.br`) |
| `base64_assets.dart` | Organiza todos os assets em base64 do repo (ilustrações, espelho de ícones): listar, verificar integridade, codificar e decodificar |
| `check_coverage.sh` | Gate de cobertura usado pelo CI (`bash tool/check_coverage.sh 90`) |
| `_sha256.dart` | SHA-256 puro usado pelos scripts acima (sem dependência nova) |

## Catálogo: índice leve + base Brotli

A base completa (`assets/database/games.json`, ~23 MB) não vai no
bundle. O que vai é o índice leve (`index.json`, busca) + a base
comprimida em um único arquivo Brotli (`games.json.br`, ~5 MB,
descrição + regras), carregada preguiçosamente só quando um jogo é
adicionado.

```sh
# Regenerar índice + games.json.br
dart run tool/build_catalog.dart

# Só conferir, sem escrever nada: o games.json.br commitado
# reconstrói o games.json byte a byte? O índice bate com a base?
dart run tool/build_catalog.dart --check
```

A geração é reproduzível (mesma entrada → mesmo arquivo, byte a
byte) e toda build verifica o round-trip antes de reportar sucesso.
Ao atualizar a base: substitua o `games.json`, rode o script e
commite `games.json`, `index.json` e `games.json.br`.

## Base64: organizar os assets de texto

```sh
dart run tool/base64_assets.dart list     # tudo que existe, com tamanhos
dart run tool/base64_assets.dart verify   # decodifica tudo + SHA-256
dart run tool/base64_assets.dart encode assets/illustrations/nova.webp
dart run tool/base64_assets.dart decode assets/illustrations/owl_empty_state.webp.b64
```

Grupos reconhecidos: `assets/**/*.b64` (ilustrações, quebra de
linha a cada 76 colunas) e `tool/icon-b64/**/*.png.b64` quando um
pacote `--b64` de ícones existir (ícones commitados são PNG puro
desde o P3-04; `generate_icons.py` só escreve `.b64` com `--b64`).
`verify` sai com código não-zero se algo não decodificar — bom para
rodar antes de commitar asset novo.

- `play_release_notes.py` — notas da Play por locale a partir do CHANGELOG (`### pt-BR`/`en-US`/`es-ES` opcionais; sem elas, en/es recebem linha genérica localizada).
