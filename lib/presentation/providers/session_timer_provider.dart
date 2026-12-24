import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Holds the running play session for the dice/game screens.
///
/// Kept out of the widget so the timer survives navigating away and back, and
/// so the elapsed time derives from a [Stopwatch] instead of a tick counter.
///
/// While running, a periodic ticker notifies listeners so watchers repaint
/// with a fresh [elapsed] — previously the screen re-read a stale snapshot
/// and the display never advanced. The session is bound to a game id so
/// finishing it from another game's screen can't save the duration there.
class SessionTimerProvider extends ChangeNotifier {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _ticker;

  bool _started = false;
  String? _gameId;

  /// True once a session has been started and not reset.
  bool get hasSession => _started;

  bool get isRunning => _stopwatch.isRunning;

  Duration get elapsed => _stopwatch.elapsed;

  /// Game this session belongs to, when started from a game screen.
  String? get gameId => _gameId;

  bool hasSessionFor(String? gameId) => _started && _gameId == gameId;

  /// A session is in progress but belongs to a different game.
  bool hasSessionForOtherGame(String? gameId) =>
      _started && _gameId != null && _gameId != gameId;

  void start({String? gameId}) {
    // Starting on a different game discards the previous session instead
    // of silently carrying its elapsed time over.
    if (_started && gameId != null && _gameId != null && _gameId != gameId) {
      _stopwatch
        ..stop()
        ..reset();
    }
    if (gameId != null) _gameId = gameId;
    _started = true;
    _stopwatch.start();
    _syncTicker();
    notifyListeners();
  }

  void pause() {
    _stopwatch.stop();
    _syncTicker();
    notifyListeners();
  }

  /// Clears the session entirely.
  void reset() {
    _stopwatch
      ..stop()
      ..reset();
    _started = false;
    _gameId = null;
    _syncTicker();
    notifyListeners();
  }

  /// Stops and returns the finished duration, keeping the session visible
  /// until [reset] is called.
  Duration finish() {
    _stopwatch.stop();
    _syncTicker();
    notifyListeners();
    return _stopwatch.elapsed;
  }

  void _syncTicker() {
    _ticker?.cancel();
    _ticker = null;
    if (_stopwatch.isRunning) {
      // P1-10: the display only shows whole seconds, so a 1s tick
      // is enough; 250ms just repainted four times per visible change.
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => notifyListeners(),
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
