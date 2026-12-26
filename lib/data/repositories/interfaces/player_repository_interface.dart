import '../../models/player.dart';

abstract class IPlayerRepository {
  Future<Player> create(Player player);
  Future<List<Player>> getAll();
  Future<void> delete(String id);
}

/// Optional capability: rename / owner-flag updates. Kept separate
/// so existing implementations and test doubles keep compiling;
/// [PlayerProvider] falls back to delete+create when absent.
abstract class IPlayerUpdateRepository {
  Future<void> update(Player player);
}
