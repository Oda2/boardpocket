import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/score_engine.dart';

ScoreSessionDetail _groupDetail({
  String status = 'active',
  String? winnerPlayerId,
  bool lowest = false,
}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 'g1',
      gameTitle: 'Catan',
      status: status,
      mode: lowest ? ScoreMode.lowest : ScoreMode.target,
      targetScore: 10,
      winnerPlayerId: winnerPlayerId,
      startedAt: DateTime(2026),
      finishedAt: status == 'finished' ? DateTime(2026, 1, 1, 2) : null,
    ),
    players: const [
      ScoreSessionPlayer(
        sessionId: 'g1',
        playerId: 'a',
        playerName: 'Ana',
        seatOrder: 0,
        groupIndex: 1,
      ),
      ScoreSessionPlayer(
        sessionId: 'g1',
        playerId: 'b',
        playerName: 'Beto',
        seatOrder: 0,
        groupIndex: 2,
      ),
      ScoreSessionPlayer(
        sessionId: 'g1',
        playerId: 'c',
        playerName: 'Caio',
        seatOrder: 1,
        groupIndex: 1,
      ),
      ScoreSessionPlayer(
        sessionId: 'g1',
        playerId: 'd',
        playerName: 'Duda',
        seatOrder: 1,
        groupIndex: 2,
      ),
    ],
    rounds: [
      ScoreRound(
        id: 'r1',
        sessionId: 'g1',
        roundNumber: 1,
        createdAt: DateTime(2026),
        entries: const {'a': 6, 'c': 4, 'b': 5, 'd': 5},
      ),
    ],
  );
}

void main() {
  test('group entries with equal seat order sort by group index', () {
    final detail = _groupDetail();
    final entries = ScoreEngine.groupEntries(detail);
    expect(entries.map((e) => e.groupIndex), [1, 2]);
    expect(entries.map((e) => e.total), [10, 10]);
  });

  test('group tie lists all members of tied groups', () {
    final tied = ScoreEngine.tiedLeaderPlayerIds(_groupDetail());
    expect(tied, ['a', 'b', 'c', 'd']);

    final lowest = ScoreEngine.tiedLeaderPlayerIds(_groupDetail(lowest: true));
    expect(lowest, hasLength(4));

    final single = _groupDetail();
    final withPoints = ScoreSessionDetail(
      session: single.session,
      players: single.players,
      rounds: [
        ScoreRound(
          id: 'r1',
          sessionId: 'g1',
          roundNumber: 1,
          createdAt: DateTime(2026),
          entries: const {'a': 6, 'c': 4, 'b': 1, 'd': 1},
        ),
      ],
    );
    expect(ScoreEngine.tiedLeaderPlayerIds(withPoints), isEmpty);
  });

  test(
    'explicit tie-break winner promotes its group and demotes the other',
    () {
      final finished = _groupDetail(status: 'finished', winnerPlayerId: 'b');
      final placements = ScoreEngine.groupPlacements(finished);
      expect(placements['group:2'], 1);
      expect(placements['group:1'], 2);

      final playerPlacements = ScoreEngine.placements(finished);
      expect(playerPlacements['b'], 1);
      expect(playerPlacements['d'], 1);
      expect(playerPlacements['a'], 2);
      expect(ScoreEngine.winnerIds(finished), ['b']);
    },
  );
}
