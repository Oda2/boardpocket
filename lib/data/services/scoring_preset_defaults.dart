import '../models/score_rule.dart';
import '../models/scoring_preset.dart';

/// Synchronous fallback copy of `assets/database/game_rules_custom.json`.
/// Guarantees the preset table is available before the asset read finishes
/// (and when the asset is missing); the asset + catalog migrations override it.
const List<ScoringPreset> defaultScoringPresets = [
  ScoringPreset(
    slug: "catan",
    gameSlug: "catan",
    name: LocalizedText({"en": "Catan", "ptbr": "Catan", "es": "Catan"}),
    description: LocalizedText({
      "en": "Count settlements, cities, VP cards and the longest road / largest army bonuses.",
      "ptbr": "Conte aldeias, cidades, cartas de Ponto e os bônus de maior estrada e maior exército.",
      "es": "Cuenta pueblos, ciudades, cartas de PV y los bonus de carretera más larga y ejército más grande.",
    }),
    rule: ScoreRule.catan,
    target: 10,
    categories: [
      PresetCategory(
        id: "settlement",
        points: 1,
        label: LocalizedText({
          "en": "Settlements",
          "ptbr": "Aldeias",
          "es": "Pueblos",
        }),
      ),
      PresetCategory(
        id: "city",
        points: 2,
        label: LocalizedText({
          "en": "Cities",
          "ptbr": "Cidades",
          "es": "Ciudades",
        }),
      ),
      PresetCategory(
        id: "vp_card",
        points: 1,
        label: LocalizedText({
          "en": "VP cards",
          "ptbr": "Cartas de Ponto",
          "es": "Cartas de PV",
        }),
      ),
      PresetCategory(
        id: "longest_road",
        points: 2,
        label: LocalizedText({
          "en": "Longest road",
          "ptbr": "Maior estrada",
          "es": "Carretera más larga",
        }),
      ),
      PresetCategory(
        id: "largest_army",
        points: 2,
        label: LocalizedText({
          "en": "Largest army",
          "ptbr": "Maior exército",
          "es": "Ejército más grande",
        }),
      ),
    ],
  ),
  ScoringPreset(
    slug: "flip-7",
    gameSlug: "flip-7",
    name: LocalizedText({"en": "Flip 7", "ptbr": "Flip 7", "es": "Flip 7"}),
    description: LocalizedText({
      "en": "Declare the round cards (e.g. 3, 5, 12, +4, x2). Scores add up automatically: ×N multiplies and ÷N divides number cards, +N/-N apply after them and seven unique numbers add 15. You can type a custom formula too. The Lucky 13 is declared 13! and may sit beside a plain 13.",
      "ptbr": "Declare as cartas da rodada (ex.: 3, 5, 12, +4, x2). A pontuação soma automaticamente: ×N multiplica e ÷N divide as cartas de número, +N/-N entram depois e sete números únicos somam 15. Também dá para digitar uma fórmula personalizada. O Treze Sortudo é declarado 13! e pode ficar ao lado de um 13 comum.",
      "es": "Declara las cartas de la ronda (ej.: 3, 5, 12, +4, x2). La puntuación suma automáticamente: ×N multiplica y ÷N divide las cartas de número, +N/-N entran después y siete números únicos suman 15. También puedes escribir una fórmula personalizada. El Trece de la Suerte se declara 13! y puede ir junto a un 13 normal.",
    }),
    rule: ScoreRule.cards,
    target: 200,
  ),
  ScoringPreset(
    slug: "ticket-to-ride",
    gameSlug: "ticket-to-ride",
    name: LocalizedText({
      "en": "Ticket to Ride",
      "ptbr": "Ticket to Ride",
      "es": "Ticket to Ride",
    }),
    description: LocalizedText({
      "en": "Score routes by length, completed destination tickets and the longest route bonus.",
      "ptbr": "Pontue rotas por tamanho, bilhetes de destino concluídos e o bônus de maior rota.",
      "es": "Puntúa rutas por longitud, billetes de destino completados y el bonus de ruta más larga.",
    }),
    rule: ScoreRule.custom,
    target: 100,
    categories: [
      PresetCategory(
        id: "ttr_route_1",
        points: 1,
        label: LocalizedText({
          "en": "1-car routes",
          "ptbr": "Rotas de 1 vagão",
          "es": "Rutas de 1 vagón",
        }),
      ),
      PresetCategory(
        id: "ttr_route_2",
        points: 2,
        label: LocalizedText({
          "en": "2-car routes",
          "ptbr": "Rotas de 2 vagões",
          "es": "Rutas de 2 vagones",
        }),
      ),
      PresetCategory(
        id: "ttr_route_3",
        points: 4,
        label: LocalizedText({
          "en": "3-car routes",
          "ptbr": "Rotas de 3 vagões",
          "es": "Rutas de 3 vagones",
        }),
      ),
      PresetCategory(
        id: "ttr_route_4",
        points: 7,
        label: LocalizedText({
          "en": "4-car routes",
          "ptbr": "Rotas de 4 vagões",
          "es": "Rutas de 4 vagones",
        }),
      ),
      PresetCategory(
        id: "ttr_route_5",
        points: 10,
        label: LocalizedText({
          "en": "5-car routes",
          "ptbr": "Rotas de 5 vagões",
          "es": "Rutas de 5 vagones",
        }),
      ),
      PresetCategory(
        id: "ttr_route_6",
        points: 15,
        label: LocalizedText({
          "en": "6-car routes",
          "ptbr": "Rotas de 6 vagões",
          "es": "Rutas de 6 vagones",
        }),
      ),
      PresetCategory(
        id: "ttr_destinations",
        points: 1,
        label: LocalizedText({
          "en": "Completed destination tickets (sum of points)",
          "ptbr": "Bilhetes de destino concluídos (soma dos pontos)",
          "es": "Billetes de destino completados (suma de puntos)",
        }),
      ),
      PresetCategory(
        id: "ttr_incomplete",
        points: -1,
        label: LocalizedText({
          "en": "Unfinished destination tickets (sum of points)",
          "ptbr": "Bilhetes de destino não concluídos (soma dos pontos)",
          "es": "Billetes de destino no completados (suma de puntos)",
        }),
      ),
      PresetCategory(
        id: "ttr_longest",
        points: 10,
        label: LocalizedText({
          "en": "Longest route bonus",
          "ptbr": "Bônus de maior rota",
          "es": "Bonus de ruta más larga",
        }),
      ),
    ],
  ),
  ScoringPreset(
    slug: "carcassonne",
    gameSlug: "carcassonne",
    name: LocalizedText({
      "en": "Carcassonne",
      "ptbr": "Carcassonne",
      "es": "Carcassonne",
    }),
    description: LocalizedText({
      "en": "Score completed cities, roads, monasteries and fields at the end of the match.",
      "ptbr": "Pontue cidades concluídas, estradas, mosteiros e campos no fim da partida.",
      "es": "Puntúa ciudades completadas, caminos, monasterios y campos al final de la partida.",
    }),
    rule: ScoreRule.custom,
    target: 100,
    categories: [
      PresetCategory(
        id: "carc_city_done",
        points: 2,
        label: LocalizedText({
          "en": "Completed cities (tiles + shields)",
          "ptbr": "Cidades concluídas (peças + escudos)",
          "es": "Ciudades completadas (losetas + escudos)",
        }),
      ),
      PresetCategory(
        id: "carc_city_open",
        points: 1,
        label: LocalizedText({
          "en": "Incomplete cities at the end (tiles + shields)",
          "ptbr": "Cidades incompletas no fim (peças + escudos)",
          "es": "Ciudades incompletas al final (losetas + escudos)",
        }),
      ),
      PresetCategory(
        id: "carc_road",
        points: 1,
        label: LocalizedText({
          "en": "Roads (tiles)",
          "ptbr": "Estradas (peças)",
          "es": "Caminos (losetas)",
        }),
      ),
      PresetCategory(
        id: "carc_monastery_done",
        points: 9,
        label: LocalizedText({
          "en": "Completed monasteries",
          "ptbr": "Mosteiros concluídos",
          "es": "Monasterios completados",
        }),
      ),
      PresetCategory(
        id: "carc_monastery_open",
        points: 1,
        label: LocalizedText({
          "en": "Incomplete monasteries (1 point each)",
          "ptbr": "Mosteiros incompletos (1 ponto cada)",
          "es": "Monasterios incompletos (1 punto cada)",
        }),
      ),
      PresetCategory(
        id: "carc_monastery_neighbors",
        points: 1,
        label: LocalizedText({
          "en": "Tiles around incomplete monasteries",
          "ptbr": "Peças ao redor de mosteiros incompletos",
          "es": "Losetas alrededor de monasterios incompletos",
        }),
      ),
      PresetCategory(
        id: "carc_fields",
        points: 3,
        label: LocalizedText({
          "en": "Fields (completed cities adjacent)",
          "ptbr": "Campos (cidades concluídas adjacentes)",
          "es": "Campos (ciudades completadas adyacentes)",
        }),
      ),
    ],
  ),
];
