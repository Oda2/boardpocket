import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/models/models.dart';
import '../../data/repositories/interfaces/player_repository_interface.dart';

class PlayerProvider extends ChangeNotifier {
  final IPlayerRepository _repository;

  PlayerProvider({required IPlayerRepository repository})
    : _repository = repository;

  List<Player> _players = [];
  String? _winner;
  bool _isDrawing = false;

  /// P1-02: stale loads are discarded; no notify after dispose.
  int _loadGeneration = 0;
  bool _disposed = false;

  /// P1-08: the draw delay is a cancellable timer, not a bare
  /// Future.delayed that fires (and notifies) after dispose.
  Timer? _drawTimer;

  /// P1-08: monotonic suffix so two players added in the same
  /// millisecond never share an id.
  static int _idSequence = 0;

  List<Player> get players => _players;
  String? get winner => _winner;
  bool get isDrawing => _isDrawing;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadGeneration++;
    _drawTimer?.cancel();
    super.dispose();
  }

  Future<void> loadPlayers() async {
    final generation = ++_loadGeneration;
    final players = await _repository.getAll();
    if (_disposed || generation != _loadGeneration) return;
    _players = players;
    _safeNotify();
  }

  Future<void> addPlayer(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final now = DateTime.now();
    final player = Player(
      id: '${now.microsecondsSinceEpoch}-${_idSequence++}',
      name: trimmed,
      createdAt: now,
    );
    await _repository.create(player);
    await loadPlayers();
  }

  Future<void> deletePlayer(String id) async {
    await _repository.delete(id);
    await loadPlayers();
  }

  final Random _random = Random();

  void drawWinner() {
    if (_players.isEmpty || _isDrawing) return;

    _isDrawing = true;
    _safeNotify();

    _drawTimer?.cancel();
    _drawTimer = Timer(const Duration(seconds: 1), () {
      if (_disposed) return;
      // Players may all have been deleted during the delay: dividing by
      // _players.length here used to crash.
      _winner = _players.isEmpty
          ? null
          : _players[_random.nextInt(_players.length)].name;
      _isDrawing = false;
      _safeNotify();
    });
  }

  void clearWinner() {
    _winner = null;
    _safeNotify();
  }
}
