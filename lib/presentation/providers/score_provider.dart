import 'package:material_ui/material_ui.dart';

import '../../data/models/player.dart';
import '../../data/models/score_rule.dart';
import '../../data/models/score_session.dart';
import '../../data/repositories/score_repository.dart';

class ScoreProvider extends ChangeNotifier {
  final ScoreRepository _repository;
  ScoreProvider({ScoreRepository? repository})
    : _repository = repository ?? ScoreRepository();

  List<ScoreSession> activeSessions = [];
  ScoreSessionDetail? detail;
  bool loading = false;
  static int _sequence = 0;

  Future<void> loadActive() async {
    activeSessions = await _repository.getActiveSessions();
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
  }) async {
    final now = DateTime.now();
    final id = 'score-${now.microsecondsSinceEpoch}-${_sequence++}';
    final session = ScoreSession(
      id: id,
      gameId: gameId,
      gameTitle: title.trim().isEmpty ? 'Flip7' : title.trim(),
      mode: mode,
      targetScore: mode == ScoreMode.free ? null : (target ?? 200),
      scoringRule: scoringRule,
      startedAt: now,
    );
    await _repository.createSession(session, [
      for (var i = 0; i < players.length; i++)
        ScoreSessionPlayer(
          sessionId: id,
          playerId: players[i].id,
          playerName: players[i].name,
          seatOrder: i,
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

  Future<void> finish() async {
    final id = detail?.session.id;
    if (id == null) return;
    await _repository.finishSession(id);
    await open(id);
    await loadActive();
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
    );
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
