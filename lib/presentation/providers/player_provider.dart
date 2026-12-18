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

  List<Player> get players => _players;
  String? get winner => _winner;
  bool get isDrawing => _isDrawing;

  Future<void> loadPlayers() async {
    _players = await _repository.getAll();
    notifyListeners();
  }

  Future<void> addPlayer(String name) async {
    final player = Player(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      createdAt: DateTime.now(),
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
    notifyListeners();

    Future.delayed(const Duration(seconds: 1), () {
      // Players may all have been deleted during the delay: dividing by
      // _players.length here used to crash.
      _winner = _players.isEmpty
          ? null
          : _players[_random.nextInt(_players.length)].name;
      _isDrawing = false;
      notifyListeners();
    });
  }

  void clearWinner() {
    _winner = null;
    notifyListeners();
  }
}
