import '../models/game_expansion.dart';

/// Built-in expansion relationships for well-known catalog games.
/// Keyed by catalog slug; when a catalog game is added to the
/// collection its known expansions are linked in `game_expansions`.
class ExpansionSeed {
  final String nameEn;
  final String namePt;
  final String nameEs;
  final String descriptionEn;
  final String descriptionPt;
  final String descriptionEs;

  const ExpansionSeed({
    required this.nameEn,
    required this.namePt,
    required this.nameEs,
    this.descriptionEn = '',
    this.descriptionPt = '',
    this.descriptionEs = '',
  });

  String nameFor(String languageCode) {
    if (languageCode == 'pt') return namePt;
    if (languageCode == 'es') return nameEs;
    return nameEn;
  }

  String descriptionFor(String languageCode) {
    if (languageCode == 'pt') return descriptionPt;
    if (languageCode == 'es') return descriptionEs;
    return descriptionEn;
  }
}

const Map<String, List<ExpansionSeed>> gameExpansionSeeds = {
  'catan': [
    ExpansionSeed(
      nameEn: 'Catan: Seafarers',
      namePt: 'Catan: Navegadores',
      nameEs: 'Catan: Navegantes',
      descriptionEn: 'Explore islands, build ships and settle new shores.',
      descriptionPt: 'Explore ilhas, construa navios e colonize novas terras.',
      descriptionEs:
          'Explora islas, construye barcos y coloniza nuevas tierras.',
    ),
    ExpansionSeed(
      nameEn: 'Catan: Cities & Knights',
      namePt: 'Catan: Cidades e Cavaleiros',
      nameEs: 'Catan: Ciudades y Caballeros',
      descriptionEn: 'Develop cities, trade commodities and defend Catan.',
      descriptionPt: 'Desenvolva cidades, negocie mercadorias e defenda Catan.',
      descriptionEs:
          'Desarrolla ciudades, negocia mercancías y defiende Catan.',
    ),
    ExpansionSeed(
      nameEn: 'Catan: 5-6 Player Extension',
      namePt: 'Catan: Extensão 5-6 jogadores',
      nameEs: 'Catan: Expansión 5-6 jugadores',
      descriptionEn: 'Play Catan with up to six players.',
      descriptionPt: 'Jogue Catan com até seis jogadores.',
      descriptionEs: 'Juega Catan con hasta seis jugadores.',
    ),
  ],
  'ticket-to-ride': [
    ExpansionSeed(
      nameEn: 'Ticket to Ride: Europe',
      namePt: 'Ticket to Ride: Europa',
      nameEs: 'Ticket to Ride: Europa',
      descriptionEn: 'Tunnels, ferries and stations across the European map.',
      descriptionPt: 'Túneis, balsas e estações pelo mapa da Europa.',
      descriptionEs:
          'Túneles, transbordadores y estaciones por el mapa de Europa.',
    ),
    ExpansionSeed(
      nameEn: 'Ticket to Ride: USA 1910',
      namePt: 'Ticket to Ride: EUA 1910',
      nameEs: 'Ticket to Ride: EE. UU. 1910',
      descriptionEn: 'New destination tickets and variants for the USA map.',
      descriptionPt:
          'Novos bilhetes de destino e variantes para o mapa dos EUA.',
      descriptionEs:
          'Nuevos billetes de destino y variantes para el mapa de EE. UU.',
    ),
    ExpansionSeed(
      nameEn: 'Ticket to Ride: Nordic Countries',
      namePt: 'Ticket to Ride: Países Nórdicos',
      nameEs: 'Ticket to Ride: Países Nórdicos',
      descriptionEn: 'A tighter map for 2-3 players in the north.',
      descriptionPt: 'Um mapa mais disputado para 2-3 jogadores no norte.',
      descriptionEs: 'Un mapa más ajustado para 2-3 jugadores en el norte.',
    ),
  ],
  'carcassonne': [
    ExpansionSeed(
      nameEn: 'Carcassonne: Inns & Cathedrals',
      namePt: 'Carcassonne: Pousadas e Catedrais',
      nameEs: 'Carcassonne: Posadas y Catedrales',
      descriptionEn: 'Inns and cathedrals multiply completed features.',
      descriptionPt:
          'Pousadas e catedrais multiplicam a pontuação das construções.',
      descriptionEs: 'Posadas y catedrales multiplican la puntuación de las construcciones.',
    ),
    ExpansionSeed(
      nameEn: 'Carcassonne: Traders & Builders',
      namePt: 'Carcassonne: Comerciantes e Construtores',
      nameEs: 'Carcassonne: Mercaderes y Constructores',
      descriptionEn: 'Goods, builders and extra points at the end of the game.',
      descriptionPt:
          'Mercadorias, construtores e pontos extras no fim do jogo.',
      descriptionEs:
          'Mercancías, constructores y puntos extra al final de la partida.',
    ),
    ExpansionSeed(
      nameEn: 'Carcassonne: The Princess & the Dragon',
      namePt: 'Carcassonne: A Princesa e o Dragão',
      nameEs: 'Carcassonne: La Princesa y el Dragón',
      descriptionEn:
          'The dragon chases meeples and the princess dismisses knights.',
      descriptionPt:
          'O dragão expulsa meeples e a princesa dispensa cavaleiros.',
      descriptionEs:
          'El dragón persigue meeples y la princesa despide caballeros.',
    ),
  ],
};

List<GameExpansion> seedExpansionsFor({
  required String gameId,
  required String catalogSlug,
  required String languageCode,
  required DateTime now,
  required String Function() nextId,
}) {
  final seeds = gameExpansionSeeds[catalogSlug.toLowerCase()] ?? const [];
  var offset = 0;
  return [
    for (final seed in seeds)
      GameExpansion(
        id: nextId(),
        gameId: gameId,
        name: seed.nameFor(languageCode),
        description: seed.descriptionFor(languageCode).isEmpty
            ? null
            : seed.descriptionFor(languageCode),
        createdAt: now.add(Duration(milliseconds: offset++)),
      ),
  ];
}
