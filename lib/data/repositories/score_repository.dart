import '../database/database_helper.dart';
import '../models/game.dart';
import '../models/play_record.dart';
import '../models/score_session.dart';
import '../models/scoring_preset.dart';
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

  /// Every match that already happened (finished or abandoned) with
  /// player snapshots, newest first: the match-history listing.
  Future<List<ScoreSessionDetail>> getPastHistory() async {
    final history = <ScoreSessionDetail>[];
    for (final status in const ['finished', 'abandoned']) {
      final rows = await _db.getScoreSessions(status: status);
      for (final row in rows) {
        final session = ScoreSession.fromMap(row);
        final players = await _db.getScoreSessionPlayers(session.id);
        final audit = await _db.getScoreAudit(session.id);
        history.add(
          ScoreSessionDetail(
            session: session,
            players: players.map(ScoreSessionPlayer.fromMap).toList(),
            rounds: const [],
            audit: audit.map(ScoreAuditEntry.fromMap).toList(),
          ),
        );
      }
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

  /// Corrects which game a match represents: a free-form [title], or
  /// a collection game via [gameId] (null unlinks). History, ranking
  /// and people profiles all derive from the session row, so they
  /// reflect the edit immediately.
  Future<void> updateSessionGame(
    String sessionId, {
    required String title,
    String? gameId,
  }) async {
    final detail = await getSession(sessionId);
    if (detail == null) return;
    await editMatch(
      sessionId,
      title: title,
      gameId: gameId,
      date: detail.session.finishedAt ?? detail.session.startedAt,
      players: [
        for (final p in detail.players) (id: p.playerId, name: p.playerName),
      ],
      roundsPoints: [for (final r in detail.rounds) r.entries],
    );
  }

  /// Corrects a match after the fact: game, date, players (rename,
  /// add, remove) and points per round. Every change is recorded in
  /// the append-only audit trail (before -> after, when) in the same
  /// transaction; totals, placements and the winner are recomputed
  /// from the corrected rounds, so history, profiles and ranking
  /// follow. Returns the audit entries created (empty = no change).
  Future<List<ScoreAuditEntry>> editMatch(
    String sessionId, {
    required String title,
    String? gameId,
    String? judgeName,
    required DateTime date,
    required List<({String id, String name})> players,
    required List<Map<String, int>> roundsPoints,
    DateTime? now,
  }) async {
    final detail = await getSession(sessionId);
    if (detail == null) return const [];
    final changedAt = now ?? DateTime.now();
    final audit = <ScoreAuditEntry>[];
    var seq = 0;
    void record(String field, String before, String after) {
      if (before == after) return;
      audit.add(
        ScoreAuditEntry(
          id: 'audit-${changedAt.microsecondsSinceEpoch}-${seq++}',
          sessionId: sessionId,
          changedAt: changedAt,
          field: field,
          before: before,
          after: after,
        ),
      );
    }

    final session = detail.session;
    record('game', session.gameTitle, title.trim());
    final nextJudge = judgeName == null
        ? session.judgeName
        : (judgeName.trim().isEmpty ? null : judgeName.trim());
    record('judge', session.judgeName ?? '', nextJudge ?? '');
    final oldDate = session.finishedAt ?? session.startedAt;
    String day(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    record('date', day(oldDate), day(date));

    final oldById = {for (final p in detail.players) p.playerId: p};
    final newIds = {for (final p in players) p.id};
    for (final p in players) {
      final old = oldById[p.id];
      if (old == null) {
        record('player_added', '', p.name);
      } else {
        record('player', old.playerName, p.name);
      }
    }
    for (final old in detail.players) {
      if (!newIds.contains(old.playerId)) {
        record('player_removed', old.playerName, '');
      }
    }
    final nameOf = {
      for (final p in detail.players) p.playerId: p.playerName,
      for (final p in players) p.id: p.name,
    };
    for (var i = 0; i < roundsPoints.length; i++) {
      final oldEntries = i < detail.rounds.length
          ? detail.rounds[i].entries
          : const <String, int>{};
      for (final p in players) {
        final before = oldEntries[p.id];
        final after = roundsPoints[i][p.id] ?? 0;
        if (before != null && before != after) {
          record(
            'points',
            '${nameOf[p.id]} · R${i + 1}: $before',
            '${nameOf[p.id]} · R${i + 1}: $after',
          );
        }
      }
    }
    if (audit.isEmpty && session.gameId == gameId) return const [];

    final newPlayers = [
      for (var i = 0; i < players.length; i++)
        ScoreSessionPlayer(
          sessionId: sessionId,
          playerId: players[i].id,
          playerName: players[i].name,
          seatOrder: i,
          groupIndex: oldById[players[i].id]?.groupIndex,
          eliminatedRound: oldById[players[i].id]?.eliminatedRound,
          withdrawnRound: oldById[players[i].id]?.withdrawnRound,
        ),
    ];
    final newRounds = [
      for (var i = 0; i < roundsPoints.length; i++)
        ScoreRound(
          id: i < detail.rounds.length
              ? detail.rounds[i].id
              : '${sessionId}_round_${i + 1}',
          sessionId: sessionId,
          roundNumber: i + 1,
          createdAt: i < detail.rounds.length
              ? detail.rounds[i].createdAt
              : date,
          entries: {for (final p in players) p.id: roundsPoints[i][p.id] ?? 0},
        ),
    ];
    var updated = session.copyWith(
      gameTitle: title.trim(),
      gameId: gameId,
      clearGameId: gameId == null,
      judgeName: nextJudge,
      clearJudge: nextJudge == null,
      startedAt: session.status == 'active' ? date : session.startedAt,
      finishedAt: session.status == 'active' ? null : date,
      clearFinishedAt: session.status == 'active',
    );
    var finalPlayers = newPlayers;
    if (session.status == 'finished') {
      // Recompute from the edited rounds; an old tie-break pick no
      // longer applies once the table changes.
      final probe = ScoreSessionDetail(
        session: updated.copyWith(clearWinner: true),
        players: newPlayers,
        rounds: newRounds,
      );
      final totals = ScoreEngine.totals(probe);
      final groupedTotals = <String, int>{};
      if (ScoreEngine.usesGroups(probe)) {
        for (final entry in ScoreEngine.groupEntries(probe)) {
          for (final player in entry.players) {
            groupedTotals[player.playerId] = entry.total;
          }
        }
      }
      final placements = ScoreEngine.placements(probe);
      final winners = ScoreEngine.winnerIds(probe);
      updated = updated.copyWith(
        tieBreak: 'shared',
        winnerPlayerId: winners.length == 1 ? winners.first : null,
        clearWinner: winners.length != 1,
      );
      finalPlayers = [
        for (final p in newPlayers)
          ScoreSessionPlayer(
            sessionId: p.sessionId,
            playerId: p.playerId,
            playerName: p.playerName,
            seatOrder: p.seatOrder,
            finalTotal: groupedTotals[p.playerId] ?? totals[p.playerId] ?? 0,
            placement: placements[p.playerId],
            eliminatedRound: p.eliminatedRound,
            withdrawnRound: p.withdrawnRound,
            groupIndex: p.groupIndex,
          ),
      ];
    }
    await _db.applyScoreEdit(
      sessionId,
      updated.toMap(),
      finalPlayers.map((p) => p.toMap()).toList(),
      newRounds.map((r) => r.toMap()).toList(),
      [
        for (final round in newRounds)
          for (final e in round.entries.entries)
            {'round_id': round.id, 'player_id': e.key, 'points': e.value},
      ],
      audit.map((a) => a.toMap()).toList(),
    );
    if (session.status == 'finished') {
      await _syncPlayRecordAfterEdit(
        before: session,
        after: updated,
        players: finalPlayers,
        rounds: newRounds,
      );
    }
    return audit;
  }

  /// Bug fix (prints 1 Jan 2027): finishing a match writes a
  /// play_record + counters on the linked game, but editing the
  /// match's game afterwards only changed the session row — the
  /// collection/detail counters stayed on the old game and the new
  /// game never showed the play. Move the record (and counters,
  /// lastPlayed, win/loss) to follow the edit: game change, date
  /// change and a winner flip from corrected points all reflect.
  Future<void> _syncPlayRecordAfterEdit({
    required ScoreSession before,
    required ScoreSession after,
    required List<ScoreSessionPlayer> players,
    required List<ScoreRound> rounds,
  }) async {
    final oldGameId = before.gameId;
    final newGameId = after.gameId;
    final oldDate = before.finishedAt ?? before.startedAt;
    final newDate = after.finishedAt ?? after.startedAt;
    final gameChanged = oldGameId != newGameId;
    final dateChanged = oldDate != newDate;

    // The record written when the match finished: linked by
    // play_record_id when present, else the old game's record
    // closest to the finish moment.
    PlayRecord? record;
    if (oldGameId != null) {
      final rows = await _db.getPlayRecords(oldGameId);
      final records = rows.map(PlayRecord.fromMap).toList();
      for (final candidate in records) {
        if (before.playRecordId != null &&
            candidate.id == before.playRecordId) {
          record = candidate;
          break;
        }
      }
      if (record == null && records.isNotEmpty) {
        records.sort(
          (a, b) => a.playedAt
              .difference(oldDate)
              .abs()
              .compareTo(b.playedAt.difference(oldDate).abs()),
        );
        // Only claim a record plausibly written by this match
        // (same day); older manual plays stay untouched.
        if (records.first.playedAt.difference(oldDate).abs() <
            const Duration(days: 1)) {
          record = records.first;
        }
      }
    }

    // Outcome after the edit, from the owner's seat (same rule as
    // finishing: no owner at the table = neutral play).
    final ownerIds = {
      for (final row in await _db.getAllPlayers())
        if ((row['is_owner'] as num?)?.toInt() == 1) '${row['id']}',
    };
    final detail = ScoreSessionDetail(
      session: after,
      players: players,
      rounds: rounds,
    );
    final winnerIds = ScoreEngine.winnerIds(detail).toSet();
    final ownerAtTable = players.any((p) => ownerIds.contains(p.playerId));
    final bool? won = ownerAtTable ? winnerIds.any(ownerIds.contains) : null;

    if (!gameChanged && !dateChanged && record != null) {
      // Points-only edit: only a winner flip matters.
      if (won == null || !record.outcomeRecorded || record.won == won) {
        return;
      }
    }
    if (oldGameId == null && newGameId == null) return;
    if (!gameChanged && !dateChanged && record == null) return;

    if (record != null && oldGameId != null) {
      await _db.deletePlayRecord(record.id);
      await _adjustGameCounters(
        oldGameId,
        deltaPlays: -1,
        record: record,
        removedRecordId: record.id,
      );
    }
    if (newGameId != null) {
      final moved = PlayRecord(
        id: record?.id ?? 'play-edit-${after.id}',
        gameId: newGameId,
        won: won ?? record?.won ?? false,
        playedAt: newDate,
        durationMs: record?.durationMs,
        outcomeRecorded: won != null || (record?.outcomeRecorded ?? false),
      );
      await _db.insertPlayRecord(moved.toMap());
      await _adjustGameCounters(newGameId, deltaPlays: 1, record: moved);
      if (after.playRecordId != moved.id) {
        await _db.updateScoreSession(
          after.id,
          after.copyWith(playRecordId: moved.id).toMap(),
          const [],
        );
      }
    }
  }

  /// Applies a play +/-1 to a game's counters, keeping wins/losses,
  /// win rate and lastPlayed coherent with its remaining records.
  Future<void> _adjustGameCounters(
    String gameId, {
    required int deltaPlays,
    required PlayRecord record,
    String? removedRecordId,
  }) async {
    final row = await _db.getGameById(gameId);
    if (row == null) return;
    final game = Game.fromMap(row);
    var wins = game.wins;
    var losses = game.losses;
    if (record.outcomeRecorded) {
      if (record.won) {
        wins = (wins + deltaPlays).clamp(0, 1 << 30);
      } else {
        losses = (losses + deltaPlays).clamp(0, 1 << 30);
      }
    }
    final total = (game.totalPlays + deltaPlays).clamp(0, 1 << 30);
    DateTime? lastPlayed;
    if (deltaPlays > 0) {
      lastPlayed =
          game.lastPlayed == null || record.playedAt.isAfter(game.lastPlayed!)
          ? record.playedAt
          : game.lastPlayed;
    } else if (total == 0) {
      lastPlayed = null;
    } else {
      final remaining = (await _db.getPlayRecords(gameId))
          .map(PlayRecord.fromMap)
          .where((r) => r.id != removedRecordId)
          .toList();
      if (remaining.isNotEmpty &&
          (game.lastPlayed == null ||
              !record.playedAt.isBefore(game.lastPlayed!))) {
        remaining.sort((a, b) => b.playedAt.compareTo(a.playedAt));
        lastPlayed = remaining.first.playedAt;
      } else {
        lastPlayed = game.lastPlayed;
      }
    }
    await _db.updateGame(
      gameId,
      game
          .copyWith(
            totalPlays: total,
            wins: wins,
            losses: losses,
            winRate: game.calculateWinRateWith(wins, losses),
            lastPlayed: lastPlayed,
            updatedAt: DateTime.now(),
          )
          .toMap(),
    );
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
    final audit = await _db.getScoreAudit(id);
    return ScoreSessionDetail(
      session: ScoreSession.fromMap(session),
      players: players.map(ScoreSessionPlayer.fromMap).toList(),
      rounds: [
        for (final r in rounds)
          ScoreRound.fromMap(r, entries: byRound['${r['id']}'] ?? const {}),
      ],
      audit: audit.map(ScoreAuditEntry.fromMap).toList(),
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

  /// Marks a player as withdrawn from an active match. The round
  /// already in progress (if any) is where they stopped playing; new
  /// rounds skip them and they are no longer eligible to win.
  Future<void> withdrawPlayer(String sessionId, String playerId) async {
    final detail = await getSession(sessionId);
    if (detail == null || detail.session.status != 'active') return;
    final player = detail.players.where((p) => p.playerId == playerId);
    if (player.isEmpty || player.first.withdrawnRound != null) return;
    final updated = player.first.copyWith(
      withdrawnRound: detail.rounds.length + 1,
    );
    await _db.updateScoreSession(sessionId, detail.session.toMap(), [
      updated.toMap(),
    ]);
  }

  /// Tie-break continuation: withdraws every still-active player that
  /// is not in [keepPlayerIds], so only the tied leaders keep playing.
  Future<void> withdrawPlayersExcept(
    String sessionId,
    Set<String> keepPlayerIds,
  ) async {
    final detail = await getSession(sessionId);
    if (detail == null || detail.session.status != 'active') return;
    final nextRound = detail.rounds.length + 1;
    final updated = <ScoreSessionPlayer>[];
    for (final player in detail.players) {
      if (player.withdrawnRound != null) continue;
      if (keepPlayerIds.contains(player.playerId)) continue;
      updated.add(player.copyWith(withdrawnRound: nextRound));
    }
    if (updated.isEmpty) return;
    await _db.updateScoreSession(sessionId, detail.session.toMap(), [
      for (final player in updated) player.toMap(),
    ]);
  }

  /// Accumulates one finished turn for the average-turn result.
  Future<void> recordTurn(
    String sessionId,
    String playerId,
    Duration turn,
  ) async {
    final detail = await getSession(sessionId);
    if (detail == null) return;
    final player = detail.players.where((p) => p.playerId == playerId);
    if (player.isEmpty) return;
    final updated = player.first.copyWith(
      turnTotalMs: player.first.turnTotalMs + turn.inMilliseconds,
      turnCount: player.first.turnCount + 1,
    );
    await _db.updateScoreSession(sessionId, detail.session.toMap(), [
      updated.toMap(),
    ]);
  }

  /// Finishes the match. [winnerPlayerId] settles a tie explicitly
  /// (random draw); otherwise a sole leader wins and a tie stays shared.
  Future<void> finishSession(
    String sessionId, {
    DateTime? finishedAt,
    String? winnerPlayerId,
  }) async {
    final detail = await getSession(sessionId);
    if (detail == null) return;
    final finishedAtValue = finishedAt ?? DateTime.now();
    final probe = ScoreSessionDetail(
      session: detail.session.copyWith(
        status: 'finished',
        clearWinner: true,
        finishedAt: finishedAtValue,
      ),
      players: detail.players,
      rounds: detail.rounds,
    );
    final scoreWinners = ScoreEngine.winnerIds(probe);
    final settledByDraw =
        winnerPlayerId != null &&
        scoreWinners.length > 1 &&
        scoreWinners.contains(winnerPlayerId);
    final chosenWinner = settledByDraw
        ? winnerPlayerId
        : (scoreWinners.length == 1 ? scoreWinners.first : null);
    final finished = detail.session.copyWith(
      status: 'finished',
      tieBreak: settledByDraw ? 'random' : 'shared',
      winnerPlayerId: chosenWinner,
      clearWinner: chosenWinner == null,
      finishedAt: finishedAtValue,
    );
    final scoredDetail = ScoreSessionDetail(
      session: finished,
      players: detail.players,
      rounds: detail.rounds,
    );
    final totals = ScoreEngine.totals(scoredDetail);
    final groupedTotals = <String, int>{};
    if (ScoreEngine.usesGroups(scoredDetail)) {
      for (final entry in ScoreEngine.groupEntries(scoredDetail)) {
        for (final player in entry.players) {
          groupedTotals[player.playerId] = entry.total;
        }
      }
    }
    final placements = ScoreEngine.placements(scoredDetail);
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
          withdrawnRound: p.withdrawnRound,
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

  /// Saves a copy of a match hosted on another device into this
  /// device's history. [playerIdMap] maps host roster ids to this
  /// device's registered people (unmapped players keep the host id
  /// snapshot name). Only a match the HOST finished may be copied
  /// as finished; anything else is stored as-is without inventing
  /// an ending the host did not decide.
  Future<String> importSharedCopy(
    ScoreSessionDetail detail, {
    Map<String, String> playerIdMap = const {},
  }) async {
    final now = DateTime.now();
    final id = 'score-shared-${now.microsecondsSinceEpoch}';
    String mapId(String hostId) => playerIdMap[hostId] ?? hostId;
    final session = ScoreSession(
      id: id,
      gameTitle: detail.session.gameTitle,
      mode: detail.session.mode,
      targetScore: detail.session.targetScore,
      totalRounds: detail.session.totalRounds,
      tieBreak: detail.session.tieBreak,
      allowNegative: detail.session.allowNegative,
      scoringRule: detail.session.scoringRule,
      customCategories: detail.session.customCategories,
      trackTime: detail.session.trackTime,
      judgeName: detail.session.judgeName,
      status: detail.session.status,
      startedAt: detail.session.startedAt,
      finishedAt: detail.session.finishedAt,
    );
    await createSession(session, [
      for (final p in detail.players)
        ScoreSessionPlayer(
          sessionId: id,
          playerId: mapId(p.playerId),
          playerName: p.playerName,
          seatOrder: p.seatOrder,
          groupIndex: p.groupIndex,
          withdrawnRound: p.withdrawnRound,
        ),
    ]);
    for (final round in detail.rounds) {
      await addRound(id, {
        for (final e in round.entries.entries) mapId(e.key): e.value,
      });
    }
    if (detail.session.status == 'finished') {
      await finishSession(
        id,
        finishedAt: detail.session.finishedAt,
        winnerPlayerId: detail.session.winnerPlayerId,
      );
    }
    return id;
  }

  Future<List<ScoringPreset>> getUserPresets() async {
    final rows = await _db.getScoringPresets();
    final result = <ScoringPreset>[];
    for (final row in rows) {
      try {
        result.add(ScoringPreset.fromRowMap(row));
      } catch (_) {
        // Corrupt row never breaks the score setup screen.
      }
    }
    return result;
  }

  Future<void> saveUserPreset(ScoringPreset preset) async {
    await _db.upsertScoringPreset(preset.copyWith(builtIn: false).toRowMap());
  }

  Future<void> deleteUserPreset(String slug) async {
    await _db.deleteScoringPreset(slug);
  }
}
