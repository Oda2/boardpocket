# Catálogo online (snapshot + migrations)

Catálogo híbrido: o APK embute só o índice leve
(`assets/database/index.json`, busca/capa offline sempre). A base
completa (descrição + regras, ~5,4 MB com o índice) é um download
único e opcional, oferecido no onboarding, em convites contextuais
e em Configurações → Catálogo — nunca em background, nunca
bloqueando o app. Servido via
`https://raw.githubusercontent.com/Oda2/boardpocket/main/catalog/`:

- `snapshot/games.json.br` + `snapshot/index.json.br`: a base na
  versão indicada na entrada `snapshot` do `manifest.json`
  (versão, nº de jogos, bytes e SHA-256 de cada arquivo).
- `migrations/NNNN.json.br`: migrations numeradas imutáveis depois
  do snapshot. Instalação nova baixa snapshot + migrations depois
  dele (normalmente zero). Gerar: `make catalog-migration`
  (interativo: inserir/atualizar/renomear/deletar). Migration
  publicada nunca é editada — corrija com uma nova.
- O snapshot regenera sozinho no `make catalog-migration` ao cruzar
  o limiar de 20 migrations desde o último snapshot (não a cada
  migration, pra não inchar o histórico com binário de ~5 MB).

## Metadados de jogo no catálogo

Cada entrada pode declarar, além dos campos de busca:

- `placar`: preset opcional do Placar, usado para pré-selecionar a
  regra e a meta do jogo na hora de iniciar uma partida.
  Ex.: `{"regra": "catan", "meta": 10}` ou
  `{"regra": "cartas", "meta": 200}` (soma de cartas estilo Flip 7).
  Regras suportadas: `standard`, `lowest`, `catan`, `cards`.
- `apelidos`: lista opcional de nomes alternativos usados na busca
  e no casamento de jogos da coleção (ex.: `["Flipper7", "Flip7"]`
  para Flip 7).

O índice leve (`assets/database/index.json`) e o snapshot copiam
esses campos, então o Placar funciona mesmo antes de baixar a base
completa. Depois de alterar `games.json`, rode `make catalog` e
`make catalog-snapshot`.

## Passo manual: publicar o snapshot

O binário do snapshot (~5 MB) é commitado à mão, fora de CI:

```sh
make catalog           # regenera o índice embutido, se a base mudou
make catalog-snapshot  # gera catalog/snapshot/*.br + entrada no manifest
git add catalog/snapshot/games.json.br catalog/snapshot/index.json.br \
        catalog/manifest.json
```

Mergear na main publica. Sem snapshot publicado, o app funciona
só com o índice e o cartão de download avisa honestamente que a
base ainda não foi publicada.
