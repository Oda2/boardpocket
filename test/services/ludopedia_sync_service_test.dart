import 'dart:convert';

import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/services/ludopedia_service.dart';
import 'package:boardpocket/data/services/ludopedia_sync_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../helpers/fake_repositories.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final http.Response Function(http.BaseRequest request) handler;
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final response = handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: {'content-type': 'application/json'},
    );
  }
}

Map<String, Object?> _searchBody(List<Map<String, Object?>> games) => {
  'jogos': games,
  'total': games.length,
};

Game _game({
  String id = 'g1',
  String title = 'Catan',
  String? imagePath,
  String players = '1',
  String time = '10m',
  String category = '',
  int? minPlayers,
  int? maxPlayers,
  int? playTime,
  double? complexity,
  int difficulty = 0,
  String? description,
  String? rulesMarkdown,
  String? catalogSlug,
  bool isOwned = true,
  String? ownerName,
  int totalPlays = 0,
  int wins = 0,
  String? owner = 'Me',
}) {
  final created = DateTime(2020, 1, 1);
  return Game(
    id: id,
    title: title,
    imagePath: imagePath,
    players: players,
    time: time,
    category: category,
    minPlayers: minPlayers,
    maxPlayers: maxPlayers,
    playTime: playTime,
    complexity: complexity,
    difficulty: difficulty,
    totalPlays: totalPlays,
    wins: wins,
    description: description,
    rulesMarkdown: rulesMarkdown,
    catalogSlug: catalogSlug,
    isOwned: isOwned,
    ownerName: ownerName ?? owner,
    createdAt: created,
    updatedAt: created,
  );
}

void main() {
  group('LudopediaSyncService', () {
    test('updates matched games and reports not found and failures', () async {
      final client = _FakeClient((request) {
        final path = request.url.path;
        if (path == '/api/v1/jogos') {
          final search = request.url.queryParameters['search'];
          if (search == 'Catan') {
            return http.Response(
              jsonEncode(
                _searchBody([
                  {
                    'id_jogo': 397,
                    'nm_jogo': 'Catan',
                    'thumb': 'http://img/397_t.jpg',
                  },
                ]),
              ),
              200,
            );
          }
          if (search == 'Terra') {
            return http.Response(
              jsonEncode(
                _searchBody([
                  {'id_jogo': 404, 'nm_jogo': 'Terra'},
                ]),
              ),
              200,
            );
          }
          return http.Response(jsonEncode(_searchBody([])), 200);
        }
        if (path == '/api/v1/jogos/397') {
          return http.Response(
            jsonEncode({
              'id_jogo': 397,
              'nm_jogo': 'Catan',
              'thumb': 'http://img/397.jpg',
              'descricao': 'Troque recursos e construa.',
              'qt_jogadores_min': 3,
              'qt_jogadores_max': 4,
              'vl_tempo_jogo': 90,
              'categorias': [
                {'id_categoria': 1, 'nm_categoria': 'Estratégia'},
              ],
              'comunidade': {'vl_complexidade': '3.60'},
            }),
            200,
          );
        }
        if (path == '/api/v1/jogos/404') {
          return http.Response('{}', 500);
        }
        return http.Response('{}', 404);
      });

      final games = [
        _game(
          id: 'catan',
          title: 'Catan',
          imagePath: '/local/old.jpg',
          players: '1',
          time: '10m',
          category: '',
          minPlayers: 1,
          maxPlayers: 1,
          playTime: 10,
          complexity: 1,
          difficulty: 1,
          description: jsonEncode({'en': 'Old', 'ptbr': 'Velho'}),
          rulesMarkdown: jsonEncode({'en': 'Rules', 'ptbr': 'Regras'}),
          catalogSlug: 'catan',
          isOwned: false,
          ownerName: 'Ana',
          totalPlays: 7,
          wins: 3,
          owner: null,
        ),
        _game(id: 'unknown', title: 'Jogo Desconhecido'),
        _game(id: 'terra', title: 'Terra'),
      ];
      final updates = <Game>[];
      final progress = <(int, int)>[];
      final service = LudopediaSyncService(
        service: LudopediaService(client: client),
      );

      final result = await service.syncGames(
        token: 'tok',
        games: games,
        onUpdate: (game) async => updates.add(game),
        onProgress: (done, total) => progress.add((done, total)),
      );

      expect(result.status, LudopediaStatus.ok);
      expect(result.isOk, isTrue);
      expect(result.total, 3);
      expect(result.updated, 1);
      expect(result.notFound, 1);
      expect(result.failed, 1);
      expect(updates, hasLength(1));
      expect(progress.first, (0, 3));
      expect(progress.last, (3, 3));

      final updated = updates.single;
      expect(updated.id, 'catan');
      expect(updated.title, 'Catan');
      expect(updated.ludopediaId, 397);
      expect(updated.imagePath, 'https://img/397.jpg');
      expect(updated.players, '3-4');
      expect(updated.time, '90m');
      expect(updated.minPlayers, 3);
      expect(updated.maxPlayers, 4);
      expect(updated.playTime, 90);
      expect(updated.complexity, 3.6);
      expect(updated.difficulty, 4);
      expect(updated.category, 'Strategy');
      expect(
        jsonDecode(updated.description!),
        {'ptbr': 'Troque recursos e constrói.', 'en': ''}.map(
          (k, v) =>
              MapEntry(k, k == 'ptbr' ? 'Troque recursos e construa.' : v),
        ),
      );
      expect(updated.rulesMarkdown, contains('Rules'));
      expect(updated.catalogSlug, 'catan');
      expect(updated.isOwned, isFalse);
      expect(updated.ownerName, 'Ana');
      expect(updated.totalPlays, 7);
      expect(updated.wins, 3);
      expect(updated.createdAt, DateTime(2020, 1, 1));
      expect(updated.updatedAt.isAfter(DateTime(2020, 1, 1)), isTrue);
    });

    test('all failures collapse to the failure status', () async {
      final client = _FakeClient((_) => http.Response('{}', 500));
      final service = LudopediaSyncService(
        service: LudopediaService(client: client),
      );
      final result = await service.syncGames(
        token: 'tok',
        games: [_game(title: 'Down')],
        onUpdate: (_) async {},
      );
      expect(result.status, LudopediaStatus.networkError);
      expect(result.isOk, isFalse);
      expect(result.failed, 1);
    });

    test('unauthorized search or detail aborts the sync', () async {
      final searchClient = _FakeClient((_) => http.Response('{}', 401));
      final searchResult =
          await LudopediaSyncService(
            service: LudopediaService(client: searchClient),
          ).syncGames(
            token: 'bad',
            games: [
              _game(),
              _game(id: 'g2', title: 'Azul'),
            ],
            onUpdate: (_) async {},
          );
      expect(searchResult.status, LudopediaStatus.unauthorized);
      expect(searchResult.total, 2);
      expect(searchClient.requests, hasLength(1));

      final detailClient = _FakeClient((request) {
        if (request.url.path == '/api/v1/jogos') {
          return http.Response(
            jsonEncode(
              _searchBody([
                {'id_jogo': 1, 'nm_jogo': 'Catan'},
              ]),
            ),
            200,
          );
        }
        return http.Response('{}', 401);
      });
      final detailResult =
          await LudopediaSyncService(
            service: LudopediaService(client: detailClient),
          ).syncGames(
            token: 'bad',
            games: [
              _game(),
              _game(id: 'g2', title: 'Azul'),
            ],
            onUpdate: (_) async {},
          );
      expect(detailResult.status, LudopediaStatus.unauthorized);
      expect(detailClient.requests, hasLength(2));
    });

    test('forbidden aborts the sync', () async {
      final client = _FakeClient((_) => http.Response('{}', 403));
      final result = await LudopediaSyncService(
        service: LudopediaService(client: client),
      ).syncGames(token: 'tok', games: [_game()], onUpdate: (_) async {});
      expect(result.status, LudopediaStatus.forbidden);
    });

    test('empty token and empty collection short-circuit', () async {
      final client = _FakeClient((_) => http.Response('{}', 200));
      final service = LudopediaSyncService(
        service: LudopediaService(client: client),
      );
      final noToken = await service.syncGames(
        token: '  ',
        games: [_game()],
        onUpdate: (_) async {},
      );
      expect(noToken.status, LudopediaStatus.unauthorized);
      expect(noToken.total, 1);

      final noGames = await service.syncGames(
        token: 'tok',
        games: const [],
        onUpdate: (_) async {},
      );
      expect(noGames.status, LudopediaStatus.ok);
      expect(client.requests, isEmpty);
    });

    test('matches original title and containment, rejects unrelated', () async {
      final matchedIds = <String>[];
      final client = _FakeClient((request) {
        final path = request.url.path;
        if (path == '/api/v1/jogos') {
          final search = request.url.queryParameters['search'];
          if (search == 'The Settlers of Catan') {
            return http.Response(
              jsonEncode(
                _searchBody([
                  {
                    'id_jogo': 1,
                    'nm_jogo': 'Catan',
                    'nm_original': 'The Settlers of Catan',
                  },
                ]),
              ),
              200,
            );
          }
          if (search == 'Catan') {
            return http.Response(
              jsonEncode(
                _searchBody([
                  {'id_jogo': 1, 'nm_jogo': 'Catan'},
                  {'id_jogo': 2, 'nm_jogo': 'Catan o Jogo'},
                ]),
              ),
              200,
            );
          }
          return http.Response(
            jsonEncode(
              _searchBody([
                {'id_jogo': 3, 'nm_jogo': 'Outro'},
              ]),
            ),
            200,
          );
        }
        return http.Response(
          jsonEncode({'id_jogo': 1, 'nm_jogo': 'Catan', 'vl_tempo_jogo': 60}),
          200,
        );
      });
      final result =
          await LudopediaSyncService(service: LudopediaService(client: client))
              .syncGames(
                token: 'tok',
                games: [
                  _game(id: 'orig', title: 'The Settlers of Catan'),
                  _game(id: 'contain', title: 'Catan'),
                  _game(id: 'none', title: 'Azul'),
                ],
                onUpdate: (game) async => matchedIds.add(game.id),
              );
      expect(result.updated, 2);
      expect(result.notFound, 1);
      expect(matchedIds, ['orig', 'contain']);
    });
  });

  group('applyLudopediaToGame', () {
    test('preserves local data when the API omits fields', () {
      final game = _game(
        imagePath: '/local.jpg',
        players: '2',
        time: '30m',
        category: 'Família',
        minPlayers: 2,
        maxPlayers: 2,
        playTime: 30,
        complexity: 2.5,
        difficulty: 3,
        description: 'Local',
      );
      final data = LudopediaGame(
        id: 1,
        name: 'Other',
        thumbUrl: '   ',
        category: '  ',
        description: '  ',
      );
      final updated = applyLudopediaToGame(
        game,
        data,
        now: DateTime(2025, 1, 1),
      );
      expect(updated.imagePath, '/local.jpg');
      expect(updated.players, '2');
      expect(updated.time, '30m');
      expect(updated.category, 'Família');
      expect(updated.complexity, 2.5);
      expect(updated.difficulty, 3);
      expect(updated.description, 'Local');
      expect(updated.updatedAt, DateTime(2025, 1, 1));
    });

    test('clamps players and fills missing max from min', () {
      final game = _game();
      final updated = applyLudopediaToGame(
        game,
        const LudopediaGame(id: 1, name: 'Game', minPlayers: 5, maxPlayers: 2),
      );
      expect(updated.minPlayers, 5);
      expect(updated.maxPlayers, 5);
      expect(updated.players, '5');

      final single = applyLudopediaToGame(
        game,
        const LudopediaGame(id: 1, name: 'Game', minPlayers: 1),
      );
      expect(single.minPlayers, 1);
      expect(single.maxPlayers, 1);
      expect(single.players, '1');
    });

    test('rounds complexity into difficulty and canonicalizes cover', () {
      final updated = applyLudopediaToGame(
        _game(complexity: 1, difficulty: 1),
        const LudopediaGame(
          id: 1,
          name: 'Game',
          thumbUrl: 'http://example.com/cover.jpg',
          complexity: 4.6,
        ),
      );
      expect(updated.imagePath, 'https://example.com/cover.jpg');
      expect(updated.complexity, 4.6);
      expect(updated.difficulty, 5);
    });
  });

  group('GameProvider.syncWithLudopedia', () {
    test('persists updates and reloads the collection', () async {
      final repo = MockGameRepository();
      final original = _game(id: 'g1', title: 'Catan', totalPlays: 4);
      await repo.create(original);
      final provider = GameProvider(repository: repo);
      await provider.loadGames();

      final client = _FakeClient((request) {
        if (request.url.path == '/api/v1/jogos') {
          return http.Response(
            jsonEncode(
              _searchBody([
                {'id_jogo': 1, 'nm_jogo': 'Catan'},
              ]),
            ),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'id_jogo': 1,
            'nm_jogo': 'Catan',
            'thumb': 'https://img/1.jpg',
            'qt_jogadores_min': 3,
            'qt_jogadores_max': 4,
            'vl_tempo_jogo': 90,
            'comunidade': {'vl_complexidade': '2.50'},
          }),
          200,
        );
      });
      final progress = <(int, int)>[];
      final result = await provider.syncWithLudopedia(
        service: LudopediaService(client: client),
        token: 'tok',
        onProgress: (done, total) => progress.add((done, total)),
      );

      expect(result.updated, 1);
      expect(progress, [(0, 1), (1, 1)]);
      final stored = (await repo.getAll()).single;
      expect(stored.title, 'Catan');
      expect(stored.imagePath, 'https://img/1.jpg');
      expect(stored.players, '3-4');
      expect(stored.time, '90m');
      expect(stored.complexity, 2.5);
      expect(stored.difficulty, 3);
      expect(stored.totalPlays, 4);
      expect(provider.games.single.imagePath, 'https://img/1.jpg');
    });

    test('does not reload when nothing matched', () async {
      final repo = MockGameRepository();
      await repo.create(_game(id: 'g1', title: 'Unknown'));
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      final client = _FakeClient(
        (_) => http.Response(jsonEncode(_searchBody([])), 200),
      );
      final result = await provider.syncWithLudopedia(
        service: LudopediaService(client: client),
        token: 'tok',
      );
      expect(result.notFound, 1);
      expect(result.updated, 0);
      expect(provider.games.single.title, 'Unknown');
    });
  });
}
