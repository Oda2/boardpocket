# Capas do catálogo: diagnóstico e fonte externa

Decisão do Renato (2026-12-20): **não hospedar capas no nosso
GitHub**. Usar fonte já hospedada por terceiros.

## Diagnóstico (medido em 2026-12-20)

- A base guarda URLs do CDN do BoardGameGeek na variante `__micro`
  (64px; Catan `52x64`, 1.848 bytes). Amostra de 20 jogos:
  `__micro` responde 200 em 20/20 (média 2.157 bytes).
- Reescrever para `__medium`/`__large` responde **HTTP 400 em
  20/20**: a assinatura cobre a variante. Padrão antigo sem
  assinatura (`/images/pic2419375.jpg`) responde 403. Não existe
  URL grande derivável da que temos.
- "Capa estranha na busca, certa ao adicionar": miniatura 72x52
  com `BoxFit.cover` cortava o centro da arte retrato. Busca agora
  usa `BoxFit.contain`; busca/confirmação/coleção/detalhe usam a
  mesma URL canônica e a mesma ordem de candidatos.

## Fontes avaliadas

| Fonte | Cobertura | Qualidade | CORS web | Acesso/licença | Veredito |
|---|---|---|---|---|---|
| CDN BGG (atual) | 1432/1677 com capa | 64px | sem CORS (via `<img>` ok) | hotlink da URL assinada | fallback |
| BGG XML API | total | original | n/a | token com aprovação, não-comercial, "Powered by BGG" | só com registro |
| **The Board Game Database** | catálogo ~25 mil; Catan confere | **679x837** (Catan, 88 KB) | **`Access-Control-Allow-Origin: *`** | sem chave p/ ler; 250 req/semana/IP (50 detalhes); dados CC BY-NC 4.0 | **escolhida** |
| TableArchive | match exato 20/20 por bgg_id, imagem só 7/20 | 320/1024 WebP | sem CORS na API | foto exige conta/API key (403), URLs assinadas expiram em horas, 50 req/min | inviável hoje |
| Ludopedia | parcial, slug próprio | boa | desconhecido | sem API pública; scraping/hotlink sem licença | não |
| BoardGameAtlas | — | — | — | fechou em out/2023, API morreu junto | não |
| Wikimedia/Wikipedia/Openverse | só famosos | variável | sim | licenças livres | já é a busca manual de capa |
| Datasets GitHub/Kaggle | congelados (2021) | URLs BGG antigas mortas (403) | — | termos do BGG | não |

## Cadeia implementada

`ExternalCoverService` resolve, por slug do catálogo + título, a
capa grande no The Board Game Database (`GET /v1/search`, aceita
só **match exato de slug**, nunca troca a arte por outro jogo),
com cache persistente por slug (inclusive de misses) para caber
no limite semanal por IP. `AdaptiveImage` mostra o CDN original
imediatamente e troca pela externa quando resolve; falha, rate
limit ou ausência de imagem mantém o original, depois a inicial
ilustrada. Nada é baixado nem hospedado por nós.

Limites honestos: cobertura real nos 1677 só aparece com uso
(amostra de detalhe esbarrou no limite semanal do IP
compartilhado); jogos sem match exato de slug ficam no micro;
se a fonte sair do ar ou mudar termos, o fallback é o
comportamento anterior.

## Correção 2026-12-20 (prints da 0.2.1)

Catan/Takenoko seguiam borrados. Medido: a API responde 200 com
match exato (`catan` 679x837/88 KB, `takenoko` 958x956) e CORS
`*`. As causas no app: jogos legados e itens da wishlist não têm
`catalogSlug`, então a resolução nem era tentada; e um miss
cacheado prendia o jogo no micro para sempre. Correções: slug
derivado do título quando ausente, cache versionado (`v2`,
invalida misses antigos), retry de busca pelas palavras do slug
e match por título exato quando o slug da fonte tem sufixo.
