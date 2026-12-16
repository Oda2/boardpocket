# Changelog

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
