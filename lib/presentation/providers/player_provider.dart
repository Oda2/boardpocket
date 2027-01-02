import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../data/repositories/interfaces/player_repository_interface.dart';
import '../../data/services/person_avatar_service.dart';

class PlayerProvider extends ChangeNotifier {
  final IPlayerRepository _repository;

  /// Generates an avatar for a newly added person (injectable for
  /// tests and alternative avatar providers).
  final Future<String?> Function(String name) _avatarGenerator;

  PlayerProvider({
    required IPlayerRepository repository,
    Future<String?> Function(String name)? avatarGenerator,
  }) : this._(
         repository,
         avatarGenerator ?? PersonAvatarService.defaultAvatarForName,
       );

  PlayerProvider._(this._repository, this._avatarGenerator);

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

  /// The person marked as "eu" (owner), whose avatar is the app
  /// profile photo in Settings.
  Player? get owner {
    for (final player in _players) {
      if (player.isOwner) return player;
    }
    return null;
  }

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
    String? avatar;
    try {
      avatar = await _avatarGenerator(trimmed);
    } catch (_) {
      // Avatar generation must never block adding a person.
    }
    final player = Player(
      id: '${now.microsecondsSinceEpoch}-${_idSequence++}',
      name: trimmed,
      createdAt: now,
      avatar: avatar,
    );
    await _repository.create(player);
    await loadPlayers();
  }

  Future<void> deletePlayer(String id) async {
    await _repository.delete(id);
    await loadPlayers();
  }

  Future<void> _persist(Player player) async {
    final repo = _repository;
    if (repo is IPlayerUpdateRepository) {
      await (repo as IPlayerUpdateRepository).update(player);
    } else {
      // Repositories without the update capability: replace the row
      // in place, preserving id/createdAt/owner carried by [player].
      await repo.delete(player.id);
      await repo.create(player);
    }
  }

  /// Renames a person in the roster. Past score sessions keep the
  /// name snapshot from when they were played.
  Future<void> renamePlayer(Player player, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == player.name) return;
    await _persist(player.copyWith(name: trimmed));
    await loadPlayers();
  }

  /// Sets (or clears, with null/empty) a person's avatar: a durable
  /// local path, remote URL (Robohash) or data URI.
  Future<void> setAvatar(Player player, String? avatar) async {
    final trimmed = avatar?.trim();
    final value = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    if (player.avatar == value) return;
    await _persist(player.copyWith(avatar: value));
    await loadPlayers();
  }

  /// Marks (or unmarks) [player] as the owner ("sou eu"). Marking
  /// clears the flag from whoever held it: there is at most one.
  Future<void> setOwner(Player player, bool isOwner) async {
    if (isOwner) {
      for (final other in _players) {
        if (other.id != player.id && other.isOwner) {
          await _persist(other.copyWith(isOwner: false));
        }
      }
    }
    if (player.isOwner != isOwner) {
      await _persist(player.copyWith(isOwner: isOwner));
    }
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
