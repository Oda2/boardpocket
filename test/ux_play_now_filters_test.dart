import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';

class _Repo implements IGameRepository {
  _Repo(this.games);
  final List<Game> games;
  @override
  Future<List<Game>> getAll() async => games;
  @override
  Future<List<String>> getCategories() async => ['Family'];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Game _g(
  String id, {
  int? min,
  int? max,
  int? mins,
  int plays = 0,
  DateTime? created,
  bool owned = true,
}) => Game(
  id: id,
  title: id,
  players: '',
  time: '',
  category: 'Family',
  minPlayers: min,
  maxPlayers: max,
  playTime: mins,
  totalPlays: plays,
  lastPlayed: plays > 0 ? DateTime.now() : null,
  isOwned: owned,
  createdAt: created ?? DateTime(2020),
  updatedAt: DateTime(2020),
);

void main() {
  test(
    'play-now filters combine players, time, never played, recent',
    () async {
      final p = GameProvider(
        repository: _Repo([
          _g('fits', min: 2, max: 6, mins: 45, created: DateTime.now()),
          _g('tooLong', min: 2, max: 6, mins: 180),
          _g('tooFew', min: 2, max: 3, mins: 30),
          _g(
            'played',
            min: 2,
            max: 6,
            mins: 30,
            plays: 2,
            created: DateTime.now(),
          ),
          _g('unknown'),
        ]),
      );
      await p.loadGames();
      p.setPlayerCount(5);
      expect(
        p.filteredGames.map((g) => g.id),
        containsAll(['fits', 'tooLong', 'played']),
      );
      expect(p.filteredGames.map((g) => g.id), isNot(contains('unknown')));
      p.setMaxMinutes(60);
      p.setNeverPlayedOnly(true);
      expect(p.filteredGames.map((g) => g.id), ['fits']);
      p.setRecentlyAddedOnly(true);
      expect(p.filteredGames.single.id, 'fits');
      expect(p.hasActiveFilter, isTrue);
      p.clearFilters();
      expect(p.filteredGames.length, 5);
      expect(p.hasActiveFilter, isFalse);
    },
  );

  test('friends games respect play-now filters', () async {
    final p = GameProvider(
      repository: _Repo([
        _g('mine', min: 1, max: 4, mins: 30),
        _g('friend', min: 4, max: 8, mins: 30, owned: false),
      ]),
    );
    await p.loadGames();
    p.setCategory(GameProvider.friendsCategory);
    p.setPlayerCount(6);
    expect(p.filteredGames.single.id, 'friend');
  });

  test('play-now strings exist in pt/en/es', () {
    for (final code in ['pt', 'en', 'es']) {
      final l = AppLocalizations(Locale(code));
      expect(l.whatToPlayNow, isNotEmpty);
      expect(l.upToMinutes(60), contains('60'));
      expect(l.gamesFound(3), contains('3'));
    }
  });
}
