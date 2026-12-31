import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/game_match_stats.dart';

ScoreSessionDetail _finished(
  String id, {
  String? gameId,
  String title = 'Catan',
  required List<(String, String, int, int)> players,
  int minutes = 30,
}) {
  final start = DateTime(2026, 12, 1, 20);
  return ScoreSessionDetail(
    session: ScoreSession(
      id: id,
      gameId: gameId,
      gameTitle: title,
      status: 'finished',
      startedAt: start,
      finishedAt: start.add(Duration(minutes: minutes)),
    ),
    players: [
      for (var i = 0; i < players.length; i++)
        ScoreSessionPlayer(
          sessionId: id,
          playerId: players[i].$1,
          playerName: players[i].$2,
          seatOrder: i,
          finalTotal: players[i].$3,
          placement: players[i].$4,
        ),
    ],
    rounds: const [],
  );
}

void main() {
  test('aggregates winners, matches and time for one game', () {
    final sessions = [
      _finished(
        's1',
        gameId: 'g1',
        players: [('a', 'Ana', 10, 1), ('b', 'Beto', 7, 2)],
        minutes: 20,
      ),
      _finished(
        's2',
        title: 'catan',
        players: [('a', 'Ana', 8, 2), ('b', 'Beto', 12, 1)],
        minutes: 40,
      ),
      _finished(
        's3',
        gameId: 'other',
        title: 'Azul',
        players: [('c', 'Caio', 20, 1)],
        minutes: 90,
      ),
    ];
    final records = [
      PlayRecord(
        id: 'p1',
        gameId: 'g1',
        won: true,
        playedAt: DateTime(2026, 12, 1),
        durationMs: 20 * 60 * 1000,
      ),
      PlayRecord(
        id: 'p2',
        gameId: 'g1',
        won: false,
        playedAt: DateTime(2026, 12, 2),
        durationMs: 40 * 60 * 1000,
      ),
    ];

    final stats = GameMatchStats.compute(
      gameId: 'g1',
      gameTitle: 'Catan',
      sessions: sessions,
      records: records,
    );

    expect(stats.matches.map((m) => m.session.id), ['s2', 's1']);
    expect(stats.finishedMatches, hasLength(2));
    expect(
      stats.topWinners.map((w) => w.playerName),
      containsAll(['Ana', 'Beto']),
    );
    expect(stats.topWinners.every((w) => w.wins == 1), isTrue);
    expect(stats.totalPlayTimeMs, 60 * 60 * 1000);
    expect(stats.averagePlayTimeMs, 30 * 60 * 1000);
    expect(stats.timedPlays, 2);
  });

  test('falls back to session duration when no dated play exists', () {
    final stats = GameMatchStats.compute(
      gameId: 'g1',
      gameTitle: 'Catan',
      sessions: [
        _finished(
          's1',
          gameId: 'g1',
          players: [('a', 'Ana', 10, 1)],
          minutes: 25,
        ),
      ],
      records: const [],
    );
    expect(stats.totalPlayTimeMs, 25 * 60 * 1000);
    expect(stats.averagePlayTimeMs, 25 * 60 * 1000);
  });
}
