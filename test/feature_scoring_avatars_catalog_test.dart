import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/services/cover_storage_service.dart';
import 'package:boardpocket/data/services/person_avatar_service.dart';
import 'package:boardpocket/data/services/score_engine.dart';
import 'package:boardpocket/data/services/score_rules.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/people_screen.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:boardpocket/presentation/widgets/catalog_download.dart';
import 'package:brotli/brotli.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _FakePlayers implements IPlayerRepository {
  final List<Player> items;
  _FakePlayers(this.items);
  @override
  Future<Player> create(Player player) async {
    items.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => items;
  @override
  Future<void> delete(String id) async => items.removeWhere((p) => p.id == id);
}

List<int> _br(String raw) => brotli.encode(utf8.encode(raw));

class _MemorySnapshotStore implements CatalogSnapshotStore {
  List<int>? fullBase;
  List<int>? index;
  CatalogSnapshotMeta? storedMeta;
  @override
  Future<CatalogSnapshotMeta?> meta() async => storedMeta;
  @override
  Future<List<int>?> readFullBase() async => fullBase;
  @override
  Future<List<int>?> readIndex() async => index;
  @override
  Future<void> save({
    required List<int> fullBase,
    required List<int> index,
    required CatalogSnapshotMeta meta,
  }) async {
    this.fullBase = fullBase;
    this.index = index;
    storedMeta = meta;
  }

  @override
  Future<void> delete() async {
    fullBase = null;
    index = null;
    storedMeta = null;
  }
}

class _MemoryOverlayStore implements CatalogOverlayStore {
  CatalogOverlay overlay = CatalogOverlay();
  @override
  Future<CatalogOverlay> load() async => overlay.copy();
  @override
  Future<void> save(CatalogOverlay o) async => overlay = o.copy();
}

class _ThrowingDownloadService extends CatalogBaseDownloadService {
  _ThrowingDownloadService(this.error)
    : super(
        client: MockClient((_) async => http.Response('', 500)),
        store: _MemorySnapshotStore(),
        overlayStore: _MemoryOverlayStore(),
      );
  final Object error;
  @override
  Future<CatalogBaseDownloadResult> download({
    void Function(int received, int total)? onProgress,
    CatalogDownloadCancel? cancel,
  }) => Future.error(error);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('card sum scoring rule', () {
    test('sums number cards, modifiers, x2 and Flip 7 bonus', () {
      expect(ScoreRules.scoreCards('3, 5, 12')!.points, 20);
      expect(ScoreRules.scoreCards('3, 5, 12, +4')!.points, 24);
      expect(ScoreRules.scoreCards('3, 5, 12, x2, +4')!.points, 44);
      expect(ScoreRules.scoreCards('0, 1, 3, 5, 7, 9, 12')!.points, 52);
      expect(ScoreRules.scoreCards('0, 1, 3, 5, 7, 9, 12, x2, +6')!.points, 95);
      expect(ScoreRules.scoreCards('3+5+12')!.points, 20);
      expect(ScoreRules.scoreCards('+8')!.points, 8);
      expect(ScoreRules.scoreCards('')!.points, 0);
      final bust = ScoreRules.scoreCards('3, 3, +10')!;
      expect(bust.bust, isTrue);
      expect(bust.points, 0);
      expect(ScoreRules.scoreCards('abc'), isNull);
    });

    test('fallback presets cover Catan and Flip 7 until catalog loads', () {
      expect(
        ScoreRules.fallbackPresetFor(title: 'Flipper7')!.rule,
        ScoreRule.cards,
      );
      expect(ScoreRules.fallbackPresetFor(slug: 'flip-7')!.target, 200);
      expect(
        ScoreRules.fallbackPresetFor(title: 'Catan')!.rule,
        ScoreRule.catan,
      );
      expect(ScoreRules.fallbackPresetFor(title: 'Catan')!.target, 10);
      expect(ScoreRules.fallbackPresetFor(title: 'Wingspan'), isNull);
      expect(ScoreRules.of(ScoreRule.cards).usesCardSum, isTrue);
    });
  });

  group('catalog scoring metadata', () {
    test(
      'parses scoring preset and aliases from full and index rows',
      () async {
        final full = CatalogGame.fromJson({
          'nome': 'Flip 7',
          'slug': 'flip-7',
          'apelidos': ['Flipper7', 'Flip7'],
          'placar': {'regra': 'cartas', 'meta': 200},
        });
        expect(full.scoringRule, ScoreRule.cards);
        expect(full.scoringTarget, 200);
        expect(full.aliases, ['Flipper7', 'Flip7']);

        final index = CatalogGame.fromIndexJson({
          'nome': 'Catan',
          'slug': 'catan',
          'placar': {'regra': 'catan', 'meta': 10},
        });
        expect(index.scoringRule, ScoreRule.catan);
        expect(index.scoringTarget, 10);

        final service = CatalogService(
          loader: () async => jsonEncode([
            {
              'nome': 'Catan',
              'slug': 'catan',
              'placar': {'regra': 'catan', 'meta': 10},
            },
            {
              'nome': 'Flip 7',
              'slug': 'flip-7',
              'apelidos': ['Flipper 7', 'Flipper7', 'Flip7'],
              'placar': {'regra': 'cartas', 'meta': 200},
            },
          ]),
        );
        await service.load();
        expect(service.search('flipper7').single.slug, 'flip-7');
        expect(service.findByTitle('flipper7')!.slug, 'flip-7');
        expect(
          service.findGame(slug: 'catan', title: 'Catan')!.scoringRule,
          ScoreRule.catan,
        );
      },
    );

    test('snapshot download falls back to the mirror when raw fails', () async {
      final full = _br('[{"nome":"Flip 7","slug":"flip-7"}]');
      final index = _br(
        '[{"nome":"Flip 7","slug":"flip-7","placar":{"regra":"cartas","meta":200}}]',
      );
      final manifest = {
        'catalog_version': 1,
        'schema': 1,
        'migrations': <dynamic>[],
        'snapshot': {
          'version': 1,
          'games': 1,
          'full_base': {
            'file': 'snapshot/games.json.br',
            'bytes': full.length,
            'sha256': sha256Hex(full),
          },
          'index': {
            'file': 'snapshot/index.json.br',
            'bytes': index.length,
            'sha256': sha256Hex(index),
          },
        },
      };
      final hosts = <String>[];
      final client = MockClient((request) async {
        hosts.add(request.url.host);
        if (request.url.host.contains('raw.githubusercontent')) {
          throw http.ClientException('blocked');
        }
        if (request.url.path.endsWith('manifest.json')) {
          return http.Response(jsonEncode(manifest), 200);
        }
        if (request.url.path.endsWith('games.json.br')) {
          return http.Response.bytes(full, 200);
        }
        if (request.url.path.endsWith('index.json.br')) {
          return http.Response.bytes(index, 200);
        }
        return http.Response('not found', 404);
      });
      final store = _MemorySnapshotStore();
      final result = await CatalogBaseDownloadService(
        client: client,
        store: store,
        overlayStore: _MemoryOverlayStore(),
      ).download();
      expect(result.meta.version, 1);
      expect(store.storedMeta!.games, 1);
      expect(
        hosts,
        containsAll(['raw.githubusercontent.com', 'cdn.jsdelivr.net']),
      );
    });
  });

  group('player avatars', () {
    test('model round-trips and clears avatar', () {
      final player = Player(
        id: 'p1',
        name: 'Ana',
        createdAt: DateTime(2026),
        avatar: 'https://robohash.org/abc?size=160x160',
      );
      final loaded = Player.fromMap(player.toMap());
      expect(loaded.avatar, player.avatar);
      expect(loaded.copyWith(avatar: null).avatar, isNull);
      expect(loaded.copyWith(name: 'Bia').avatar, player.avatar);
      expect(
        PersonAvatarService.randomAvatarUrl(random: null),
        startsWith('https://robohash.org/'),
      );
    });

    test('picked avatar is stored under avatars/ with relative path', () async {
      final docs = await Directory.systemTemp.createTemp('avatar_test');
      addTearDown(() => docs.delete(recursive: true));
      final service = CoverStorageService(documentsDir: () async => docs.path);
      final stored = await service.persistPickedAvatar(
        XFile.fromData(
          Uint8List.fromList([1, 2, 3]),
          name: 'ana.png',
          mimeType: 'image/png',
        ),
      );
      expect(stored, startsWith('avatars/'));
      expect(CoverStorageService.isRelativeImagePath(stored), isTrue);
      expect(
        await service.resolveRelativeImage(stored),
        '${docs.path}/$stored',
      );
    });

    test('provider persists and clears avatar', () async {
      final repo = _FakePlayers([
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      ]);
      final provider = PlayerProvider(repository: repo);
      await provider.loadPlayers();
      await provider.setAvatar(
        provider.players.single,
        'https://robohash.org/x?set=set3',
      );
      expect(provider.players.single.avatar, startsWith('https://robohash'));
      await provider.setAvatar(provider.players.single, '  ');
      expect(provider.players.single.avatar, isNull);
    });

    testWidgets('tapping a person avatar offers generated styles and gallery', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final playerProvider = PlayerProvider(
        repository: PlayerRepositoryForTest(helper),
      );
      final scoreProvider = ScoreProvider(
        repository: ScoreRepository(databaseHelper: helper),
      );
      await playerProvider.addPlayer('Ana');
      expect(playerProvider.players.single.avatar, isNotNull);
      await pumpTestApp(
        tester,
        const PeopleScreen(),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
            ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
          ],
          child: app,
        ),
        locale: const Locale('pt'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PersonAvatar), findsOneWidget);
      await tester.tap(find.byType(PersonAvatar));
      await tester.pumpAndSettle();
      expect(find.text('Avatar da pessoa'), findsOneWidget);
      expect(find.text('Avatar'), findsOneWidget);
      expect(find.text('Avatar de anime'), findsOneWidget);
      expect(find.text('Robohash'), findsOneWidget);
      expect(find.text('Escolher da galeria'), findsOneWidget);
      expect(find.text('Tirar foto'), findsOneWidget);
      await tester.tap(find.text('Avatar de anime'));
      await tester.pumpAndSettle();
      expect(playerProvider.players.single.avatar, isNotNull);
      await tester.tap(find.byType(PersonAvatar));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Robohash'));
      await tester.pumpAndSettle();
      expect(
        playerProvider.players.single.avatar,
        startsWith('https://robohash.org/'),
      );
      // Removing the photo goes back to the initial-letter avatar.
      await tester.tap(find.byType(PersonAvatar));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remover foto'));
      await tester.pumpAndSettle();
      expect(playerProvider.players.single.avatar, isNull);
    });

    test(
      'generates name-based person/anime PNG avatars with gender guess',
      () async {
        expect(PersonAvatarService.guessGender('Ana'), AvatarGender.female);
        expect(PersonAvatarService.guessGender('João'), AvatarGender.male);
        expect(PersonAvatarService.guessGender('Bruna'), AvatarGender.female);
        expect(PersonAvatarService.guessGender('Miguel'), AvatarGender.male);
        expect(PersonAvatarService.guessGender('Xyzzy'), isNull);

        final female = PersonAvatarService.generateAvatarPng(
          name: 'Ana',
          style: PersonAvatarStyle.person,
          gender: AvatarGender.female,
        );
        final male = PersonAvatarService.generateAvatarPng(
          name: 'João',
          style: PersonAvatarStyle.person,
          gender: AvatarGender.male,
        );
        final anime = PersonAvatarService.generateAvatarPng(
          name: 'Ana',
          style: PersonAvatarStyle.anime,
          gender: AvatarGender.female,
        );
        final decoded = img.decodeImage(female)!;
        expect(decoded.width, 256);
        expect(decoded.height, 256);
        expect(female, isNot(equals(male)));
        expect(female, isNot(equals(anime)));
        expect(
          PersonAvatarService.generateAvatarPng(
            name: 'Ana',
            style: PersonAvatarStyle.person,
            gender: AvatarGender.female,
          ),
          equals(female),
        );

        final dataUri = await PersonAvatarService.generateAvatar(
          name: 'Ana',
          style: PersonAvatarStyle.anime,
          storage: CoverStorageService(
            documentsDir: () async => throw StateError('no disk'),
          ),
        );
        expect(dataUri, startsWith('data:image/png;base64,'));
        final fallback = await PersonAvatarService.defaultAvatarForName(
          'Ana',
          storage: CoverStorageService(
            documentsDir: () async => throw StateError('no disk'),
          ),
        );
        expect(fallback, startsWith('data:image/png;base64,'));
      },
    );

    testWidgets('download card reports no connection only for network errors', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        Scaffold(
          body: CatalogBaseDownloadCard(
            service: _ThrowingDownloadService(http.ClientException('offline')),
          ),
        ),
        locale: const Locale('pt'),
      );
      await tester.tap(find.text('Baixar agora'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sem conexão'), findsOneWidget);
    });
  });

  group('game scoring in score keeper', () {
    testWidgets('Flip 7 presets card sum and computes the round from cards', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      final scoreProvider = ScoreProvider(repository: repo);
      final players = [
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      ];
      await pumpTestApp(
        tester,
        const ScoreScreen(),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => PlayerProvider(repository: _FakePlayers(players)),
            ),
            ChangeNotifierProvider(
              create: (_) => GameProvider(repository: MockGameRepository()),
            ),
            ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
          ],
          child: app,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana'));
      await tester.tap(find.text('Beto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Flip7');
      await tester.pumpAndSettle();
      expect(find.textContaining('Scoring preset'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      final cardsCard = find.byKey(const ValueKey('score-rule-cards'));
      await tester.scrollUntilVisible(
        cardsCard,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ListTile>(
              find.descendant(of: cardsCard, matching: find.byType(ListTile)),
            )
            .selected,
        isTrue,
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('score-cards-a')),
        '3, 5, 12, +4',
      );
      await tester.enterText(
        find.byKey(const ValueKey('score-cards-b')),
        '3, 3',
      );
      await tester.pump();
      expect(find.text('This round: 24'), findsOneWidget);
      expect(find.text('Bust'), findsOneWidget);
      await tester.ensureVisible(find.text('Add round').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add round').last);
      await tester.pumpAndSettle();

      final detail = scoreProvider.detail!;
      expect(detail.session.scoringRule, ScoreRule.cards);
      expect(ScoreEngine.totals(detail), {'a': 24, 'b': 0});
    });
  });
}

/// Helper matching PlayerRepository's update capability for avatar tests.
class PlayerRepositoryForTest
    implements IPlayerRepository, IPlayerUpdateRepository {
  PlayerRepositoryForTest(this._helper);
  final DatabaseHelper _helper;
  @override
  Future<Player> create(Player player) async {
    await _helper.insertPlayer(player.toMap());
    return player;
  }

  @override
  Future<List<Player>> getAll() async =>
      (await _helper.getAllPlayers()).map(Player.fromMap).toList();

  @override
  Future<void> delete(String id) async => _helper.deletePlayer(id);

  @override
  Future<void> update(Player player) async =>
      _helper.updatePlayer(player.id, player.toMap());
}
