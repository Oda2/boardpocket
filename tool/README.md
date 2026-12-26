# tool/ — scripts do repositório

Scripts de manutenção, rodados da raiz do repo. Nenhum deles é
empacotado no app.

| Script | Para quê |
| --- | --- |
| `build_catalog.dart` | Gera o índice leve embutido (`index.json`) a partir de `assets/database/games.json` |
| `catalog_snapshot.dart` | Gera a base completa baixável em `catalog/snapshot/` (Brotli) + entrada `snapshot` no manifest; commit manual dos `.br` |
| `catalog_migration.dart` | Migration online interativa; regenera o snapshot ao cruzar 20 migrations |
| `base64_assets.dart` | Organiza todos os assets em base64 do repo (ilustrações, espelho de ícones): listar, verificar integridade, codificar e decodificar |
| `check_coverage.sh` | Gate de cobertura usado pelo CI (`bash tool/check_coverage.sh 90`) |
| `_sha256.dart` | SHA-256 puro usado pelos scripts acima (sem dependência nova) |

## Catálogo híbrido: índice embutido + base baixável

A base completa (`assets/database/games.json`, ~23 MB) não vai no
bundle, e nem a versão comprimida: o APK embute só o índice leve
(`index.json`, busca/capa offline). Descrição + regras chegam pelo
snapshot baixável (`catalog/snapshot/games.json.br` +
`index.json.br`, ~5,4 MB), oferecido no onboarding e em
Configurações → Catálogo, sempre com toque explícito.

```sh
# Regenerar o índice embutido
dart run tool/build_catalog.dart

# Gerar o snapshot baixável + entrada no manifest (commit manual)
make catalog-snapshot

# Só conferir, sem escrever nada: índice bate com a base? Snapshot
# commitado (se houver) reconstrói o games.json byte a byte?
dart run tool/build_catalog.dart --check
```

A geração é reproduzível (mesma entrada → mesmo arquivo, byte a
byte) e o snapshot verifica o round-trip antes de reportar sucesso.
Ao atualizar a base fora de migration: substitua o `games.json`,
rode `make catalog && make catalog-snapshot` e commite `games.json`,
`index.json`, `catalog/snapshot/*.br` e `catalog/manifest.json`.
Detalhes em `catalog/README.md`.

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
