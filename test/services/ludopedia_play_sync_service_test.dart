import 'dart:async';
import 'dart:convert';

import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/services/ludopedia_play_sync_service.dart';
import 'package:boardpocket/data/services/ludopedia_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../helpers/fake_repositories.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final http.Response Function(http.Request request) handler;
  final List<http.Request> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final req = request as http.Request;
    requests.add(req);
    final response = handler(req);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _BrokenClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw Exception('offline');
}

class _DelayedClient extends http.BaseClient {
  _DelayedClient(this.handler, this.gate);

  final http.Response Function(http.Request request) handler;
  final Future<void> gate;
  final List<http.Request> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final req = request as http.Request;
    requests.add(req);
    await gate;
    final response = handler(req);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _FailingSettings extends MockSettingsRepository {
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async =>
      throw StateError('prefs unavailable');
}

class _ThrowingPlaySyncService extends LudopediaPlaySyncService {
  _ThrowingPlaySyncService()
    : super(settings: MockSettingsRepository(), integrationsSupported: true);

  @override
  Future<LudopediaPlaySyncResult> syncPlay({
    required Game game,
    required bool? won,
    required DateTime playedAt,
    int? durationMs,
    List<LudopediaPlayPlayer>? players,
  }) async {
    throw StateError('boom');
  }
}

Game _game({String title = 'Catan', int? ludopediaId = 397}) {
  final now = DateTime(2026, 1, 1);
  return Game(
    id: 'g1',
    title: title,
    players: '1',
    time: '60m',
    category: '',
    ludopediaId: ludopediaId,
    createdAt: now,
    updatedAt: now,
  );
}

MockSettingsRepository _settings({String token = 'tok', bool enabled = true}) {
  return MockSettingsRepository()
    ..ludopediaToken = token
    ..ludopediaPlaySyncEnabled = enabled;
}

http.Response _meResponse([Map<String, Object?>? body]) => http.Response(
  jsonEncode(body ?? {'id_usuario': 7, 'usuario': 'Vegeta'}),
  200,
);

http.Response _searchResponse(List<Map<String, Object?>> games) =>
    http.Response(jsonEncode({'jogos': games, 'total': games.length}), 200);

Map<String, dynamic> _jsonBody(http.Request request) =>
    jsonDecode(request.body) as Map<String, dynamic>;

void main() {
  group('LudopediaPlaySyncService gating', () {
    test('is opt-in: disabled by default even with a token', () async {
      final settings = MockSettingsRepository()..ludopediaToken = 'tok';
      final client = _FakeClient((_) => http.Response('{}', 200));
      final service = LudopediaPlaySyncService(
        service: LudopediaService(client: client),
        settings: settings,
        integrationsSupported: true,
      );

      final result = await service.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );

      expect(result.sent, isFalse);
      expect(result.isOk, isFalse);
      expect(result.isSkipped, isTrue);
      expect(result.status, isNull);
      expect(client.requests, isEmpty);
    });

    test('web platform never calls Ludopedia even when opted in', () async {
      final settings = _settings();
      final client = _FakeClient((_) => http.Response('{}', 200));
      // Omitting the service exercises the default constructor path.
      final service = LudopediaPlaySyncService(
        service: null,
        settings: settings,
        integrationsSupported: false,
      );
      expect(client.requests, isEmpty);

      final result = await service.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );

      expect(result.isSkipped, isTrue);
      expect(result.sent, isFalse);
    });

    test('defaults to platform support when not injected', () {
      final service = LudopediaPlaySyncService(settings: _settings());
      expect(service.integrationsSupported, isTrue);
    });

    test('missing token skips without any request', () async {
      final settings = _settings(token: '  ');
      final client = _FakeClient((_) => http.Response('{}', 200));
      final service = LudopediaPlaySyncService(
        service: LudopediaService(client: client),
        settings: settings,
        integrationsSupported: true,
      );

      final result = await service.syncPlay(
        game: _game(),
        won: false,
        playedAt: DateTime(2026, 1, 2),
      );

      expect(result.isSkipped, isTrue);
      expect(client.requests, isEmpty);
    });

    test('settings read failure degrades to network error', () async {
      final client = _FakeClient((_) => http.Response('{}', 200));
      final service = LudopediaPlaySyncService(
        service: LudopediaService(client: client),
        settings: _FailingSettings()..ludopediaToken = 'tok',
        integrationsSupported: true,
      );

      final result = await service.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );

      expect(result.status, LudopediaStatus.networkError);
      expect(result.sent, isFalse);
      expect(client.requests, isEmpty);
    });
  });

  group('LudopediaPlaySyncService payload', () {
    test('posts a complete play and returns the created id', () async {
      final client = _FakeClient((request) {
        if (request.url.path == '/api/v1/me') return _meResponse();
        if (request.url.path == '/api/v1/partidas') {
          return http.Response(jsonEncode({'id_partida': 55}), 200);
        }
        return http.Response('{}', 404);
      });
      final service = LudopediaPlaySyncService(
        service: LudopediaService(client: client),
        settings: _settings(),
        integrationsSupported: true,
      );

      final result = await service.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2, 22, 30),
        durationMs: 45 * 60000,
      );

      expect(result.isOk, isTrue);
      expect(result.sent, isTrue);
      expect(result.status, LudopediaStatus.ok);
      expect(result.gameId, 397);
      expect(result.playId, 55);
      expect(client.requests.map((r) => r.url.path).toList(), [
        '/api/v1/me',
        '/api/v1/partidas',
      ]);

      final post = client.requests.last;
      expect(post.method, 'POST');
      expect(post.headers['Authorization'], 'Bearer tok');
      expect(post.headers['Content-Type'], contains('application/json'));
      final body = _jsonBody(post);
      expect(body['id_partida'], 0);
      expect(body['qt_partidas'], 1);
      expect(body['fl_digital'], 0);
      expect(body['duracao'], 45);
      expect(body['dt_partida'], '2026-01-02');
      expect(body['descricao'], isNull);
      expect(body['jogo'], {'id_jogo': 397});
      expect(body['expansoes'], isEmpty);
      final players = body['jogadores'] as List;
      expect(players, hasLength(1));
      expect(players.single, {
        'id_partida_jogador': 0,
        'nome': 'Vegeta',
        'id_usuario': 7,
        'fl_vencedor': 1,
        'vl_pontos': null,
        'observacao': null,
      });
    });

    test('matches the game id by search when not stored', () async {
      final client = _FakeClient((request) {
        if (request.url.path == '/api/v1/jogos') {
          expect(request.url.queryParameters['search'], 'Catan');
          return _searchResponse([
            {'id_jogo': 999, 'nm_jogo': 'Outro'},
            {'id_jogo': 397, 'nm_jogo': 'Catan'},
          ]);
        }
        if (request.url.path == '/api/v1/me') return _meResponse();
        return http.Response(jsonEncode({'id_partida': 1}), 200);
      });
      final service = LudopediaPlaySyncService(
        service: LudopediaService(client: client),
        settings: _settings(),
        integrationsSupported: true,
      );

      final result = await service.syncPlay(
        game: _game(ludopediaId: null),
        won: false,
        playedAt: DateTime(2026, 1, 2),
      );

      expect(result.isOk, isTrue);
      expect(result.gameId, 397);
      expect(client.requests.map((r) => r.url.path).toList(), [
        '/api/v1/jogos',
        '/api/v1/me',
        '/api/v1/partidas',
      ]);
      final body = _jsonBody(client.requests.last);
      expect(body['jogo'], {'id_jogo': 397});
      final player = (body['jogadores'] as List).single as Map;
      expect(player['fl_vencedor'], 0);
    });

    test('unmatched or untitled game stops after search', () async {
      final client = _FakeClient((request) {
        if (request.url.path == '/api/v1/jogos') {
          return _searchResponse([
            {'id_jogo': 999, 'nm_jogo': 'Outro Jogo'},
          ]);
        }
        return _meResponse();
      });
      final service = LudopediaPlaySyncService(
        service: LudopediaService(client: client),
        settings: _settings(),
        integrationsSupported: true,
      );

      final unmatched = await service.syncPlay(
        game: _game(ludopediaId: null),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );
      expect(unmatched.notFound, isTrue);
      expect(unmatched.isSkipped, isFalse);
      expect(unmatched.status, isNull);
      expect(unmatched.sent, isFalse);
      expect(client.requests, hasLength(1));

      client.requests.clear();
      final untitled = await service.syncPlay(
        game: _game(title: '   ', ludopediaId: null),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );
      expect(untitled.notFound, isTrue);
      expect(client.requests, isEmpty);
    });

    test('search and /me failures abort before posting', () async {
      final searchClient = _FakeClient((_) => http.Response('{}', 401));
      final searchService = LudopediaPlaySyncService(
        service: LudopediaService(client: searchClient),
        settings: _settings(),
        integrationsSupported: true,
      );
      final searchResult = await searchService.syncPlay(
        game: _game(ludopediaId: null),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );
      expect(searchResult.status, LudopediaStatus.unauthorized);
      expect(searchResult.sent, isFalse);
      expect(searchClient.requests, hasLength(1));

      final meClient = _FakeClient((_) => http.Response('{}', 403));
      final meService = LudopediaPlaySyncService(
        service: LudopediaService(client: meClient),
        settings: _settings(),
        integrationsSupported: true,
      );
      final meResult = await meService.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );
      expect(meResult.status, LudopediaStatus.forbidden);
      expect(meResult.sent, isFalse);
      expect(meClient.requests.map((r) => r.url.path), ['/api/v1/me']);

      final noIdClient = _FakeClient((_) => _meResponse({'usuario': 'Vegeta'}));
      final noIdService = LudopediaPlaySyncService(
        service: LudopediaService(client: noIdClient),
        settings: _settings(),
        integrationsSupported: true,
      );
      final noIdResult = await noIdService.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );
      expect(noIdResult.status, LudopediaStatus.badResponse);
      expect(noIdClient.requests.map((r) => r.url.path), ['/api/v1/me']);

      final badMeClient = _FakeClient(
        (_) => http.Response('{"id_usuario":7}', 200),
      );
      final badMeService = LudopediaPlaySyncService(
        service: LudopediaService(client: badMeClient),
        settings: _settings(),
        integrationsSupported: true,
      );
      final badMeResult = await badMeService.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );
      expect(badMeResult.status, LudopediaStatus.badResponse);
    });

    test('post failures preserve their status', () async {
      for (final (status, expected) in [
        (401, LudopediaStatus.unauthorized),
        (403, LudopediaStatus.forbidden),
        (500, LudopediaStatus.networkError),
      ]) {
        final client = _FakeClient((request) {
          if (request.url.path == '/api/v1/me') return _meResponse();
          return http.Response('{}', status);
        });
        final service = LudopediaPlaySyncService(
          service: LudopediaService(client: client),
          settings: _settings(),
          integrationsSupported: true,
        );
        final result = await service.syncPlay(
          game: _game(),
          won: true,
          playedAt: DateTime(2026, 1, 2),
        );
        expect(result.status, expected);
        expect(result.sent, isFalse);
        expect(result.isOk, isFalse);
      }

      final broken = LudopediaPlaySyncService(
        service: LudopediaService(client: _BrokenClient()),
        settings: _settings(),
        integrationsSupported: true,
      );
      final brokenResult = await broken.syncPlay(
        game: _game(),
        won: true,
        playedAt: DateTime(2026, 1, 2),
      );
      expect(brokenResult.status, LudopediaStatus.networkError);
    });

    test('buildPlayPayload maps participants, owner and points', () {
      final payload = LudopediaPlaySyncService.buildPlayPayload(
        ludopediaGameId: 397,
        userId: 7,
        userName: 'Vegeta',
        playedAt: DateTime(2026, 3, 4),
        durationMs: 90 * 1000,
        players: const [
          LudopediaPlayPlayer(
            name: ' Ana ',
            points: 25,
            won: true,
            isOwner: true,
          ),
          LudopediaPlayPlayer(name: 'Beto', points: 999),
          LudopediaPlayPlayer(name: 'Cid', points: 1200),
          LudopediaPlayPlayer(name: 'Duda', points: -1000),
          LudopediaPlayPlayer(name: '  '),
          LudopediaPlayPlayer(name: 'Eva', points: -999),
        ],
      );

      expect(payload['dt_partida'], '2026-03-04');
      expect(payload['duracao'], 2);
      final players = (payload['jogadores'] as List).cast<Map>();
      expect(players, hasLength(5));
      expect(players[0], {
        'id_partida_jogador': 0,
        'nome': 'Ana',
        'id_usuario': 7,
        'fl_vencedor': 1,
        'vl_pontos': 25,
        'observacao': null,
      });
      expect(players[1]['nome'], 'Beto');
      expect(players[1]['id_usuario'], isNull);
      expect(players[1]['vl_pontos'], 999);
      expect(players[2]['vl_pontos'], isNull);
      expect(players[3]['vl_pontos'], isNull);
      expect(players[4]['nome'], 'Eva');
      expect(players[4]['vl_pontos'], -999);
      expect(players[4]['id_usuario'], isNull);
    });

    test(
      'buildPlayPayload maps user by name, appends user, handles blanks',
      () {
        final byName = LudopediaPlaySyncService.buildPlayPayload(
          ludopediaGameId: 1,
          userId: 7,
          userName: 'Vegeta',
          playedAt: DateTime(2026),
          durationMs: 0,
          players: const [
            LudopediaPlayPlayer(name: 'vegeta', points: 5, won: true),
            LudopediaPlayPlayer(name: 'Beto'),
          ],
        );
        expect(byName['duracao'], isNull);
        final namedPlayers = (byName['jogadores'] as List).cast<Map>();
        expect(namedPlayers, hasLength(2));
        expect(namedPlayers[0]['id_usuario'], 7);
        expect(namedPlayers[1]['id_usuario'], isNull);

        final appended = LudopediaPlaySyncService.buildPlayPayload(
          ludopediaGameId: 1,
          userId: 7,
          userName: '',
          playedAt: DateTime(2026),
          durationMs: 1436 * 60000,
          players: const [LudopediaPlayPlayer(name: 'Beto', won: true)],
        );
        expect(appended['duracao'], 1435);
        final appendedPlayers = (appended['jogadores'] as List).cast<Map>();
        expect(appendedPlayers, hasLength(2));
        expect(appendedPlayers[0]['nome'], 'Beto');
        expect(appendedPlayers[0]['id_usuario'], isNull);
        expect(appendedPlayers[1], {
          'id_partida_jogador': 0,
          'nome': 'Player',
          'id_usuario': 7,
          'fl_vencedor': 0,
          'vl_pontos': null,
          'observacao': null,
        });

        final ownerFallback = LudopediaPlaySyncService.buildPlayPayload(
          ludopediaGameId: 1,
          userId: 7,
          userName: 'Vegeta',
          playedAt: DateTime(2026),
          durationMs: 30 * 1000,
          players: const [
            LudopediaPlayPlayer(name: '  ', won: true, isOwner: true),
          ],
        );
        expect(ownerFallback['duracao'], 1);
        final fallbackPlayers = (ownerFallback['jogadores'] as List)
            .cast<Map>();
        expect(fallbackPlayers.single['nome'], 'Vegeta');
        expect(fallbackPlayers.single['id_usuario'], 7);
        expect(fallbackPlayers.single['fl_vencedor'], 1);

        final emptyNames = LudopediaPlaySyncService.buildPlayPayload(
          ludopediaGameId: 1,
          userId: 7,
          userName: 'Vegeta',
          playedAt: DateTime(2026),
          players: const [LudopediaPlayPlayer(name: '  ')],
        );
        final emptyPlayers = (emptyNames['jogadores'] as List).cast<Map>();
        expect(emptyPlayers, hasLength(1));
        expect(emptyPlayers.single['nome'], 'Vegeta');
        expect(emptyPlayers.single['id_usuario'], 7);
      },
    );
  });

  group('GameProvider play-sharing hook', () {
    Future<GameProvider> providerWith({
      LudopediaPlaySyncService? syncService,
      List<Game> games = const [],
    }) async {
      final repo = MockGameRepository();
      for (final game in games) {
        await repo.create(game);
      }
      final provider = GameProvider(
        repository: repo,
        playSyncService: syncService,
      );
      await provider.loadGames();
      return provider;
    }

    test('recordPlay stays local when sharing is not enabled', () async {
      final client = _FakeClient((_) => http.Response('{}', 200));
      final settings = _settings(enabled: false);
      final provider = await providerWith(
        games: [_game()],
        syncService: LudopediaPlaySyncService(
          service: LudopediaService(client: client),
          settings: settings,
          integrationsSupported: true,
        ),
      );

      await provider.recordPlay('g1', true, durationMs: 60000);
      await provider.pendingLudopediaPlaySync;

      expect(provider.games.single.wins, 1);
      expect(provider.games.single.totalPlays, 1);
      expect(provider.lastLudopediaPlaySyncResult!.isSkipped, isTrue);
      expect(client.requests, isEmpty);
    });

    test('recordPlay sends the stored game id after local success', () async {
      final client = _FakeClient((request) {
        if (request.url.path == '/api/v1/me') return _meResponse();
        return http.Response(jsonEncode({'id_partida': 12}), 200);
      });
      final provider = await providerWith(
        games: [_game()],
        syncService: LudopediaPlaySyncService(
          service: LudopediaService(client: client),
          settings: _settings(),
          integrationsSupported: true,
        ),
      );
      final before = provider.games.single.totalPlays;

      await provider.recordPlay('g1', false, durationMs: 120000);
      expect(provider.games.single.totalPlays, before + 1);
      expect(provider.pendingLudopediaPlaySync, isNotNull);
      await provider.pendingLudopediaPlaySync;

      expect(provider.lastLudopediaPlaySyncResult!.isOk, isTrue);
      expect(client.requests.map((r) => r.url.path), [
        '/api/v1/me',
        '/api/v1/partidas',
      ]);
      final body = _jsonBody(client.requests.last);
      expect(body['duracao'], 2);
      final player = (body['jogadores'] as List).single as Map;
      expect(player['id_usuario'], 7);
      expect(player['fl_vencedor'], 0);
    });

    test('recordPlay is not blocked by a slow Ludopedia request', () async {
      final gate = Completer<void>();
      final client = _DelayedClient(
        (request) => request.url.path == '/api/v1/me'
            ? _meResponse()
            : http.Response(jsonEncode({'id_partida': 1}), 200),
        gate.future,
      );
      final provider = await providerWith(
        games: [_game()],
        syncService: LudopediaPlaySyncService(
          service: LudopediaService(client: client),
          settings: _settings(),
          integrationsSupported: true,
        ),
      );

      await provider.recordPlay('g1', true);
      expect(provider.games.single.wins, 1);
      expect(provider.lastLudopediaPlaySyncResult, isNull);
      expect(provider.pendingLudopediaPlaySync, isNotNull);

      gate.complete();
      await provider.pendingLudopediaPlaySync;
      expect(provider.lastLudopediaPlaySyncResult!.isOk, isTrue);
    });

    test('recordScorePlay sends participants, scores and winner', () async {
      final client = _FakeClient((request) {
        if (request.url.path == '/api/v1/me') return _meResponse();
        return http.Response(jsonEncode({'id_partida': 13}), 200);
      });
      final provider = await providerWith(
        games: [_game()],
        syncService: LudopediaPlaySyncService(
          service: LudopediaService(client: client),
          settings: _settings(),
          integrationsSupported: true,
        ),
      );

      final recorded = await provider.recordScorePlay(
        gameId: 'g1',
        title: 'Catan',
        won: true,
        durationMs: 90000,
        players: const [
          LudopediaPlayPlayer(
            name: 'Ana',
            points: 25,
            won: true,
            isOwner: true,
          ),
          LudopediaPlayPlayer(name: 'Beto', points: 10),
        ],
      );
      await provider.pendingLudopediaPlaySync;

      expect(recorded, isNotNull);
      expect(recorded!.totalPlays, 1);
      expect(provider.lastLudopediaPlaySyncResult!.isOk, isTrue);
      final body = _jsonBody(client.requests.last);
      expect(body['jogo'], {'id_jogo': 397});
      final players = (body['jogadores'] as List).cast<Map>();
      expect(players, hasLength(2));
      expect(players[0]['nome'], 'Ana');
      expect(players[0]['id_usuario'], 7);
      expect(players[0]['fl_vencedor'], 1);
      expect(players[0]['vl_pontos'], 25);
      expect(players[1]['nome'], 'Beto');
      expect(players[1]['id_usuario'], isNull);
      expect(players[1]['fl_vencedor'], 0);
      expect(players[1]['vl_pontos'], 10);
    });

    test('web build never sends plays from GameProvider', () async {
      final client = _FakeClient((_) => http.Response('{}', 200));
      final provider = await providerWith(
        games: [_game()],
        syncService: LudopediaPlaySyncService(
          service: LudopediaService(client: client),
          settings: _settings(),
          integrationsSupported: false,
        ),
      );

      await provider.recordPlay('g1', true);
      await provider.pendingLudopediaPlaySync;

      expect(provider.games.single.wins, 1);
      expect(provider.lastLudopediaPlaySyncResult!.isSkipped, isTrue);
      expect(client.requests, isEmpty);
    });

    test('remote failure keeps local play and reports the failure', () async {
      final client = _FakeClient((request) {
        if (request.url.path == '/api/v1/me') return _meResponse();
        return http.Response('{}', 401);
      });
      final provider = await providerWith(
        games: [_game()],
        syncService: LudopediaPlaySyncService(
          service: LudopediaService(client: client),
          settings: _settings(),
          integrationsSupported: true,
        ),
      );

      await provider.recordPlay('g1', true);
      await provider.pendingLudopediaPlaySync;

      expect(provider.games.single.wins, 1);
      expect(provider.games.single.totalPlays, 1);
      final result = provider.lastLudopediaPlaySyncResult!;
      expect(result.status, LudopediaStatus.unauthorized);
      expect(result.sent, isFalse);
    });

    test('unexpected sync exceptions do not break local history', () async {
      final provider = await providerWith(
        games: [_game()],
        syncService: _ThrowingPlaySyncService(),
      );

      await provider.recordPlay('g1', true);
      await provider.pendingLudopediaPlaySync;

      expect(provider.games.single.wins, 1);
      expect(
        provider.lastLudopediaPlaySyncResult!.status,
        LudopediaStatus.networkError,
      );
    });

    test('recordPlay without a sync service keeps working', () async {
      final provider = await providerWith(games: [_game()]);
      await provider.recordPlay('g1', true);
      expect(provider.games.single.wins, 1);
      expect(provider.pendingLudopediaPlaySync, isNull);
      expect(provider.lastLudopediaPlaySyncResult, isNull);
    });
  });
}
