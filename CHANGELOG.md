# Changelog

## 0.3.0

### Coleção
- Compartilhar coleção: cartão com logo, totais de jogos/partidas/
  vitórias e capas dos jogos mais jogados, compartilhado como imagem
  com legenda localizada (na web sem compartilhamento de arquivo, a
  legenda é copiada).

### Adicionar jogo
- Leitor de código de barras da caixa (EAN-13/UPC-A) na busca do
  catálogo, com digitação manual sempre disponível. O código é
  resolvido pelo Open Products Facts e a busca abre pré-preenchida
  com o nome do jogo; sem identificação, busca pelo código e oferece
  cadastro manual.

### Visual e experiência
- Fundo igual ao mockup planejado, com textura de papel, vinheta e
  ornamentos discretos em todas as telas, nos temas claro e escuro.
- Seletor de jogadores por toque no padrão visual do projeto, com a
  paleta da caixa de jogo europeu em vez do visual neon genérico.
- Wishlist: segurar um item abre as opções de onde comprar
  (Mercado Livre, Amazon, Google Shopping e outras lojas).

### Correções
- Capas grandes também para jogos antigos e itens da wishlist, que
  antes ficavam presos na imagem pequena.
- Textos em inglês vazando na interface em português corrigidos e
  botões sem corte de rótulo.

## 0.2.1

### Capas e visual
- Capas em qualidade de verdade: fonte externa de capas grandes
  (The Board Game Database) com fallback para o CDN do BGG e, por
  último, inicial ilustrada do jogo. A mesma capa aparece na busca,
  na confirmação, na coleção, nos recentes e no detalhe.
- Coruja das ilustrações com fundo transparente de verdade, sem o
  quadrado branco no cabeçalho e nas telas vazias.
- Tema claro como padrão ao abrir o app (Sistema/Claro/Escuro
  continuam em Ajustes e a escolha salva vence).

### Coleção e partidas
- Confirmação ao adicionar do catálogo: capa e dados do jogo antes
  de gravar na coleção.
- Histórico de partidas no detalhe do jogo, com datas e remoção de
  partida individual (contadores e taxa de vitória recalculados).
- "Jogados recentemente" agrupado por dia (Hoje/Ontem/data), um
  card por jogo e dia agregando as partidas, sem lista infinita.

### Interno
- CI em Java 21, sem o job frágil de notificação do Coveralls e
  com threshold de cobertura de 90%.

## 0.2.0

Nova identidade visual "caixa de jogo europeu": papel creme, títulos
serifados (Fraunces) e tintas naturais (terracota, verde-sálvia,
mostarda, azul-petróleo e vinho), com ilustrações em aquarela.

### Coleção
- Contador de jogos e partidas no cabeçalho.
- Ordenação: recentes, nome, mais jogados e complexidade.
- Seção "Jogados recentemente".
- Cards com selo de categoria, metadados legíveis (mínimo 12px) e
  rodapé com partidas e percentual de vitórias.
- Empty states distintos para coleção vazia e busca sem resultado,
  com ilustração da coruja e ação de limpar filtros.
- Botão estendido "+ Adicionar jogo".

### Demais telas
- Wishlist, Settings, detalhe do jogo e Randomizer redesenhados na
  mesma identidade, com textura de papel de fundo.
- Banner de meeples no Randomizer; título alinhado com a aba.
- Tooltips e semantics em botões de ícone e abas (acessibilidade).

### Correções
- Chip "Todos" em português/espanhol zerava a coleção ao ser tocado.
- Cores do tema de cards trocadas entre claro e escuro.
- Busca sem resultado mostrava o empty state errado.
- `print` esquecido na importação de backup.

### Interno
- Migração do tema: `colorScheme` e `textTheme` como fonte da
  verdade (ternários manuais de cor 39 → 7; `TextStyle` inline
  128 → 16), com piso tipográfico de 12px.
