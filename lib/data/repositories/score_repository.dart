import '../database/database_helper.dart';
import '../models/score_session.dart';
import '../services/score_engine.dart';

class ScoreRepository {
  final DatabaseHelper _db;
  ScoreRepository({DatabaseHelper? databaseHelper})
    : _db = databaseHelper ?? DatabaseHelper.instance;

  Future<void> createSession(
    ScoreSession session,
    List<ScoreSessionPlayer> players,
  ) => _db.insertScoreSession(
    session.toMap(),
    players.map((p) => p.toMap()).toList(),
  );

  Future<List<ScoreSession>> getActiveSessions() async {
    final rows = await _db.getScoreSessions(status: 'active');
    return rows.map(ScoreSession.fromMap).toList();
  }

  /// Every session, newest first (drives the learned preset: the
  /// last setup used for a game).
  Future<List<ScoreSession>> getAllSessions() async {
    final rows = await _db.getScoreSessions();
    return rows.map(ScoreSession.fromMap).toList();
  }

  /// Finished sessions with their player snapshots (final totals and
  /// placements), newest first. This is the whole input for people
  /// profiles: no schema change, just aggregation over stored rows.
  /// Rounds are not loaded.
  Future<List<ScoreSessionDetail>> getFinishedHistory() async {
    final rows = await _db.getScoreSessions(status: 'finished');
    final history = <ScoreSessionDetail>[];
    for (final row in rows) {
      final session = ScoreSession.fromMap(row);
      final players = await _db.getScoreSessionPlayers(session.id);
      history.add(
        ScoreSessionDetail(
          session: session,
          players: players.map(ScoreSessionPlayer.fromMap).toList(),
          rounds: const [],
        ),
      );
    }
    history.sort((a, b) {
      final byFinished = (b.session.finishedAt ?? b.session.startedAt)
          .compareTo(a.session.finishedAt ?? a.session.startedAt);
      return byFinished != 0
          ? byFinished
          : b.session.startedAt.compareTo(a.session.startedAt);
    });
    return history;
  }

  Future<ScoreSessionDetail?> getSession(String id) async {
    final session = await _db.getScoreSession(id);
    if (session == null) return null;
    final players = await _db.getScoreSessionPlayers(id);
    final rounds = await _db.getScoreRounds(id);
    final entries = await _db.getScoreEntries(id);
    final byRound = <String, Map<String, int>>{};
    for (final e in entries) {
      byRound.putIfAbsent('${e['round_id']}', () => {})['${e['player_id']}'] =
          (e['points'] as num?)?.toInt() ?? 0;
    }
    return ScoreSessionDetail(
      session: ScoreSession.fromMap(session),
      players: players.map(ScoreSessionPlayer.fromMap).toList(),
      rounds: [
        for (final r in rounds)
          ScoreRound.fromMap(r, entries: byRound['${r['id']}'] ?? const {}),
      ],
    );
  }

  Future<void> addRound(String sessionId, Map<String, int> points) async {
    final detail = await getSession(sessionId);
    if (detail == null) throw StateError('score session not found');
    final number = detail.rounds.length + 1;
    final round = ScoreRound(
      id: '${sessionId}_round_$number',
      sessionId: sessionId,
      roundNumber: number,
      createdAt: DateTime.now(),
      entries: points,
    );
    await _db.insertScoreRound(round.toMap(), [
      for (final e in points.entries)
        {'round_id': round.id, 'player_id': e.key, 'points': e.value},
    ]);
  }

  Future<int> undoLastRound(String sessionId) =>
      _db.deleteLastScoreRound(sessionId);

  Future<void> finishSession(String sessionId) async {
    final detail = await getSession(sessionId);
    if (detail == null) return;
    final totals = ScoreEngine.totals(detail);
    final groupedTotals = <String, int>{};
    if (ScoreEngine.usesGroups(detail)) {
      for (final entry in ScoreEngine.groupEntries(detail)) {
        for (final player in entry.players) {
          groupedTotals[player.playerId] = entry.total;
        }
      }
    }
    final placements = ScoreEngine.placements(detail);
    final winners = ScoreEngine.winnerIds(detail);
    final finished = detail.session.copyWith(
      status: 'finished',
      winnerPlayerId: winners.length == 1 ? winners.first : null,
      finishedAt: DateTime.now(),
    );
    await _db.updateScoreSession(sessionId, finished.toMap(), [
      for (final p in detail.players)
        ScoreSessionPlayer(
          sessionId: p.sessionId,
          playerId: p.playerId,
          playerName: p.playerName,
          seatOrder: p.seatOrder,
          finalTotal: groupedTotals[p.playerId] ?? totals[p.playerId] ?? 0,
          placement: placements[p.playerId],
          eliminatedRound: p.eliminatedRound,
          groupIndex: p.groupIndex,
        ).toMap(),
    ]);
  }

  Future<void> abandonSession(String sessionId) async {
    final detail = await getSession(sessionId);
    if (detail == null) return;
    await _db.updateScoreSession(
      sessionId,
      detail.session
          .copyWith(status: 'abandoned', finishedAt: DateTime.now())
          .toMap(),
      const [],
    );
  }

  /// Links a finished session to the tracked game row created/resolved
  /// by the score keeper (no-op when the session does not exist).
  Future<void> linkGame(String sessionId, String gameId) async {
    final session = await _db.getScoreSession(sessionId);
    if (session == null) return;
    final updated = ScoreSession.fromMap(session).copyWith(gameId: gameId);
    await _db.updateScoreSession(sessionId, updated.toMap(), const []);
  }

  Future<int> deleteSession(String sessionId) =>
      _db.deleteScoreSession(sessionId);
}
