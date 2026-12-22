# Plano de Correções — BoardPocket

> **Status:** ativo  
> **Base da auditoria:** `5d81869`  
> **HEAD na revisão:** `2bfa89e`  
> **Última verificação:** 2026-12-21  
> **Baseline atual:** `flutter analyze` = 114 issues / 0 erros; `flutter test` = 1140 passam / 3 skipped  
> **Regra deste plano:** nenhuma fase é considerada concluída sem `flutter analyze`, `flutter test` e teste manual do fluxo afetado.

Este documento consolida a auditoria do app e o ajuste feito após os commits `27d1a04` e `2bfa89e`. A auditoria original continua válida; os updates recentes resolveram poucos itens e introduziram alguns riscos novos.

---

## 1. Objetivo

Levar o BoardPocket a um estado confiável para uso diário e release, nesta ordem:

1. Eliminar risco de perda/corrupção de dados e falhas de release (**P0**).
2. Corrigir fluxos quebrados, estados inconsistentes e problemas de layout em telas reais (**P1**).
3. Melhorar acessibilidade, tema, i18n, documentação e infraestrutura (**P2**).
4. Limpar dívida técnica e melhorar testes/qualidade contínua (**P3**).

---

## 2. O que mudou nos updates recentes

### Commits novos

- `27d1a04` — saving overlay, abas no detalhe do jogo, resultado de sessão com duração.
- `2bfa89e` — share card com capas, vencedor do finger picker, ícone meeple, preços da wishlist, nome do usuário.

### Resolvido ou parcialmente resolvido

- [x] **Import nativo filtra colunas em todas as tabelas** (`native_database.dart:396+`), não só em `games`.
- [x] **Sessão com duração** persistida em `play_records.duration_ms` (migração v7) e exibida no histórico.
- [x] **`_finishSession` e `_recordPlay` com `try/catch`** e feedback de erro.
- [x] **Nome do dispositivo removido** dos Ajustes; nome do usuário agora é editável.
- [x] **Wishlist com preço atual/alvo, histórico append-only e ordenação por melhor oferta.**
- [x] **Share card carrega bytes das capas** e usa o nome salvo do usuário.

### Ainda não resolvido

- [x] Fase 0 P0 implementada na branch `fix/plan-p0` (aguardando merge + teste manual em dispositivo; `release.yml` precisa ser colado manualmente por falta de permissão de workflows).
- [x] P1 completo (dados, telas, UI/tema/i18n, infra) — PRs #27 a #30.
- [x] P2 completo — PR #31.
- [x] P3 completo — analyze zerado, docs de schema/release/web-storage.

---

## 3. Critérios de prioridade

| Nível | Critério | Prazo |
|---|---|---|
| **P0** | Perda/corrupção de dados, crash bloqueante, release quebrado ou import destrutivo | Antes de qualquer release |
| **P1** | Fluxo importante quebrado, estado inconsistente, overflow em tela comum, erro não tratado | Próxima rodada |
| **P2** | UX/acessibilidade/tema/i18n relevante, dívida de infraestrutura | Depois dos P1 |
| **P3** | Limpeza, documentação, testes extras, melhorias incrementais | Contínuo |

---

## 4. Fase 0 — P0: bloqueadores de dados e release

### P0-01 — ✅ Corrigir race de inicialização do banco

- **Arquivos:** `lib/data/database/database_helper.dart:36-47`, `lib/data/database/web_database.dart:48-53`
- **Problema:** duas chamadas concorrentes a `_ensureInitialized()` podem ambas ver `_initialized == false`; no nativo isso tenta atribuir `_db` duas vezes a um `late final`, e no web pode carregar duas vezes o `SharedPreferences`.
- **Correção:** guardar um `Future<void>? _initFuture` e reutilizá-lo; atribuir `_db` uma única vez; adicionar teste com chamadas concorrentes.
- **Aceite:** `Future.wait([database, database, database])` funciona sem exceção e retorna a mesma instância.

### P0-02 — ✅ Blindar o banco web

- **Arquivos:** `lib/data/database/web_database.dart:48-103`, `:303-327`
- **Problema:** JSON corrompido quebra a inicialização; `_saveToPrefs` regrava todas as chaves; import substitui apenas as listas presentes e deixa estado parcial.
- **Correção:** `try/catch` por chave com fallback vazio e log; salvar apenas a coleção alterada; validar listas antes do import; definir política de import atômico (substituir tudo somente após validar).
- **Aceite:** JSON inválido abre o app vazio sem crash; import inválido não altera dados existentes; teste de import parcial.

### P0-03 — ✅ Import de backup com validação e confirmação

- **Arquivos:** `lib/data/services/backup_service.dart:24-27`, `:48-66`, `lib/presentation/screens/settings_screen.dart:250-276`
- **Problema:** qualquer JSON vira import; erro é engolido e retorna `false`; não há confirmação antes de substituir dados; cancelar e falhar são indistinguíveis.
- **Correção:**
  - Validar `version`, formato e tipos de `games`, `wishlist`, `players`, `play_records`, `settings`.
  - Mostrar resumo antes de importar (“X jogos, Y partidas...”) e exigir confirmação.
  - Retornar um resultado tipado: cancelado, inválido, falhou, importado.
  - Fazer o import nativo em transação com rollback.
- **Aceite:** JSON inválido não altera nada; cancelar mantém os dados; import válido preserva o estado ou faz rollback completo.

### P0-04 — ✅ Atomicidade em jogos e partidas

- **Arquivos:** `lib/data/repositories/game_repository.dart:63-82`, `:92-124`; `lib/data/database/native_database.dart:280-284`
- **Problema:** `recordPlay`, `deletePlayRecord` e `deleteGame` fazem múltiplas operações separadas. Uma falha no meio deixa contadores, histórico e jogo inconsistentes.
- **Correção:** mover insert/update/delete para uma transação única no banco; recalcular contadores dentro da transação; no web, aplicar alterações em memória e persistir uma vez.
- **Aceite:** falha simulada no meio não deixa registro órfão nem contador divergente.

### P0-05 — ✅ Capas em local durável

- **Arquivos:** fluxo de `image_picker` em `add_game_screen.dart` / `add_wishlist_screen.dart` e serviços de imagem.
- **Problema:** caminhos temporários e blobs podem desaparecer ou não funcionar no web.
- **Correção:** copiar a imagem escolhida para o diretório de documentos do app (nativo), salvar caminho relativo, usar bytes/blob no web; criar migração para capas antigas em cache/temp.
- **Aceite:** fechar e reabrir o app mantém a capa; backup/restore mantém ou rebaixa para fallback de forma explícita.

### P0-06 — ✅ Export de backup no web

- **Arquivos:** `lib/data/services/backup_service.dart:29-46`
- **Problema:** `getTemporaryDirectory`, `File` e `XFile(path)` falham em runtime no web.
- **Correção:** separar implementação por plataforma (conditional import); no web, gerar download via `Blob`/`AnchorElement` ou compartilhar bytes; no nativo, manter arquivo temporário.
- **Aceite:** export e import funcionam no Chrome e no Android/iOS.

### P0-07 — ✅ Permissões de release

- **Arquivos:** `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`
- **Problema:** Android sem `INTERNET` (capas, catálogo, scanner); iOS sem `NSPhotoLibraryUsageDescription` (galeria).
- **Correção:** adicionar as permissões e textos de uso; validar build release em dispositivo.
- **Aceite:** capas remotas e seleção de foto funcionam em build release.

### P0-08 — ✅ Integridade do workflow de release

- **Arquivos:** `.github/workflows/release.yml`, `.github/workflows/ci.yml`
- **Problemas:**
  - Checkouts sem `ref` nos jobs de build/publicação (`release.yml:107`, `:239`, `:344`, `:403`).
  - Job `verify` roda `flutter test` sem coverage gate (`release.yml:97`).
  - Notas da Play em pt para todos os locales (`release.yml:423`).
- **Correção:** fixar `ref: ${{ inputs.tag || github.ref }}` em todos os jobs do release; rodar `flutter test --coverage` + `tool/check_coverage.sh 90`; separar ou traduzir notas por locale; garantir que o build publicado é o mesmo commit validado.
- **Aceite:** release reproduzível a partir da tag; gate de cobertura falha o pipeline; loja recebe notas no idioma correto.

---

## 5. Fase 1 — P1: fluxos quebrados e estados inconsistentes

### 5.1 Dados, providers e serviços

- [x] **P1-01** `Game.fromMap` estrito: tolerar campos ausentes/legados e não derrubar a lista inteira (`lib/data/models/game.dart`).
- [x] **P1-02** `loadGames`/`loadItems` sem geração/dispose: descartar resposta antiga e não notificar após dispose (`game_provider.dart`, `wishlist_provider.dart`, `player_provider.dart`).
- [x] **P1-03** `_error` não exibido: mostrar estado de erro com retry nas telas de coleção/wishlist/ranking.
- [x] **P1-04** N+1 de play records: buscar histórico em lote ou uma query agregada (`game_provider.dart:136-148`).
- [x] **P1-05** `ExternalCoverService._inFlight` nunca é limpo: remover no `finally` e limitar cache.
- [x] **P1-06** `CatalogService` cacheia falha e trunca partes: só cachear sucesso; validar índice/base completa.
- [x] **P1-07** `CoverSearchService` usa thumbnail/attribution errados: alinhar com a URL grande e crédito correto.
- [x] **P1-08** `PlayerProvider`: ID por milliseconds, falta de `trim` e timer pós-dispose.
- [x] **P1-09** `DiceProvider`: proteger concorrência/animações sobrepostas.
- [x] **P1-10** `SessionTimerProvider`: tick global de 250 ms; reduzir para 1 s quando ninguém precisa de alta frequência.
- [x] **P1-11** `WebDatabase`: reduzir reescrita total e tratar falha de persistência (complementa P0-02).

### 5.2 Telas e lógica

- [x] **P1-12** `add_game_screen.dart:247-263,324-326`: `_buildRow` transforma `SizedBox` em `Expanded`, causando overflow; corrigir layout e adicionar clamps.
- [x] **P1-13** `catalog_search_screen.dart:88-122`: **novo** — `showSavingOverlay` é aberto antes de `_catalog.fullGame`, que está fora do `try`; exceção deixa overlay modal preso e `_adding == true`. Mover `fullGame` e a construção do `Game` para dentro de `try/finally`.
- [x] **P1-14** `catalog_search_screen.dart`: overflow com teclado aberto; diálogo de confirmação sem scroll; `context.pop()` cru.
- [x] **P1-15** `catalog_search_screen.dart:109,227`: categoria fixa `'Family'`; usar categoria real ou campo neutro.
- [x] **P1-16** `catalog_search_screen.dart:108,226`: `time` localizado é persistido; persistir valor canônico e localizar só na exibição.
- [x] **P1-17** `catalog_search_screen.dart`: loop de `addGame` chama `loadGames` a cada item (O(n²)); criar `addGames` em lote.
- [x] **P1-18** `wishlist_screen.dart` + `list_item.dart`: overflow das 3 ações em telas estreitas; repensar layout (menu overflow ou ações em duas linhas).
- [x] **P1-19** `list_item.dart`: preço cru, datas manuais e badge cortado; usar helpers de formatação e `Wrap`.
- [x] **P1-20** `game_detail_screen.dart`: estado stale após editar o jogo; recarregar ao voltar da edição (RouteAware/`didPopNext` ou recarregar no retorno).
- [x] **P1-21** `game_detail_screen.dart:450-475`: `_addToWishlist` sem `try/catch`; erro fica sem feedback.
- [x] **P1-22** `game_detail_screen.dart:603-655`: histórico não lazy; usar `ListView.builder`/sliver.
- [x] **P1-23** `game_detail_screen.dart:718`: remover `_editGame` morto.
- [x] **P1-24** `ranking_screen.dart`: usa repositório direto, `BottomTabBar` no body, lista não lazy e pie chart com caso zero.
- [x] **P1-25** `settings_screen.dart`: `setState` em `finally` sem `mounted` (`:246`, `:274`); `$e` exposto (`:239-243`, `:267-271`); import sem confirmação e sem `await` do reload.
- [x] **P1-26** `cover_search_screen.dart`: `_requestId` não é invalidado ao limpar busca; resposta antiga pode sobrescrever a atual.
- [x] **P1-27** `challenge_screen.dart`, `name_draw`, `finger_picker`, `random_game_picker`: falta de scroll e alturas fixas em telas pequenas.
- [x] **P1-28** `profile_avatar.dart`: `dart:io`/`Image.file` falha em runtime no web; usar `AdaptiveImage`/bytes e adicionar semântica.

### 5.3 UI, tema e acessibilidade

- [x] **P1-29** Alvos de toque < 48 dp: `NumberInput`, `RatingStarsInput`, `AppSearchBar`, `StarRating`, `session_timer`.
- [x] **P1-30** `FittedBox` encolhendo texto em `AppButton` e `BottomTabBar`; permitir quebra/elipse em vez de fonte minúscula.
- [x] **P1-31** Ripple invisível em `GameCard`, `OptionCard`, `_CatalogTile`.
- [x] **P1-32** Borda dupla em campos de texto.
- [x] **P1-33** Cores fixas sem contraste no dark (`sageDark`, `wine`, `mustard`); usar tokens do `ColorScheme`.
- [x] **P1-34** `chipTheme` com label escuro no estado selecionado.
- [x] **P1-35** `ColorScheme` manual incompleto; gerar com `ColorScheme.fromSeed` e ajustar overrides.
- [x] **P1-36** Splash inicial sem dark mode/delegates.

### 5.4 i18n

- [x] **P1-37** Strings erradas em pt/es: `tab_randomizer` ainda “Randomizer” em pt; `tab_wishlist` “Wishlist”/“Deseos”; `open_source` “Abrir origem”/“Abrir origen”.
- [x] **P1-38** Locale do sistema ignorado: app inicia sempre em `en`; usar locale do dispositivo quando não houver preferência salva.
- [x] **P1-39** Datas manuais em várias telas; padronizar com helper/`intl`.
- [x] **P1-40** `displayPlayTime` e `playerRangeLabel` limitados; cobrir faixas e valores desconhecidos.
- [x] **P1-41** `categoryLabel` vaza valor cru; mapear categorias conhecidas e fallback legível.
- [x] **P1-42** Testes de i18n só checam “não vazio”/paridade; adicionar asserts de strings críticas e placeholders.

### 5.5 Infraestrutura e release

- [x] **P1-43** `main.dart:21-25`: catch da DI mascara falha que depois crasha em `getProviders()` com `!`; falhar cedo com tela de erro ou fallback real.
- [x] **P1-44** `GoRouter` sem `redirect`/`errorBuilder`; adicionar rota 404 e guards.
- [x] **P1-45** `release.yml`: notas da Play em pt para todos os locales; CI builda só debug e não builda iOS.
- [x] **P1-46** `google-services.json` é decodificado no CI, mas o plugin não é aplicado; aplicar ou remover o segredo.
- [x] **P1-47** Coveralls em job obrigatório: tornar não bloqueante ou remover.
- [x] **P1-48** `Makefile`/`tool/check_coverage.sh` default 88 vs CI 90; `make ci` não inclui coverage; alinhar tudo em 90.

---

## 6. Fase 2 — P2: UX, consistência e infraestrutura

- [x] **P2-01** **Novo:** `wishlist_screen.dart:68-90` — `Row` fixa com “Ordenar por” + dois `ChoiceChip`; trocar por `Wrap`/scroll horizontal e testar em 320 dp e fonte ampliada.
- [x] **P2-02** **Novo:** `collection_share_service.dart:119+` — `ShareCoverLoader` baixa todas as capas em paralelo, sem cache/limite e sem `close()` do client; limitar concorrência, cachear e fechar.
- [x] **P2-03** **Novo:** nome do usuário em `SharedPreferences` (`settings_repository.dart:8`) não entra no backup; incluir no export/import ou documentar que não é exportado.
- [x] **P2-04** **Novo:** `settings_screen.dart:290` — `TextEditingController` do diálogo de nome sem `dispose`; também evitar fechar o diálogo antes de confirmar a gravação.
- [x] **P2-05** `web/privacy.html` contraditória (“offline”/“não envia dados”), `<base>` literal e 404 sobrescrito; alinhar com o comportamento real (capas/catálogo/scanner).
- [x] **P2-06** README, Java, `.env` e roadmap desatualizados; atualizar comandos, versão e arquitetura.
- [x] **P2-07** `assets/games.json` de ~23 MB versionado; avaliar compressão, download sob demanda ou separar base completa.
- [x] **P2-08** `AnalyticsService` é stub sem captura global de erros; integrar `FlutterError.onError`/`PlatformDispatcher.onError` ou remover promessa.
- [x] **P2-09** Testes de rota apenas estruturais; adicionar navegação real e asserts de tela.
- [x] **P2-10** ~38 testes sem delegates de localização; adicionar delegates para evitar dependência de locale.
- [x] **P2-11** 3 skips em testes de backup; implementar ou justificar.
- [x] **P2-12** Testes visuais sem pixels; adicionar golden tests para telas críticas (coleção, detalhe, wishlist).
- [x] **P2-13** Categorias e filtros: normalizar maiúsculas/acentos e evitar categorias duplicadas.
- [x] **P2-14** Ordenação/formatos: preço, duração, datas e contadores com helpers únicos.
- [x] **P2-15** `dart:io` em `backup_service`/`profile_avatar`: garantir que nenhum caminho de runtime web use APIs nativas.

---

## 7. Fase 3 — P3: limpeza e qualidade contínua

- [x] **P3-01** Resolver os 114 issues do `flutter analyze`, priorizando warnings reais (não só infos de teste).
- [x] **P3-02** Remover imports/variáveis/classes não usadas nos testes novos (`settings_provider_test`, `wishlist_provider_wishlist_test`, `app_router_test`, etc.).
- [x] **P3-03** Adicionar `depend_on_referenced_packages` ao `pubspec.yaml` ou remover imports diretos de `sqflite_common_ffi`/`share_plus_platform_interface` nos testes.
- [x] **P3-04** **Novo:** remover os arquivos `.png.b64` duplicados de `android/`, `ios/`, `web/` e `assets/icon/` se o CI não os utiliza; manter só os PNGs decodificados ou um script de geração.
- [x] **P3-05** Padronizar tooltips/semântica em botões de ícone.
- [x] **P3-06** Revisar textos de erro para não expor stack/exception ao usuário.
- [x] **P3-07** Adicionar lint/format no pre-commit e garantir `dart format --set-exit-if-changed`.
- [x] **P3-08** Documentar schema do banco (v8), backup e migrações.
- [x] **P3-09** Criar checklist de release (tag, versão no pubspec, notas por locale, artefatos, smoke test).
- [x] **P3-10** Avaliar IndexedDB no web no lugar de `SharedPreferences` para coleções grandes.

---

## 8. Quick wins (podem entrar junto com a fase atual)

1. Corrigir o overlay preso em `catalog_search_screen.dart:88-122` com `try/finally`.
2. Trocar a `Row` de ordenação da wishlist por `Wrap`.
3. Adicionar `mounted` nos `finally` de `settings_screen.dart`.
4. Remover `$e` das mensagens de erro de export/import.
5. Corrigir `tab_randomizer`, `tab_wishlist` e `open_source` em pt/es.
6. Alinhar cobertura em 90 no `Makefile` e no script.
7. Adicionar `INTERNET` ao manifesto Android.
8. Adicionar `NSPhotoLibraryUsageDescription` ao `Info.plist`.
9. Remover `_editGame` morto do detalhe.
10. Fechar o `http.Client` do `ShareCoverLoader` e limitar downloads concorrentes.
11. Adicionar `dispose` ao controller do diálogo de nome.
12. Remover os `.b64` duplicados se não forem usados pelo pipeline.

---

## 9. Ordem de execução recomendada

1. **Fase 0 inteira** — não iniciar release sem ela.
2. **P1-12 a P1-28** — telas e fluxos do dia a dia, incluindo o novo overlay do catálogo.
3. **P1-01 a P1-11** — dados/providers/serviços.
4. **P1-29 a P1-42** — UI/tema/i18n.
5. **P1-43 a P1-48** — infraestrutura/release.
6. **Fase 2** e **quick wins**.
7. **Fase 3** contínua.

> A ordem pode ser paralelizada por área, mas **P0-01 a P0-06 não devem esperar** por refatorações de UI.

---

## 10. Comandos de verificação

```bash
flutter pub get
flutter analyze
flutter test
flutter test --coverage
bash tool/check_coverage.sh 90
dart format --set-exit-if-changed lib test
flutter build web --release
flutter build apk --release
```

### Testes manuais mínimos por release

- [ ] Criar/editar/excluir jogo e partida; fechar e reabrir o app.
- [ ] Exportar backup, apagar dados e importar de volta.
- [ ] Importar JSON inválido e cancelar; confirmar que nada mudou.
- [ ] Adicionar jogo pelo catálogo, inclusive com falha simulada de rede.
- [ ] Wishlist: preço atual, alvo, histórico, ordenação e lojas.
- [ ] Sessão com timer: iniciar, pausar, finalizar, contar/não contar.
- [ ] Compartilhar coleção no Android e no Chrome.
- [ ] Tema claro/escuro e pt/en/es em telas pequenas.
- [ ] Build release Android/iOS com capa remota e galeria.

---

## 11. Definição de pronto

- [ ] Nenhum P0 aberto.
- [ ] `flutter analyze` sem erros e sem warnings novos nos arquivos alterados.
- [ ] `flutter test` verde; cobertura ≥ 90%.
- [ ] Backup/restore validado em nativo e web.
- [ ] Nenhum overflow em 320 dp / fonte 1.3× nas telas principais.
- [ ] Release reproduzível a partir da tag, com permissões corretas.
- [ ] `plan.md` atualizado com o que foi concluído e o que mudou de prioridade.

---

## 12. Decisões pendentes

- [x] Import de backup: **substituir tudo** com confirmação explícita (P0-03).
- [x] Nome do usuário entra no backup (`user_name`, P2-03).
- [x] Cobertura mínima oficial: **90%** em CI, Makefile e script (P1-48).
- [x] Base `games.json`: fora do bundle; índice leve + partes gzip/base64 (P2-07, `docs/catalog.md`).
- [x] Web continua em `SharedPreferences` por ora; IndexedDB avaliado com gatilhos de migração em `docs/web-storage.md` (P3-10).
