import 'package:material_ui/material_ui.dart';

import '../../data/models/player.dart';
import '../../data/models/score_rule.dart';
import '../../data/models/score_session.dart';
import '../../data/models/scoring_preset.dart';
import '../../data/repositories/score_repository.dart';

class ScoreProvider extends ChangeNotifier {
  final ScoreRepository _repository;
  ScoreProvider({ScoreRepository? repository})
    : _repository = repository ?? ScoreRepository();

  List<ScoreSession> activeSessions = [];

  /// Active matches with players/rounds, newest first: the Placar
  /// home card shows standings without opening the match.
  List<ScoreSessionDetail> activeDetails = [];

  /// Every session (any status), newest first: the source of the
  /// learned preset (last setup used for a game).
  List<ScoreSession> allSessions = [];

  /// Finished sessions with player snapshots, newest first: the
  /// input for people profiles and their stats.
  List<ScoreSessionDetail> history = [];

  /// Finished + abandoned matches with player snapshots, newest
  /// first: the full match-history listing.
  List<ScoreSessionDetail> pastHistory = [];
  ScoreSessionDetail? detail;

  /// User-defined scoring presets saved from the custom wizard step.
  List<ScoringPreset> customPresets = [];
  bool loading = false;
  static int _sequence = 0;

  Future<void> loadActive() async {
    activeSessions = await _repository.getActiveSessions();
    activeDetails = [
      for (final session in activeSessions)
        ?await _repository.getSession(session.id),
    ];
    allSessions = await _repository.getAllSessions();
    history = await _repository.getFinishedHistory();
    pastHistory = await _repository.getPastHistory();
    customPresets = await _repository.getUserPresets();
    notifyListeners();
  }

  /// The most recent non-abandoned setup for a game, matched by
  /// linked id first and by title (free-form names) as a fallback.
  ScoreSession? lastConfigFor({String? gameId, String? title}) {
    final needle = title?.trim().toLowerCase();
    for (final session in allSessions) {
      if (session.status == 'abandoned') continue;
      if (gameId != null && session.gameId == gameId) return session;
      if (needle != null &&
          needle.isNotEmpty &&
          session.gameTitle.trim().toLowerCase() == needle) {
        return session;
      }
    }
    return null;
  }

  /// Drops the currently open session (e.g. after viewing a past
  /// match read-only from a profile) without touching storage.
  void clearDetail() {
    if (detail == null) return;
    detail = null;
    notifyListeners();
  }

  Future<void> open(String id) async {
    loading = true;
    notifyListeners();
    detail = await _repository.getSession(id);
    loading = false;
    notifyListeners();
  }

  Future<String> create({
    required String title,
    required List<Player> players,
    required ScoreMode mode,
    int? target,
    String? gameId,
    ScoreRule scoringRule = ScoreRule.standard,
    List<ScoreCategory> customCategories = const [],
    CardInputMode cardInputMode = CardInputMode.inputOnly,
    Map<String, int> playerGroups = const {},
    bool trackTime = true,
    MatchTimerMode timerMode = MatchTimerMode.total,
    int? turnSeconds,
    String? judgeName,
  }) async {
    // Legacy callers only pass trackTime: false means no clock.
    final effectiveTimerMode = !trackTime && timerMode == MatchTimerMode.total
        ? MatchTimerMode.none
        : timerMode;
    final now = DateTime.now();
    final id = 'score-${now.microsecondsSinceEpoch}-${_sequence++}';
    final session = ScoreSession(
      id: id,
      gameId: gameId,
      gameTitle: title.trim().isEmpty ? 'Board game' : title.trim(),
      mode: mode,
      targetScore: mode == ScoreMode.free ? null : (target ?? 100),
      scoringRule: scoringRule,
      customCategories: scoringRule == ScoreRule.custom
          ? List.unmodifiable(customCategories)
          : const [],
      cardInputMode: cardInputMode,
      trackTime: effectiveTimerMode != MatchTimerMode.none,
      timerMode: effectiveTimerMode,
      turnSeconds: effectiveTimerMode == MatchTimerMode.turn
          ? turnSeconds
          : null,
      judgeName: (judgeName?.trim().isEmpty ?? true) ? null : judgeName!.trim(),
      startedAt: now,
    );
    await _repository.createSession(session, [
      for (var i = 0; i < players.length; i++)
        ScoreSessionPlayer(
          sessionId: id,
          playerId: players[i].id,
          playerName: players[i].name,
          seatOrder: i,
          groupIndex: playerGroups[players[i].id],
        ),
    ]);
    await open(id);
    await loadActive();
    return id;
  }

  Future<void> addRound(Map<String, int> points) async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.addRound(id, points);
    await open(id);
    await loadActive();
  }

  Future<void> undo() async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.undoLastRound(id);
    await open(id);
  }

  Future<void> finish({String? winnerPlayerId}) async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.finishSession(id, winnerPlayerId: winnerPlayerId);
    await open(id);
    await loadActive();
  }

  Future<void> recordTurn(String playerId, Duration turn) async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.recordTurn(id, playerId, turn);
    detail = await _repository.getSession(id);
    notifyListeners();
  }

  Future<void> withdrawPlayer(String playerId) async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.withdrawPlayer(id, playerId);
    await open(id);
    await loadActive();
  }

  /// Keeps only the tied leaders active so the match can continue in
  /// a smaller sudden-death table.
  Future<void> continueWithPlayers(Set<String> keepPlayerIds) async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.withdrawPlayersExcept(id, keepPlayerIds);
    await open(id);
    await loadActive();
  }

  Future<void> saveCustomPreset(ScoringPreset preset) async {
    customPresets = [
      for (final existing in customPresets)
        if (existing.slug != preset.slug) existing,
      preset,
    ];
    notifyListeners();
    await _repository.saveUserPreset(preset);
    customPresets = await _repository.getUserPresets();
    notifyListeners();
  }

  Future<void> deleteCustomPreset(String slug) async {
    await _repository.deleteUserPreset(slug);
    customPresets = await _repository.getUserPresets();
    notifyListeners();
  }

  Future<void> abandon() async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.abandonSession(id);
    detail = null;
    await loadActive();
    notifyListeners();
  }

  Future<void> rematch() async {
    final current = detail;
    if (current == null) return;
    await create(
      title: current.session.gameTitle,
      players: [
        for (final p in current.players)
          Player(id: p.playerId, name: p.playerName, createdAt: DateTime.now()),
      ],
      mode: current.session.mode,
      target: current.session.targetScore,
      gameId: current.session.gameId,
      scoringRule: current.session.scoringRule,
      customCategories: current.session.customCategories,
      cardInputMode: current.session.cardInputMode,
      trackTime: current.session.trackTime,
      timerMode: current.session.timerMode,
      turnSeconds: current.session.turnSeconds,
      judgeName: current.session.judgeName,
      playerGroups: {
        for (final p in current.players)
          if (p.groupIndex != null) p.playerId: p.groupIndex!,
      },
    );
  }

  /// Saves a copy of a host-finished shared match into history.
  Future<String> importSharedCopy(
    ScoreSessionDetail detail, {
    Map<String, String> playerIdMap = const {},
  }) async {
    final id = await _repository.importSharedCopy(
      detail,
      playerIdMap: playerIdMap,
    );
    await loadActive();
    return id;
  }

  /// Corrects which game a past (or current) match represents.
  Future<void> editSessionGame(
    String sessionId, {
    required String title,
    String? gameId,
  }) async {
    await _repository.updateSessionGame(
      sessionId,
      title: title,
      gameId: gameId,
    );
    if (detail?.session.id == sessionId) {
      detail = await _repository.getSession(sessionId);
    }
    await loadActive();
  }

  /// Deletes a past match entirely: it leaves history, people
  /// profiles and ranking (all derive from the stored sessions).
  Future<void> deleteMatch(String sessionId) async {
    await _repository.deleteSession(sessionId);
    if (detail?.session.id == sessionId) detail = null;
    await loadActive();
  }

  /// Corrects a match (game, date, players, points) keeping the
  /// audit trail; see ScoreRepository.editMatch.
  Future<void> editMatch(
    String sessionId, {
    required String title,
    String? gameId,
    String? judgeName,
    required DateTime date,
    required List<({String id, String name})> players,
    required List<Map<String, int>> roundsPoints,
  }) async {
    await _repository.editMatch(
      sessionId,
      title: title,
      gameId: gameId,
      judgeName: judgeName,
      date: date,
      players: players,
      roundsPoints: roundsPoints,
    );
    if (detail?.session.id == sessionId) {
      detail = await _repository.getSession(sessionId);
    }
    await loadActive();
  }

  /// Links the current session to a tracked game (e.g. a game played
  /// outside the collection created when the match finishes).
  Future<void> linkGame(String gameId) async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.linkGame(id, gameId);
    detail = await _repository.getSession(id);
    notifyListeners();
  }
}
