import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/services/collection_share_service.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart'
    show SharePlatform;
import 'package:flutter_test/flutter_test.dart';

Game _game(String title, {int plays = 0, int wins = 0, int day = 1}) {
  final date = DateTime(2026, 12, day);
  return Game(
    id: title,
    title: title,
    players: '2-4',
    time: '60 min',
    category: 'Family',
    totalPlays: plays,
    wins: wins,
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  group('CollectionShareData', () {
    test('aggregates totals and caps covers at six, most played first', () {
      final games = [
        for (var i = 0; i < 8; i++)
          _game('Game $i', plays: i, wins: i ~/ 2, day: i + 1),
      ];
      final data = CollectionShareData.fromGames(games);

      expect(data.totalGames, 8);
      expect(data.totalPlays, 28);
      expect(data.totalWins, 12);
      expect(data.isEmpty, isFalse);
      expect(data.coverGames, hasLength(6));
      expect(data.coverGames.first.title, 'Game 7');
      expect(data.coverGames.last.title, 'Game 2');
    });

    test('ties on plays fall back to most recently added', () {
      final data = CollectionShareData.fromGames([
        _game('Old', day: 1),
        _game('New', day: 5),
      ]);
      expect(data.coverGames.first.title, 'New');
    });

    test('empty collection is flagged', () {
      final data = CollectionShareData.fromGames(const []);
      expect(data.isEmpty, isTrue);
      expect(data.totalGames, 0);
      expect(data.coverGames, isEmpty);
    });
  });

  group('share text', () {
    test('plural counts in en/pt/es', () {
      final data = CollectionShareData.fromGames([
        _game('Catan', plays: 3, wins: 2),
        _game('Dixit', plays: 1, wins: 0),
      ]);
      expect(
        data.shareText(AppLocalizations(const Locale('en'))),
        'My BoardPocket collection: 2 games, 4 plays and 2 wins! 🎲',
      );
      expect(
        data.shareText(AppLocalizations(const Locale('pt'))),
        'Minha coleção no BoardPocket: 2 jogos, 4 partidas e 2 vitórias! 🎲',
      );
      expect(
        data.shareText(AppLocalizations(const Locale('es'))),
        'Mi colección en BoardPocket: 2 juegos, 4 partidas y 2 victorias! 🎲',
      );
    });

    test('singular counts never pluralize', () {
      final data = CollectionShareData.fromGames([
        _game('Catan', plays: 1, wins: 1),
      ]);
      expect(
        data.shareText(AppLocalizations(const Locale('pt'))),
        'Minha coleção no BoardPocket: 1 jogo, 1 partida e 1 vitória! 🎲',
      );
      expect(
        data.shareText(AppLocalizations(const Locale('en'))),
        'My BoardPocket collection: 1 game, 1 play and 1 win! 🎲',
      );
    });
  });

  group('SharePlusGateway', () {
    // SharePlus.instance caches the platform on first access, so one
    // shared fake must serve every test in this group.
    final fake = _FakeSharePlatform();

    setUp(() {
      SharePlatform.instance = fake;
      fake.result = const ShareResult('', ShareResultStatus.dismissed);
      fake.params = null;
    });

    test('shares PNG bytes with caption and subject', () async {
      fake.result = const ShareResult('ok', ShareResultStatus.success);
      await const SharePlusGateway().sharePng(
        pngBytes: Uint8List.fromList([1, 2, 3]),
        text: 'legenda',
        subject: 'Compartilhar coleção',
      );
      expect(fake.params?.text, 'legenda');
      expect(fake.params?.subject, 'Compartilhar coleção');
      expect(fake.params?.files, hasLength(1));
      expect(fake.params?.files?.single.mimeType, 'image/png');
    });

    test('unavailable platform throws so caller can fall back', () async {
      fake.result = const ShareResult('', ShareResultStatus.unavailable);
      await expectLater(
        const SharePlusGateway().sharePng(
          pngBytes: Uint8List.fromList([1]),
          text: 'legenda',
          subject: 'assunto',
        ),
        throwsStateError,
      );
    });

    test('copyText writes to the clipboard', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      String? copied;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await const SharePlusGateway().copyText('legenda copiada');
      expect(copied, 'legenda copiada');
    });
  });
}

class _FakeSharePlatform extends SharePlatform {
  ShareResult result = const ShareResult('', ShareResultStatus.dismissed);
  ShareParams? params;

  @override
  Future<ShareResult> share(ShareParams params) async {
    this.params = params;
    return result;
  }
}
