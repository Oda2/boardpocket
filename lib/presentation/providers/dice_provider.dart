import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';

/// Holds the dice selection and the roll history for the dice roller.
///
/// Kept out of the widget so the selection survives navigation inside the
/// Randomizer tab and so the rolling logic stays unit-testable.
class DiceProvider extends ChangeNotifier {
  final Random _random;

  DicePool _pool = const DicePool.empty();
  List<DieRoll> _lastRoll = const [];
  int _lastTotal = 0;
  bool _isRolling = false;
  bool _isShaking = false;
  int _rollNumber = 0;

  /// P1-09: a roll in flight owns a generation; changing the pool
  /// (or disposing) invalidates its pending result so overlapping
  /// animations never publish a roll for a pool that no longer exists.
  int _rollGeneration = 0;
  bool _disposed = false;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _rollGeneration++;
    super.dispose();
  }

  DiceProvider({Random? random}) : _random = random ?? Random();

  DicePool get pool => _pool;
  List<DieRoll> get lastRoll => _lastRoll;
  int get lastTotal => _lastTotal;
  bool get isRolling => _isRolling;
  bool get isShaking => _isShaking;
  int get rollNumber => _rollNumber;
  bool get canRoll => _pool.isNotEmpty && !_isRolling;

  void addDie(int sides) {
    if (_pool.countOf(sides) >= kMaxDicePerType) return;
    _pool = _pool.addOne(sides);
    _invalidateRoll();
    _clearResult();
    _safeNotify();
  }

  void removeDie(int sides) {
    _pool = _pool.removeOne(sides);
    _invalidateRoll();
    _clearResult();
    _safeNotify();
  }

  void setCount(int sides, int count) {
    _pool = _pool.withCount(sides, count);
    _invalidateRoll();
    _clearResult();
    _safeNotify();
  }

  void clearPool() {
    _pool = const DicePool.empty();
    _invalidateRoll();
    _clearResult();
    _safeNotify();
  }

  void _invalidateRoll() {
    _rollGeneration++;
    _isRolling = false;
    _isShaking = false;
  }

  /// Rolls the current pool and returns the individual dice.
  Future<List<DieRoll>> roll() async {
    // P1-09: overlapping rolls are ignored, not queued.
    if (_pool.isEmpty || _isRolling) return _lastRoll;

    final generation = ++_rollGeneration;
    final pool = _pool;
    _isRolling = true;
    _safeNotify();

    // Brief delay so the animation reads as a roll rather than a flicker.
    await Future<void>.delayed(const Duration(milliseconds: 350));

    // Pool changed (or provider disposed) mid-roll: discard.
    if (_disposed || generation != _rollGeneration) return _lastRoll;

    return _publishRoll(pool);
  }

  /// Starts the physical agitation that precedes a shake-triggered roll.
  /// The dice tumble as long as the device is shaken; [endShake] releases
  /// them and resolves the random result after a short settle.
  bool beginShake() {
    if (_pool.isEmpty || _isRolling) return false;
    _rollGeneration++;
    _isShaking = true;
    _isRolling = true;
    _safeNotify();
    return true;
  }

  /// Releases dice agitated by [beginShake] and publishes their result.
  Future<List<DieRoll>> endShake({
    Duration settle = const Duration(milliseconds: 380),
  }) async {
    if (!_isShaking) return _lastRoll;

    final generation = _rollGeneration;
    final pool = _pool;
    _isShaking = false;
    _safeNotify();

    await Future<void>.delayed(settle);
    if (_disposed || generation != _rollGeneration) return _lastRoll;

    return _publishRoll(pool);
  }

  /// Aborts an in-progress shake (for example when leaving the screen).
  void cancelShake() {
    if (!_isShaking) return;
    _invalidateRoll();
    _safeNotify();
  }

  List<DieRoll> _publishRoll(DicePool pool) {
    final rolls = pool.roll(_random);
    _lastRoll = rolls;
    _lastTotal = DicePool.totalOf(rolls);
    _rollNumber++;
    _isRolling = false;
    _isShaking = false;
    _safeNotify();
    return rolls;
  }

  void _clearResult() {
    if (_lastRoll.isEmpty && _lastTotal == 0) return;
    _lastRoll = const [];
    _lastTotal = 0;
  }
}
