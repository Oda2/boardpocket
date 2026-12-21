# Preços na wishlist

## Decisão

O preço da wishlist é **manual**: a pessoa registra o preço atual e,
opcionalmente, um preço-alvo por item. O app guarda os dois em centavos,
registra o histórico de mudanças do preço atual (data + valor), mostra um
selo quando o preço atual fica igual ou abaixo do alvo e permite ordenar
por desconto em relação ao alvo. Não há busca automática de preços.

## Por que não Mercado Livre

A API pública de busca do Mercado Livre foi testada sem autenticação:

```
GET https://api.mercadolibre.com/sites/MLB/search?q=...
→ 403 Forbidden (sem auth)
```

Ou seja, a busca pública não responde sem credenciais/OAuth, e embutir
credenciais de um app no cliente (APK/web) não é aceitável: qualquer
pessoa extrairia o segredo. Sem um backend próprio para intermediar a
chamada, não há integração viável — e o BoardPocket não tem backend.

Por isso **não** integramos a API do Mercado Livre (nem scraping, que é
frágil e contra os termos). Os links de busca nas lojas (Mercado Livre,
Amazon, Google Shopping etc., no toque longo do item) continuam sendo o
caminho para conferir o preço na loja; o valor encontrado é registrado
manualmente no item.

## Como funciona

- **Preço atual** e **preço-alvo** são digitados no cadastro/edição do
  item, em reais, aceitando o formato brasileiro (`1.234,56`) e também
  `1234,56`, `59.99` ou `1234`. São persistidos em centavos
  (`current_price_cents` / `target_price_cents`, schema v8).
- **Histórico**: toda vez que o preço atual muda (inclusive ao cadastrar
  com preço), uma entrada com data e valor é acrescentada
  (`price_history`, JSON). O histórico aparece na folha de opções do
  item (toque longo).
- **Selo**: quando `preço atual <= preço-alvo`, o item ganha o selo
  "No alvo!" na lista.
- **Ordenação**: além de "Mais recentes", dá para ordenar por desconto
  em relação ao alvo — quem está mais abaixo do alvo (em proporção)
  vem primeiro; itens sem preço-alvo vão para o fim, por recência.
- Itens antigos, que só tinham o preço em texto livre (`price`), têm o
  valor interpretado na migração para a v8 quando o texto é um número
  reconhecível; o texto original é preservado.
- Backup (export/import JSON) inclui os novos campos; a importação
  filtra colunas desconhecidas, então backups antigos e de versões
  futuras continuam importáveis.

## Futuro

Se um dia houver um backend (ou uma API de preços realmente pública e
sem segredo no cliente), a atualização automática pode preencher o
mesmo `current_price_cents` e acrescentar ao histórico — o modelo já
suporta isso sem mudança de schema.
