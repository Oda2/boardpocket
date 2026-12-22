# tool/ — scripts do repositório

Scripts de manutenção, rodados da raiz do repo. Nenhum deles é
empacotado no app.

| Script | Para quê |
| --- | --- |
| `build_catalog.dart` | Quebra `assets/database/games.json` em arquivos menores: índice leve (`index.json`) + partes `games.json.gz.b64.partNN` (gzip + base64), e reescreve a lista de partes no `pubspec.yaml` |
| `base64_assets.dart` | Organiza todos os assets em base64 do repo (ilustrações, partes do catálogo, espelho de ícones): listar, verificar integridade, codificar e decodificar |
| `check_coverage.sh` | Gate de cobertura usado pelo CI (`bash tool/check_coverage.sh 90`) |
| `_sha256.dart` | SHA-256 puro usado pelos scripts acima (sem dependência nova) |

## Catálogo: quebrar o database em arquivos menores

A base completa (`assets/database/games.json`, ~23 MB) não vai no
bundle. O que vai é o índice leve + a base comprimida e dividida em
partes de texto, porque binário grande não sobe pela ferramenta de
push e cada arquivo precisa ficar abaixo do limite por arquivo.

```sh
# Regenerar índice + partes (padrão: partes de até 800 KB)
dart run tool/build_catalog.dart

# Partes menores/maiores
dart run tool/build_catalog.dart --part-size=512

# Só conferir, sem escrever nada: as partes commitadas reconstroem
# o games.json byte a byte? O índice bate com a base?
dart run tool/build_catalog.dart --check
```

A geração é reproduzível (mesma entrada → mesmos arquivos, byte a
byte) e toda build verifica o round-trip antes de reportar sucesso.
Ao atualizar a base: substitua o `games.json`, rode o script e
commite `games.json`, `index.json`, todas as partes e o
`pubspec.yaml`. Detalhes em `docs/catalog.md`.

## Base64: organizar os assets de texto

```sh
dart run tool/base64_assets.dart list     # tudo que existe, com tamanhos
dart run tool/base64_assets.dart verify   # decodifica tudo + SHA-256
dart run tool/base64_assets.dart encode assets/illustrations/nova.webp
dart run tool/base64_assets.dart decode assets/illustrations/owl_empty_state.webp.b64
```

Grupos reconhecidos: `assets/**/*.b64` (ilustrações, quebra de
linha a cada 76 colunas), `assets/database/*.b64.partNN` (partes do
catálogo, concatenadas e descomprimidas na verificação) e
`tool/icon-b64/**/*.png.b64` quando um pacote `--b64` de ícones existir (ícones commitados são PNG puro desde o P3-04; `generate_icons.py` só escreve `.b64` com `--b64`).
`verify` sai com código não-zero se algo não decodificar — bom para
rodar antes de commitar asset novo.

- `play_release_notes.py` — notas da Play por locale a partir do CHANGELOG (`### pt-BR`/`en-US`/`es-ES` opcionais; sem elas, en/es recebem linha genérica localizada).
