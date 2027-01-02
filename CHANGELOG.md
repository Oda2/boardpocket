# Changelog

## Unreleased

### Mobile first
- Empréstimo no Android: "Para quem foi emprestado?" agora abre um
  modal pesquisável com a lista de pessoas (ou nome livre digitado),
  no mesmo padrão da categoria; a faixa `EMPRESTADO` aparece na hora
  ao salvar e o histórico mostra quantos dias o jogo está emprestado.
- Detalhe do jogo (De quem é o jogo?): campo com lupa abre o modal de
  pesquisa de pessoa, posicionado depois de Preço pago (Opcional) e
  sem a parede de chips de sugestões.
- Placar: nos cards de Últimas partidas no celular, toque longo abre
  as opções da partida em uma folha inferior, sem o botão de três
  pontos; o Histórico ganhou filtros por mês/ano e por jogo.
- Coleção: complexidade em destaque na capa dos cards e visual mais
  claro no filtro de complexidade.
- Agendar partida: card ocupando toda a largura, opções ao tocar no
  card no celular, compartilhamento direto por WhatsApp/Telegram ou
  outros apps, e duração em campo livre (sugerida pelo jogo, podendo
  ficar "Livre").

## 0.10.0

### Calculadora no lançamento de rodada
- Calculadora embutida ao lado do ícone de câmera no campo de
  pontos: modo básico padrão só soma e subtrai (e porcentagem),
  mantendo a sequência ao pressionar `=` (ex.: `1+1=2`, `+1=3`,
  `+1=4`); modo avançado libera multiplicação, divisão, parênteses
  e fórmulas livres, com resultado ao vivo antes de aplicar ao
  campo de pontos.
- Botão `?` na calculadora abre um tutorial curto dos modos e da
  porcentagem, com exemplos (`200×30%=60`, `100+30%=130`,
  `100−30%=70`); porcentagem sem valor base mostra uma dica em vez
  de aplicar 0 ao campo.
- Visual do lançamento de rodada ajustado: mais espaçamento entre
  calculadora e foto, ícones em botões circulares, total do jogador
  em pílula, cartões mais arejados e teclado da calculadora com
  hierarquia visual entre números e operadores.

### Capas offline e backups
- Capas escolhidas no catálogo, na busca online, na Ludopedia ou na
  lista de desejos são baixadas uma vez para o armazenamento local
  do app (`covers/<uuid>.<ext>`, com caminho relativo no banco e
  data URI no web) e continuam aparecendo offline; se o download
  falhar, a URL original fica como fallback.
- Capas locais são embutidas em Base64 nos backups JSON e
  restauradas no armazenamento local ao importar em outro aparelho.

### Correções
- Fechar a folha de empréstimo não deixa mais timer/foco pendente
  durante a animação de saída.

### Teclado, opções e Coleção (prints da 0.9.2)
- Folhas com campo de texto (emprestar, registrar saída, agendar
  partida, categoria, lançamento de rodada) sobem com o teclado:
  campo focado visível, conteúdo rolável e Salvar fixo acima do
  teclado — o teclado não cobre mais a folha.
- Emprestar: busca de pessoa com lupa e avatar (resultados
  filtrados, no máximo 5) no lugar da parede de chips; nome livre
  continua valendo.
- Detalhe do jogo mais limpo: adicionar expansão, wishlist,
  emprestar/devolver e registrar saída/voltar saíram da tela para
  o botão de três pontos ao lado do remover, abrindo folha de
  opções conforme o contexto.
- Coleção: toque longo num jogo abre a mesma folha de opções
  (iniciar partida, editar, wishlist, emprestar, registrar saída,
  remover); toque curto continua abrindo o detalhe.
- Chips sem nível redundante: De amigos/Já tive/Emprestado e o
  dono não repetem na barra de filtros; limpar/voltar e filtro
  por dono mantidos, padrão único nas categorias.
- Jogados recentemente compacto: uma fileira horizontal de cards
  menores (até 8), com Ver tudo para o histórico agrupado por
  dia — a coleção volta a ser o foco.
- Lista de Desejos é o último chip de categoria, depois de
  Já tive.
- Ajustes: a foto de perfil segue a pessoa marcada como "eu"
  (avatar dela), sincronizada ao trocar pessoa/avatar.
- Sorteador por nome mostra foto/avatar da pessoa na lista e no
  resultado, com inicial como fallback.
- Listas de seleção (categoria, busca de pessoa, opções do jogo,
  tema/idioma, sugestões do catálogo) com leve tonalidade
  alternada por linha, no tema claro e no escuro, para identificar
  melhor cada item; o item selecionado ganha destaque próprio.

### pt-BR
Calculadora no lançamento de rodada: modo básico soma/subtrai (e porcentagem) em sequência; modo avançado com ×, ÷, parênteses e fórmulas, tutorial `?` e dica de porcentagem. Capas remotas agora ficam salvas localmente para uso offline e vão nos backups. Folhas sobem com o teclado, opções no botão de três pontos, toque longo na coleção, jogados recentemente compacto e ajustes de perfil/avatar/sorteador.

### en-US
Round-entry calculator: basic mode adds/subtracts (and percentage) in sequence; advanced mode adds ×, ÷, parentheses and formulas, with a `?` tutorial and percentage hint. Remote covers are now cached locally for offline use and included in backups. Keyboard-aware sheets, overflow options, collection long-press, compact recent plays, and profile/avatar/drawer fixes.

### es-ES
Calculadora al lanzar rondas: modo básico suma/resta (y porcentaje) en secuencia; modo avanzado con ×, ÷, paréntesis y fórmulas, tutorial `?` y ayuda de porcentaje. Las portadas remotas ahora se guardan localmente para uso sin conexión y se incluyen en las copias de seguridad. Hojas que suben con el teclado, opciones en tres puntos, pulsación larga en colección, recientes compactos y ajustes de perfil/avatar/sorteo.

## 0.9.2

### Detalhe, cadastro e estatísticas (prints da 0.9.1)
- Faixa diagonal EMPRESTADO também na capa da tela de detalhes,
  igual à da Coleção.
- Histórico de empréstimos (e de saídas): cada registro pode ser
  editado e removido, com confirmação.
- Botões do detalhe num padrão único e amigável — largura total,
  fundo sólido e contraste sobre o fundo ilustrado: adicionar
  expansão, wishlist, emprestar, registrar saída, marcar
  devolução e voltar para a coleção.
- Categoria no cadastrar/editar vira combo com busca (a lista
  cresceu): sem categoria e nova categoria continuam a um toque.
- Complexidade 0–5 com barra vertical (mesmo conceito do peso
  1.1): edição arrastando a barra em passos de 0,1, exibição com
  a barra no detalhe e o valor nos cards — sem truncar 1.1 em
  uma estrela.
- Editar jogo ganha "Sincronizar com a Ludopedia" individual
  (mesmo serviço da sincronização da coleção); sem token ou na
  web, o botão fica desabilitado explicando o motivo.
- Correção: editar o jogo/data/pontos de uma partida agora reflete
  na coleção — o registro da partida e os contadores (partidas,
  vitórias/derrotas, última partida) movem para o jogo certo.
- Nova tela Ajustes → Estatísticas: resumo da coleção, H-index,
  custo por partida (preço pago ÷ partidas), jogos parados
  (90/180/365 dias ou nunca jogados) e rivalidades diretas entre
  pessoas, tudo derivado dos dados locais.
- Data de aquisição no cadastro/edição (padrão hoje, editável) e
  preço pago opcional; schema v19 guardado, incluídos no backup.

### pt-BR
Novidades: faixa de emprestado no detalhe, histórico de empréstimos editável, botões mais limpos, categoria com busca, complexidade 0–5 em barra, sincronizar jogo com a Ludopedia, estatísticas da coleção e data de aquisição.

### en-US
New: loan ribbon on game details, editable loan history, cleaner buttons, searchable category picker, 0–5 complexity bar, per-game Ludopedia sync, collection statistics and acquisition date.

### es-ES
Novedades: banda de prestado en el detalle, historial de préstamos editable, botones más limpios, categoría con búsqueda, complejidad 0–5 en barra, sincronizar juego con Ludopedia, estadísticas y fecha de adquisición.

## 0.9.1

### Correções
- Detalhe do jogo: categoria longa não espreme mais o título (que
  quebrava letra a letra); título em largura total, chip de
  categoria abaixo e sem duplicar a categoria na linha de stats.
- Lançamento de rodada: "Cancelar" não quebra mais linha
  (botões Cancelar/Lançar rodada com largura igual).
- Botões outline (Adicionar expansão, Emprestar jogo, Registrar
  saída) com fundo sólido opaco e contraste sobre o fundo
  ilustrado; históricos de empréstimos/saídas em card sólido
  legível.
- Ajustes: seção Integrações só com a entrada da Ludopedia;
  conectar/token, sincronizar jogos e compartilhar partidas
  ficam dentro da página da Ludopedia.
- Folhas Emprestar jogo/Registrar saída: botão de salvar sempre
  visível e clicável (SafeArea + scroll, sem corte na borda
  inferior/teclado).

### pt-BR
Correções de layout: título do jogo sem quebrar, botão Cancelar inteiro, botões e histórico de empréstimos legíveis sobre o fundo, página própria da Ludopedia nos Ajustes e salvar empréstimo sempre clicável.

### en-US
Layout fixes: game title no longer breaks, Cancel button stays whole, buttons and loan history readable over the background, Ludopedia gets its own settings page, and saving a loan is always tappable.

### es-ES
Correcciones de diseño: el título del juego ya no se rompe, el botón Cancelar entero, botones e historial de préstamos legibles sobre el fondo, página propia de Ludopedia en Ajustes y guardar préstamo siempre tocable.

## 0.9.0

### Mesa completa: agendar, emprestar, timer por turno e fotos
- Agendar partida a partir do Placar: jogo opcional, data/hora,
  duração, local e convidados do cadastro; compartilhar arquivo
  `.ics` (Google Agenda/iPhone) ou texto pronto para WhatsApp e
  começar a partida com jogo e pessoas já preenchidos.
- Categoria visível "Emprestado" na Coleção, com faixa diagonal na
  capa: emprestar pelo detalhe do jogo com data, para quem (cadastro
  ou nome livre) e descrição; devolução em um toque e histórico de
  empréstimos preservado.
- Categoria visível "Já tive": registrar saída (vendido/doado/outro,
  data, valor opcional e descrição), fora da contagem da estante,
  com histórico e partidas antigas preservados; recomprou, volta
  para a coleção em um toque.
- Cronômetro da partida no wizard: sem timer, tempo total ou por
  turno (60s/90s/2min/personalizado), com relógio do jogador da vez,
  passar turno, alerta ao estourar e tempo médio por jogador no
  resultado.
- Fotos da mesa na partida (galeria/câmera), guardadas só no
  aparelho, no histórico da partida e no cartão de compartilhamento
  do resultado.
- Schema v18 (agendamentos, empréstimos, fotos, saídas e timer por
  turno), incluído em web e backups.

### Busca na Ludopedia
- Integração opcional com a API da Ludopedia: com o access_token do
  aplicativo cadastrado colado nos Ajustes (guardado só no aparelho,
  mascarado e fora dos backups), a busca ao adicionar jogo também
  consulta a Ludopedia e preenche o cadastro com capa, nome original
  e dados da ficha quando disponíveis. Sem token, nada muda; erros
  de token (401/403) e de rede são mostrados como são.
- Seção Configurações > Integrações: a Ludopedia aparece desativada
  e indisponível na versão web (a API rejeita o preflight CORS do
  navegador) e só funciona nas versões nativas/desktop.
- Sincronização dos jogos já cadastrados com a Ludopedia: busca cada
  título e atualiza capa, jogadores, tempo, complexidade/dificuldade,
  categoria e descrição, preservando partidas, posse e dados locais.
- Ao salvar o token, consulta `/me` e usa o `usuario` retornado como
  nome do app somente quando o nome ainda está vazio; token inválido
  (401/403) é rejeitado com erro claro.
- Tutorial inicial apresenta a integração com a Ludopedia apenas em
  aparelhos suportados (não aparece no web).
- Partidas na Ludopedia (opt-in): switch em Configurações >
  Integrações, desligado por padrão e indisponível no web, só ativo
  com token conectado. Com ele ligado, partidas registradas no app
  são enviadas para `POST /partidas` com jogo, data, duração e, em
  partidas de placar, jogadores, pontos e vencedor, sem impedir o
  registro local nem quebrar quando a Ludopedia está offline.
- O id do jogo na Ludopedia passa a ser salvo no cadastro local
  (schema v17, incluído em web e backups), reutilizado no envio de
  partidas e preenchido ao adicionar ou sincronizar jogos.

### pt-BR
Integração com a Ludopedia: busca e sincronização de jogos e envio opt-in de partidas com seu token. Mesa completa: agendar partida com convite, jogos emprestados e já tive, cronômetro por turno e fotos da mesa no resultado.

### en-US
Ludopedia integration: game search and sync, plus opt-in play sharing with your token. Complete table: schedule matches with invites, lent and previously owned games, per-turn timer and table photos in the result.

### es-ES
Integración con Ludopedia: búsqueda y sincronización de juegos y envío opcional de partidas con tu token. Mesa completa: programar partidas con invitación, juegos prestados y ya tuve, cronómetro por turno y fotos de la mesa en el resultado.

## 0.8.1

### Empate, expansões e categorias
- Empate ao atingir o objetivo com três saídas: sortear o vencedor,
  continuar só com os empatados ou encerrar empatados. O vencedor
  sorteado fica persistido e aparece em ranking, histórico, perfil
  e compartilhamento, com o selo "Vencedor sorteado" no card (foto),
  no reel (vídeo) e no texto compartilhado; editar a partida reseta
  esse marco.
- Aba "Expansões" no detalhe do jogo (após "Regras", só quando o
  jogo tem expansões), com cadastro, vínculo e remoção de expansões
  (schema v16, web e backup incluídos). Catan, Ticket to Ride e
  Carcassonne já vêm com expansões vinculadas do catálogo, incluindo
  posse/wishlist de expansões.
- Categorias personalizadas no formulário de jogo: criar e selecionar
  novas categorias além de "Sem categoria", reutilizadas nas próximas
  edições.
- Campo "De quem é o jogo?" sugere os amigos já cadastrados no
  elenco de pessoas.

### Presets de pontuação
- Presets visíveis de Catan, Flip 7, Ticket to Ride e Carcassonne
  ("Flip 7" substitui "Soma de cartas (Flip 7)"), com busca de
  presets, ícone e guia em modal.
- Preset personalizado para qualquer jogo: personalizar itens a
  partir de qualquer preset, etapa extra no wizard e opção de salvar
  o preset com nome para jogos futuros; presets podem ser vinculados
  ao jogo, com modos exclusivos, pontuação máxima por preset e
  entradas selecionáveis/cartas.
- Tabela de presets orientada a dados
  (`assets/database/game_rules_custom.json` com fallback), presets do
  usuário salvos no aparelho e novas regras publicáveis como
  migrations do catálogo (`upsert_rule`/`patch_rule`/`delete_rule`).
- Setup mais claro: removido o texto "Flip 7" da descrição de
  "Chegar ao alvo" e alvo padrão de 100 pontos (campo livre aceita
  qualquer valor); encerrar partida com 1 jogador corrigido.

### Coleção, Placar e detalhe do jogo
- Cards "Nunca jogados", "Empoeirados" e "O que jogar agora?" com
  padrão único: mesma altura, ícone e texto centrados no card e
  selo de contagem dentro do canto, sem desalinhar entre rótulo de
  uma e de duas linhas.
- Filtros unificados em uma única planilha: busca e "O que jogar
  agora?" abrem o mesmo lugar; jogos fora da coleção depois de
  "Minha coleção", com jogos de amigos na categoria "De amigos" e
  como sugestão no placar.
- Tutorial do Placar ("Sua mesa começa aqui") só quando não há
  nenhuma partida; depois fica no ícone de ajuda (?) da barra
  superior.
- Aba Partidas do jogo sem botões manuais Ganhou/Perdeu e sem
  cronômetro manual: análise geral (vitórias x derrotas, tempo
  médio/total, total de partidas e maiores ganhadores) e histórico
  de partidas.
- Ação "Iniciar partida" ao lado de editar no detalhe do jogo,
  abrindo o placar com jogo e presets pré-configurados.
- Avatares dinâmicos por estilo para as pessoas da mesa.

### Compartilhar resultado
- Reel a 30fps (156 frames), com paleta compartilhada no encoder
  GIF para manter todos os frames sem travar a exportação, e capa
  do jogo no compartilhamento.
- Compartilhamento nativo do sistema (Android/iOS) com nome de
  arquivo reconhecido por Instagram/TikTok/WhatsApp e correção do
  retorno na web.
- Correções de diálogos de fim de partida e de edição de sugestão
  (controller próprio, sem usar controller descartado na animação).

### pt-BR
Empate no objetivo com sorteio, expansões dos jogos, categorias personalizadas, presets de pontuação dos clássicos e personalizados, capa no compartilhamento, reel a 30fps e Coleção mais alinhada.

### en-US
Target ties with a drawn winner, game expansions, custom categories, scoring presets for classics and custom presets, game cover in sharing, 30fps reel and a tidier Collection.

### es-ES
Empate en el objetivo con sorteo, expansiones de juegos, categorías personalizadas, presets de puntuación de clásicos y personalizados, portada al compartir, reel a 30fps y Colección más alineada.

## 0.8.0

### Partidas: tempo, desistência, juiz e dificuldade
- Cronômetro por partida visível do início ao fim (placar, resultado e
  histórico), configurável no wizard em "Contar tempo da partida" e
  ligado por padrão; desligado, o tempo não é exibido nem gravado no
  histórico do jogo.
- Desistência de jogador durante a partida: os pontos já lançados são
  mantidos, ele sai das próximas rodadas e não concorre mais à
  vitória/colocação; aparece marcado como "Desistiu".
- Juiz de mesa opcional: campo no wizard e na edição da partida, sem
  entrar no placar; o nome vira um marcador na mesa, no histórico, no
  compartilhamento e na cópia de partida compartilhada.
- Novo campo `difficulty` (Dificuldade) na tabela de jogos, com padrão
  0 para todas as linhas atuais, deixando a base pronta para o
  mapeamento futuro (migração de schema v15).

### Jogos de amigos
- Categoria "De amigos" visível na Coleção (Todos · Lista de
  Desejos · De amigos com contador), sem esconder na folha de
  filtros: cadastrar jogo de amigo com o dono, filtrar por dono,
  dono no card/lista/detalhe e selo "Já joguei"/"Nunca joguei"
  derivado das partidas registradas. Fora da contagem da estante.

### Compartilhar partida (foto e vídeo)
- Ao encerrar uma partida, o botão "Compartilhar resultado" abre uma
  prévia 9:16 com a moldura do BoardPocket: foto/avatar do campeão,
  jogo e capa, pontuação, margem, rodadas e placar final (até 4
  posições, com times/grupos e empates).
- Modo Foto gera um PNG 1080x1920 pronto para Instagram; modo Vídeo
  anima a revelação do campeão em um reel vertical com contagem de
  pontos, confete e chamada final, exportado em MP4 (H.264) via
  MediaCodec no Android e AVAssetWriter no iOS, com fallback em GIF
  animado no desktop/web.
- A legenda localizada (en/pt/es) acompanha o compartilhamento e,
  quando o compartilhamento de arquivos não está disponível, o app
  copia a legenda como alternativa.
### Fidelidade ao mockup (correções da 0.7.1)
- Placar sem partida ativa não fica vazio: estado de boas-vindas
  com como funciona em 3 passos e atalhos para Pessoas, Coleção e
  Sorteador; nome do vencedor nas últimas partidas/histórico sem
  truncar, com pontos.
- Placar e Histórico fiéis ao mockup de referência: Placar com
  título grande e subtítulo, card da partida em andamento com capa,
  selo, rodada/alvo, jogadores, há quanto tempo e classificação com
  coroa do líder e pontos; Últimas partidas com Ver todas. Histórico
  com título grande, busca "Buscar partida ou jogo..." e cards com
  vencedor, coroa e pontos.
- Coleção abre com "Na mesa hoje" em destaque: sugestão de partida
  com capa e botão Jogar agora, e chips lado a lado de nunca
  jogados, empoeirados e "O que jogar agora?" com contadores.
- Cards da coleção mais compactos, sem vazio e sem cortar
  "0 partidas".
- Placar: Nova partida vira ação que abre o wizard (não mais
  embutido abaixo do histórico); Entrar/Histórico com tamanho
  uniforme; botão de adicionar pessoa com ícone visível.
- Navegação sem beco: filtros da Coleção (nunca jogados,
  empoeirados, "o que jogar agora?") filtram dentro da própria
  tela, com chips removíveis e Limpar/voltar restaurando a home;
  o voltar do sistema limpa o filtro antes de sair. No Placar,
  wizard, partida ativa, lançamento de rodada e resultado têm
  voltar claro para a home do Placar e para a Coleção.
- Placar como o mockup: partida em andamento em destaque com
  Retomar, resumo da mesa (partidas e mais vitórias) e últimas
  partidas. Cards da grade com altura compacta fixa e capa do
  hero sem esticar/borrar.
- Telas iguais ao mockup conceito: Coleção com saudação por
  horário e jogos na estante, hero de sugestão, cards com badge
  de contagem e grade compacta de 3 colunas; folha "O que jogar
  agora?" com stepper de jogadores, slider de tempo, cards de
  complexidade, toggles e contagem ao vivo; Lista de Desejos com
  chips Todos/Prioridade alta/Até R$ 200/Mais recentes, selo de
  prioridade, preço/loja reais e rodapé com o total da lista.

### Replay e análise da partida
- Replay animado rodada a rodada do placar final, com avatares dos
  jogadores se movendo no gráfico; controle único de replay ao
  terminar e sem reanimar sozinho ao voltar para a aba de análise.
- Replay também na página HTML compartilhada, com avatares no
  gráfico ao vivo.
- Estatísticas divididas em Geral e Por jogador, com fatia dos
  pontos, resumo por rodada e histórico do jogador.

### Compartilhar ao vivo
- Botão visível "Compartilhar ao vivo" (QR/link) na partida ativa
  para pessoas com ou sem o app acompanharem a pontuação; na web,
  o botão explica que o QR é gerado pelo app no mesmo Wi-Fi.

### Catálogo
- Migrations 0004–0006: Harmonies completo (1–4 jogadores,
  30–45 min), Trio novo no catálogo (3–6, 15 min, modos simples,
  picante e em times) e Jaipur completo (2 jogadores, regras
  pt/en) — disponíveis no update manual em Configurações →
  Catálogo.

### pt-BR
Coleção e Placar como o mockup, navegação sem beco, jogos de amigos com dono e já joguei, replay da partida, compartilhar resultado em foto/vídeo e ao vivo por QR, cronômetro, desistência e juiz de mesa.

### en-US
Collection and Scoreboard matching the mockup, no-dead-end navigation, friends' games with owner and played badge, match replay, share results as photo/video and live by QR, match timer, withdrawal and table judge.

### es-ES
Colección y Marcador como el diseño, navegación sin callejones, juegos de amigos con dueño y ya jugado, repetición de la partida, compartir resultado en foto/video y en vivo por QR, cronómetro, abandono y juez de mesa.

## 0.7.1

### O que jogar agora
- Filtros da Coleção ganham jogadores na mesa, tempo disponível,
  nunca jogados e adicionados recentemente, com contagem de
  resultados — também valem para jogos de amigos.
- Detalhe do jogo: ação de nova partida no topo da visão geral e
  complexidade/categoria junto de jogadores e tempo.
- Chips com alvo de toque maior e botão de adicionar mais alto.
- Filtros ganham complexidade (até 2/3/5) e "sem jogar há"
  1/3/6/12 meses; seção "Na mesa hoje" na Coleção com nunca
  jogados e empoeirados tocáveis, sem mudar a barra de abas.
- Coleção alterna grade/lista; capas maiores em telas largas.
- Lista de Desejos: prioridade alta/normal/baixa do usuário
  (schema v14), selo na lista e ordenação por prioridade.

### Partidas e jogos de amigos
- A lista de partidas (histórico e últimas) mostra a capa do jogo,
  com inicial ilustrada quando não há capa.
- Nova categoria "De amigos" na Coleção: cadastre jogos que não
  são seus (pelo catálogo ou manual, com o dono opcional), fora da
  contagem da estante e jogáveis no placar.
- Dá para excluir uma partida do histórico (com confirmação) e
  editar uma partida passada — jogo, data, jogadores e pontos por
  rodada — com histórico de edições (antes → depois, quando) e
  totais/vencedor recalculados.
- Catálogo: migration 0003 atualiza o Flip 7 (3 a 18 jogadores,
  regras completas com Congelar, Virar Três e Segunda Chance).

### pt-BR
O que jogar agora? Filtre por jogadores, tempo, complexidade e jogos empoeirados. Partidas com capa, jogos de amigos, edição com auditoria, grade/lista e prioridade na Lista de Desejos.

### en-US
What to play now? Filter by players, time, complexity and dusty games. Match covers, friends' games, editing with audit history, grid/list view and wishlist priority.

### es-ES
¿Qué jugar ahora? Filtra por jugadores, tiempo, complejidad y juegos olvidados. Portadas en partidas, juegos de amigos, edición con auditoría, cuadrícula/lista y prioridad en Deseos.

## 0.7.0

### Placar como aba e histórico de partidas
- Nova barra inferior: Coleção · Placar · Sorteador · Ajustes. A
  aba Ferramentas saiu; a Lista de Desejos virou categoria dentro
  da Coleção e o Sorteador continua como aba própria.
- A aba Placar abre com partida em andamento para retomar, entrar
  numa partida compartilhada, últimas partidas e nova partida.
- Histórico completo das partidas já ocorridas, com busca por jogo
  ou jogador e filtro de finalizadas/abandonadas.
- Dá para editar o jogo que representou uma partida passada:
  título livre ou vínculo com um jogo da coleção, refletindo no
  histórico, no ranking e nos perfis das pessoas.

### Placar sincronizado entre aparelhos
- Quem tem o app entra na partida compartilhada pelo QR code ou
  link (mesma rede local), escolhe quem é na partida e acompanha
  nativo ao vivo, com sugestão dos próprios pontos.
- O anfitrião escolhe o papel de cada convidado — espectador,
  pode sugerir ou co-editor — e pode revogar o acesso a qualquer
  momento. Co-editor lança rodadas direto, mas o aparelho do
  anfitrião valida, aplica e redistribui (fonte da verdade).
- Só o anfitrião encerra, abandona ou desfaz a partida: convidado
  e co-editor nunca decidem o final.
- Ao fim decidido pelo anfitrião, o convidado pode salvar uma
  cópia da partida no histórico dele, relacionando as pessoas
  com o cadastro do aparelho ou importando como novas.

### pt-BR
O Placar ganhou aba própria: retome a partida, veja o histórico completo e edite o jogo de cada partida. E quem tem o app agora entra na partida compartilhada, acompanha ao vivo, sugere pontos ou vira co-editor — só o anfitrião encerra.

### en-US
The Score Keeper got its own tab: resume matches, browse the full history and edit each match's game. And app owners can now join a shared match, follow live, suggest points or co-edit — only the host ends it.

### es-ES
El marcador tiene pestaña propia: retoma la partida, mira el historial completo y edita el juego de cada partida. Y quien tiene la app entra en la partida compartida, sigue en vivo, sugiere puntos o coedita: solo el anfitrión la cierra.

## 0.6.4

### Placar compartilhado
- Gráfico de evolução no HTML compartilhado: a mesma curva
  acumulada por rodada do app, desenhada em SVG puro na página
  (sem biblioteca externa), com legenda, linha da meta e
  atualização ao vivo junto com o placar. Em partidas com grupos,
  uma linha por grupo, somando os membros.
- Avatar de cada jogador no compartilhado: foto, emoji ou ícone
  aparecem no placar, na legenda do gráfico e no histórico de
  rodadas. A foto é servida pelo próprio aparelho numa rota
  protegida pelo token do link — nenhum caminho de arquivo é
  exposto.
- Sugestão de pontos pelo link: cada convidado escolhe quem é,
  digita os pontos da rodada atual e envia. A sugestão cai numa
  fila no app do anfitrião para aprovar, editar ou recusar — nunca
  entra direto no placar. Aprovada, ela preenche o lançamento da
  rodada (inclusive em pontuação por categorias/cartas) e continua
  editável antes de lançar. Uma sugestão por jogador por rodada
  (reenviar substitui), com validação de valor e limite de envios.

### pt-BR
Placar compartilhado mais completo: gráfico de evolução ao vivo, foto/emoji/ícone de cada jogador e sugestão de pontos pelo link — cada um envia os seus e o anfitrião aprova, edita ou recusa no app antes de contar.

### en-US
A richer shared scoreboard: live evolution chart, each player's photo/emoji/icon, and point suggestions from the link — everyone sends their own and the host approves, edits or rejects them in the app before they count.

### es-ES
Marcador compartido más completo: gráfico de evolución en vivo, foto/emoji/icono de cada jugador y sugerencia de puntos desde el enlace: cada uno envía los suyos y el anfitrión los aprueba, edita o rechaza en la app antes de que cuenten.

## 0.6.3

### Placar
- Cards de desempenho por jogador uniformes: métricas em mini-cards
  no padrão do resumo da partida, em grade de 2 colunas (3 em telas
  largas), com tiles da mesma linha exatamente na mesma altura e
  valores alinhados entre os cards.
- Fim do texto cortando com "...": rótulos e valores ganham a largura
  inteira do mini-card e podem quebrar em duas linhas, sem truncar
  nomes nem detalhes como "+50 · Rodada 2".
- Sparkline de rodadas proporcional, com largura fixa, sem virar um
  bloco gigante quando há poucas rodadas.
- Botões da partida num padrão só: "Lançar rodada" primário de
  largura total; "Desfazer rodada" e "Encerrar partida" outlined de
  mesmo tamanho lado a lado; "Abandonar partida" como botão outlined
  em cor de erro, todos com ícone, fundo sólido e a mesma altura.

### pt-BR
Placar mais legível: cards de desempenho uniformes e alinhados, sem texto cortando com "...", sparkline proporcional e botões da partida num padrão só, com ícones e tamanhos consistentes.

### en-US
A more readable score screen: uniform, aligned performance cards, no more text truncated with "...", a proportional round sparkline and match action buttons in one consistent style, with icons and matching sizes.

### es-ES
Marcador más legible: tarjetas de rendimiento uniformes y alineadas, sin texto cortado con "...", sparkline de rondas proporcional y botones de la partida en un solo estilo, con iconos y tamaños consistentes.

## 0.6.2

### Placar
- Confirmação da leitura de cartas em tela cheia: foto, cartas
  identificadas editáveis (tipo, valor, remover e adicionar cartas
  manualmente, inclusive -2 e ÷2), presets e fórmula personalizada,
  cálculo rápido com +, −, × e ÷, arredondamento e prévia dos pontos.
- OCR corrigido para a carta -2 (inclusive depois de outra carta e
  quando o sinal é perdido, recuperado pela frase da carta) e para a
  carta de divisão ÷2 lida como +2, 12 ou por extenso.
- Times/grupos na partida: configure grupos no wizard (adicionar,
  remover e distribuir jogadores). A rodada mostra os campos agrupados
  com subtotal ao vivo; placar, colocações, vencedores, encerramento,
  compartilhamento ao vivo, perfis e revanche somam os membros do grupo.
- Pontuação personalizada genérica: crie itens com nome e pontos por
  unidade (positivos ou negativos), edite ou remova itens e veja o
  total em tempo real. Inclui modelos prontos para Ticket to Ride e
  Carcassonne; configuração persistida no banco (migração v12) e backup.
- Coroas de 1º, 2º e 3º lugar na classificação e nos cards de análise.
- Análise da partida mais completa: leitura do jogo com liderança,
  trocas de liderança, viradas, jogador mais quente, projeção para a
  meta, tendência, consistência, rodadas zeradas, pior rodada, fatia
  dos pontos e rodadas restantes.
- Cobertura de testes ampliada para mais de 93%, cobrindo grupos,
  pontuação personalizada, OCR, catálogo/download, backup, busca de
  capas, compartilhamento ao vivo e onboarding.

### pt-BR
Confirmação de leitura de cartas em tela cheia com foto, cartas editáveis e cálculo rápido; OCR corrigido para -2 e ÷2. Times/grupos no wizard e na rodada, com ranking por grupo. Pontuação personalizada por categorias com modelos Ticket to Ride e Carcassonne. Coroas no top 3, análise da partida mais completa e testes com cobertura acima de 93%.

### en-US
Full-screen card scan confirmation with photo, editable cards and quick math; OCR fixes for -2 and ÷2. Teams/groups in the wizard and round entry with group ranking. Custom category scoring with Ticket to Ride and Carcassonne templates. Top-3 crowns, richer match analysis and test coverage above 93%.

### es-ES
Confirmación de lectura de cartas a pantalla completa con foto, cartas editables y cálculo rápido; OCR corregido para -2 y ÷2. Equipos/grupos en el asistente y la ronda, con ranking por grupo. Puntuación personalizada por categorías con plantillas de Ticket to Ride y Carcassonne. Coronas del top 3, análisis más completo y cobertura de pruebas superior al 93%.

## 0.6.1

### Placar
- Leitura de cartas por foto reconhece modificadores negativos
  (-2..-10), cartas viradas de cabeça para baixo, o Treze Sortudo
  e a carta de divisão (÷2), sem contar o mesmo número nos dois
  cantos duas vezes.
- Operadores de carta aceitam valores arbitrários (+N, -N, ×N, ÷N
  até 100), mantendo o limite de uma carta de multiplicação e uma
  de divisão para evitar duplicidade do OCR.
- A confirmação carta a carta ganhou fórmula personalizada
  (parênteses, precedência, sinais e arredondamento para cima ou
  para baixo), com prévia do resultado antes de aplicar; opções de
  fórmula idênticas são colapsadas.
- Avatares das pessoas aparecem no placar, na classificação e nos
  cards de rodada.
- Compartilhamento ao vivo pela mesma rede Wi-Fi/hotspot: QR Code
  e link abrem uma página somente leitura no navegador, sem app nem
  conta, atualizada em tempo real com classificação, última rodada,
  histórico, meta e vencedor.
- A análise por rodada ganhou a aba Estatísticas, com visão da
  partida (melhor rodada, margem final, liderança, sequência e
  média) e métricas por jogador (média por rodada, melhor rodada,
  rodadas vencidas, desvio padrão, liderança e sequência). O gráfico
  ganhou tooltip com os pontos da rodada e linha da meta.

### pt-BR
Correções no OCR (modificadores negativos, cartas invertidas, Treze Sortudo e ÷2), fórmulas editáveis com operadores livres, avatares no placar, compartilhamento ao vivo pelo Wi-Fi com QR Code e aba de estatísticas na análise por rodada.

### en-US
OCR fixes (negative modifiers, upside-down cards, Lucky 13 and ÷2), editable formulas with free operators, avatars on score screens, live score sharing over Wi-Fi with a QR code, and a statistics tab in round analysis.

### es-ES
Correcciones de OCR (modificadores negativos, cartas invertidas, Trece de la Suerte y ÷2), fórmulas editables con operadores libres, avatares en el marcador, compartir en vivo por Wi-Fi con código QR y pestaña de estadísticas en el análisis por ronda.

## 0.6.0

### Placar e pessoas
- Nova partida em wizard de 3 passos: quem joga, qual jogo e como
  ganha, conferir e começar. No passo de jogadores dá para
  adicionar, editar, remover do cadastro (o histórico fica) e ver
  o perfil de cada pessoa.
- Gestão de pessoas em Ajustes, com perfil mostrando partidas,
  vitórias, aproveitamento, pódios, recorde, média, sequência,
  desempenho por jogo e histórico das partidas.
- Foto/ícone no cadastro de pessoas (ícone aleatório Robohash,
  foto da galeria ou câmera), exibido no cadastro, perfil e
  placar; avatar persiste no banco e viaja no backup.
- Reconhecimento de cartas por foto com Google ML Kit
  (Android/iOS): a foto é lida no aparelho, as cartas são
  mapeadas (números de 0 a 100, +2..+10, ×2 e bônus de Flip 7) e
  o app sugere os pontos antes de aplicar na rodada, com
  confirmação editável carta a carta. No placar comum a leitura
  soma os números sem aplicar regras do Flip 7.
- Regra de pontuação vem do jogo cadastrado no catálogo: Catan
  entra com categorias e meta 10; regra de cartas estilo Flip 7
  soma automaticamente cartas de número, modificadores (+N, x2)
  e bônus de Flip 7 (+15). As regras seguem disponíveis mesmo
  sem preset do jogo, e ajustes manuais no wizard não são
  apagados ao voltar/avançar.

### Catálogo
- Catálogo híbrido: o APK embute só o índice leve de busca; a
  base completa (descrição + regras de 3.653 jogos, ~5,4 MB)
  vira um download único e opcional, oferecido no tutorial de
  primeira abertura, em convites contextuais e em Configurações
  → Catálogo (com estado da base e opção de apagar). Quem
  atualiza recebe um aviso único; busca e capas seguem offline
  sem baixar nada. Funciona offline; a base completa de regras
  é um download opcional único.
- Atualizações do catálogo por migrations, sempre manuais:
  Configurações → Catálogo mostra a prévia (jogos novos,
  corrigidos e removidos) antes de baixar, e nada é baixado ou
  aplicado em segundo plano sem o usuário confirmar. Jogos
  novos e correções chegam sem precisar atualizar o app; apagar
  um jogo do catálogo nunca apaga da coleção.
- Flip 7 cadastrado na base (com apelidos Flipper7/Flip7).
- Download da base mais resiliente: timeout longo o bastante
  para redes lentas/web, erro de conexão só quando é conexão
  mesmo e espelho CDN (jsDelivr) quando o GitHub Raw não
  responde, inclusive na verificação de atualização.

### Navegação
- Aba Ferramentas reúne Placar e Lista de Desejos; o Sorteador
  fica só com jogos/dados/sorteios e o gerenciamento de pessoas
  foi para Ajustes.

### Correções
- OCR não conta mais a mesma carta duas vezes pelo número nos
  dois cantos; progresso do download da base não passa de 100%
  ao trocar de espelho; validação das cartas digitadas
  manualmente no placar.
- Build Android release (R8) corrigido com o ML Kit de leitura
  de cartas. No iOS, a versão mínima passa a ser o iOS 15.

### pt-BR
Placar em wizard de 3 passos, gestão de pessoas com perfil e histórico, avatares e leitura de cartas por foto no aparelho. Regras por jogo: Catan e cartas estilo Flip 7. Catálogo mais leve: busca offline no app e base completa de 3.653 jogos como download opcional, com atualizações manuais em Configurações, sem baixar nada em segundo plano.

### en-US
Score keeper in a 3-step wizard, people management with profiles and history, avatars and on-device card reading from a photo. Per-game rules: Catan and Flip 7-style cards. Lighter catalog: offline search in the app and the full 3,653-game base as an optional download, with manual updates in Settings and nothing downloaded in the background.

### es-ES
Marcador en asistente de 3 pasos, gestión de personas con perfil e historial, avatares y lectura de cartas por foto en el dispositivo. Reglas por juego: Catan y cartas estilo Flip 7. Catálogo más ligero: búsqueda sin conexión en la app y base completa de 3.653 juegos como descarga opcional, con actualizaciones manuales en Ajustes y nada en segundo plano.

## 0.5.0

### Score Keeper
- Placar por rodadas com jogadores, meta, desfazer rodada,
  encerrar ou continuar para o 2º lugar, revanche e partida
  salva no histórico de jogos jogados.
- Análise rodada a rodada com curva de pontuação acumulada.
- Regras de pontuação por jogo: padrão, menor pontuação vence e
  Catan (aldeias, cidades, cartas de Ponto, maior estrada e maior
  exército).
- Jogos fora da coleção podem ser sugeridos pelo nome durante a
  partida, ficam fora do grid da coleção e podem ser adicionados
  à coleção pelo detalhe do jogo.

### Ranking
- Análise ampliada com desempenho, partidas neutras, sequência
  atual e melhor sequência de vitórias, tempo jogado, melhor jogo
  por taxa de vitórias, categorias mais jogadas, atividade dos
  últimos 14 dias e destaques.
- Layout responsivo em telas estreitas, inclusive com texto
  ampliado.

### pt-BR
Placar reformulado: partidas por rodada, meta, desfazer, revanche, análise da pontuação por rodada e regras por jogo (pontos padrão, menor pontuação vence e Catan). Jogos fora da coleção podem ser registrados e adicionados depois. O ranking ganhou análise completa com desempenho, partidas neutras, sequências, tempo jogado, categorias, atividade de 14 dias e destaques.

### en-US
Rebuilt score keeper: round-by-round matches, targets, undo, rematch, score analysis and per-game rules (standard, lowest wins and Catan). Games outside your collection can be tracked and added later. The ranking now has richer analytics: performance, neutral plays, streaks, play time, categories, 14-day activity and highlights.

### es-ES
Marcador renovado: partidas por rondas, metas, deshacer, revancha, análisis de puntuación y reglas por juego (estándar, menor puntuación gana y Catan). Los juegos fuera de la colección se pueden registrar y añadir después. El ranking ahora incluye rendimiento, partidas neutrales, rachas, tiempo jugado, categorías, actividad de 14 días y destacados.

## 0.4.1

### Web
- Cabeçalho do detalhe do jogo opaco ao rolar: os botões de
  voltar, editar e excluir não mostram mais o conteúdo vazando
  atrás deles.
- Layout responsivo em telas largas: o conteúdo abre até 960dp a
  partir de 840dp de largura e 1280dp a partir de 1280dp, a grade
  da coleção ganha mais colunas e a barra de abas fica agrupada no
  centro, em vez de uma coluna estreita de celular no meio da
  tela. No celular, nada muda.
- Aba Tutorial carrega os vídeos na web: como o YouTube bloqueia
  a leitura direta no navegador (CORS), a busca na web passa por
  instâncias públicas do Invidious, sem chave de API; no app,
  continua direto no YouTube. Política de privacidade atualizada
  nos 3 idiomas.

### Desktop
- Suporte a builds para Linux, macOS e Windows (`make
  build-linux`, `make build-macos` e `make build-windows`, com os
  caminhos dos artefatos no README).
- Banco SQLite funcionando no desktop Linux/Windows, gravado no
  diretório de suporte do app em vez de depender da pasta de
  execução.

### Interno
- CI: job iOS opcional (falha visível, mas não bloqueia) e
  permissões do GitHub Actions restritas a leitura, resolvendo os
  alertas do CodeQL.

### pt-BR
Correções na web: cabeçalho do detalhe do jogo sem transparência ao rolar, layout que aproveita telas largas com mais colunas na coleção e aba Tutorial carregando os vídeos no navegador. Também chega o suporte a desktop (Linux, macOS e Windows), com banco local funcionando. Obrigado por jogar com o BoardPocket!

### en-US
Web fixes: the game detail header is now opaque when scrolling, the layout uses wide screens with more collection columns, and the Tutorial tab loads videos in the browser. Desktop support also arrives (Linux, macOS and Windows) with a working local database. Thanks for playing with BoardPocket!

### es-ES
Correcciones en la web: el encabezado del detalle del juego ya no es transparente al desplazar, el diseño aprovecha pantallas anchas con más columnas en la colección y la pestaña Tutorial carga los vídeos en el navegador. También llega el soporte de escritorio (Linux, macOS y Windows), con base de datos local funcionando. ¡Gracias por jugar con BoardPocket!

## 0.4.0

### Interno
- Flutter 3.50.4 / Dart 3.14.4, dependências diretas atualizadas e
  migração de imports para `material_ui` / `cupertino_ui`.
- Android modernizado: Gradle 9.5, AGP 9.3.1, Kotlin 2.4.20 e
  compilação com o template atual (minSdk 24, compile/target SDK 36).
- Build release com R8 ativado (`isMinifyEnabled` + `isShrinkResources`)
  para a otimização de DEX/obfuscação exigida pelo Google Play, com
  `-dontwarn` para o Play Core opcional.
- Bibliotecas nativas alinhadas para páginas de 16 KB (NDK 28.2 e
  DataStore 1.2.1), corrigindo o alerta de compatibilidade do Play.

### Rolador de dados
- Dados 3D realistas (d4, d6, d8, d10, d12, d20 e d100) com
  perspective, iluminação, pipas no d6 e números nas faces.
- No celular (Android/iPhone), balance o aparelho para agitar os
  dados; ao parar, eles rolam e revelam o resultado.

### Correções
- Busca no catálogo mantém o teclado aberto no Android ao digitar.

### pt-BR
Dados 3D realistas no rolador, gesto de balançar o celular para agitar e rolar os dados e atualização para Flutter 3.50.4 com dependências e toolchain Android modernizados.

### en-US
Realistic 3D dice in the roller, plus shake-to-tumble and release-to-roll on phones, and an upgrade to Flutter 3.50.4 with updated dependencies and Android toolchain.

### es-ES
Dados 3D realistas en el lanzador, gesto de agitar el teléfono para mezclar y lanzar los dados y actualización a Flutter 3.50.4 con dependencias y toolchain de Android modernizados.

## 0.3.1

### Coleção e partidas
- Compartilhar coleção corrigido: as capas não somem mais da imagem
  e o cartão saiu sem o rodapé "organizado com BoardPocket".
- Seletor de dedos destaca o ganhador, sem cores repetidas
  confundindo quem venceu.
- Nome de usuário editável em Ajustes (também vai no backup).

### Wishlist
- Preço atual, preço-alvo, histórico e alerta quando o preço
  atinge o alvo.
- Cabeçalho sem estouro com fonte ampliada (2,0×).

### Visual e correções
- Ícone novo com o meeple do logo.
- Splash respeita o tema escuro salvo, sem flash claro.
- Formulário de edição sem corte em telas estreitas (320dp).
- Alvos de toque de 48dp, ripple visível e correções de textos
  em português e espanhol; datas padronizadas.
- Erros de Coleção/Wishlist com opção de tentar de novo, sem
  expor mensagem técnica crua.

### Confiabilidade
- Backup e importação validados e atômicos, com confirmação;
  partidas gravadas em transação.
- Capas guardadas em local durável; exportação web por bytes.
- Tela de erro com retry na inicialização e rota 404.

### Interno
- Plano de auditoria P0–P3 completo: analyze de 95 para 0 issues,
  1340 testes, cobertura ~93,8%.
- CI único (ci.yml) e release com notas da Play por idioma.

### pt-BR
Coleção compartilhada com capas corrigidas e sem rodapé, seletor de dedos destacando o ganhador, wishlist com preço atual/alvo, histórico e alerta, nome editável em Ajustes e ícone novo. Backup e importação mais seguros, splash no tema escuro, textos pt/es corrigidos e telas estreitas sem corte. Grande rodada de confiabilidade (auditoria P0–P3 completa).

### en-US
Fixed collection sharing (covers no longer vanish, footer removed), finger picker now highlights the winner, wishlist with current/target price, history and alerts, editable username in Settings and a new icon. Safer backup/import, dark-theme splash, fixed pt/es texts and no clipping on narrow screens. Major reliability pass (full P0–P3 audit).

### es-ES
Compartir colección corregido (las portadas ya no desaparecen, sin pie), selector de dedos que destaca al ganador, wishlist con precio actual/objetivo, historial y alerta, nombre editable en Ajustes e icono nuevo. Copia e importación más seguras, splash en tema oscuro, textos pt/es corregidos y sin cortes en pantallas estrechas. Gran ronda de fiabilidad (auditoría P0–P3 completa).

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
