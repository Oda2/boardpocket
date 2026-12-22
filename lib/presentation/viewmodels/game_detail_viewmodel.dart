import '../../data/models/game.dart';
import '../../data/repositories/interfaces/game_repository_interface.dart';

class GameDetailViewModel {
  final IGameRepository _repository;
  final String gameId;

  Game? _game;
  bool _isLoading = false;
  bool _hasError = false;

  GameDetailViewModel({required this._repository, required this.gameId});

  Game? get game => _game;
  bool get isLoading => _isLoading;

  /// True when the last load failed. The raw exception is never
  /// exposed to the UI (P3-06); screens show a localized message.
  bool get hasError => _hasError;
  bool get hasGame => _game != null;

  Future<void> loadGame() async {
    _isLoading = true;
    _hasError = false;

    try {
      _game = await _repository.getById(gameId);
    } catch (_) {
      _hasError = true;
    } finally {
      _isLoading = false;
    }
  }

  Future<void> recordWin() async {
    if (_game == null) return;
    await _repository.recordPlay(gameId, true);
    await loadGame();
  }

  Future<void> recordLoss() async {
    if (_game == null) return;
    await _repository.recordPlay(gameId, false);
    await loadGame();
  }

  Future<void> deleteGame() async {
    await _repository.delete(gameId);
  }
}
