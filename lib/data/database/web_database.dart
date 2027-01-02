import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/category_normalize.dart';
import 'database_interface.dart';

class WebDatabase
    implements
        DatabaseInterface,
        PlayRecordStore,
        PlayRecordBatchStore,
        PlayTransactionStore,
        ScoreStore,
        ScoreEditStore,
        PlayerUpdateStore,
        GameExpansionStore,
        ScoringPresetStore,
        MesaStore {
  /// Wishlist columns this schema knows (v8). Imports filter to these
  /// so backups from newer/older apps round-trip like on native.
  static const Set<String> wishlistColumns = {
    'id',
    'title',
    'image_path',
    'image_url',
    'price',
    'purchase_url',
    'players',
    'time',
    'tag',
    'category',
    'created_at',
    'current_price_cents',
    'target_price_cents',
    'price_history',
    'priority',
  };

  static Map<String, dynamic> filterWishlistRow(Map<dynamic, dynamic> row) {
    return Map<String, dynamic>.from(row)
      ..removeWhere((key, _) => !wishlistColumns.contains(key));
  }

  SharedPreferences? _prefs;
  final Map<String, List<Map<String, dynamic>>> _memoryStorage = {
    'games': [],
    'wishlist': [],
    'players': [],
    'play_records': [],
    'score_sessions': [],
    'score_session_players': [],
    'score_rounds': [],
    'score_entries': [],
    'score_presets': [],
    'score_audit': [],
    'game_expansions': [],
    'game_rules_custom': [],
    'scheduled_matches': [],
    'game_loans': [],
    'match_photos': [],
    'game_exits': [],
    'settings': [],
  };

  bool _initialized = false;
  Future<void>? _initFuture;

  /// P1-11: last encoded payload per pref key, so an unchanged
  /// collection is not rewritten; writes are serialized on
  /// [_writeChain] so overlapping saves cannot interleave.
  final Map<String, String> _lastEncoded = {};
  Future<void> _writeChain = Future.value();

  @override
  Future<String> getDatabasePath() async {
    throw Exception('Web storage does not have a path');
  }

  Future<void> _ensureInitialized() {
    if (_initialized) return Future.value();
    // P0-01: concurrent first calls share one initialization.
    return _initFuture ??= _initialize().catchError((Object e) {
      _initFuture = null;
      throw e;
    });
  }

  Future<void> _initialize() async {
    _prefs = await SharedPreferences.getInstance();
    _loadFromPrefs();
    _initialized = true;
  }

  static const Map<String, String> _prefKeys = {
    'games': 'games_data',
    'wishlist': 'wishlist_data',
    'players': 'players_data',
    'play_records': 'play_records_data',
    'score_presets': 'score_presets_data',
    'score_entries': 'score_entries_data',
    'score_rounds': 'score_rounds_data',
    'score_session_players': 'score_session_players_data',
    'score_sessions': 'score_sessions_data',
    'score_audit': 'score_audit_data',
    'game_expansions': 'game_expansions_data',
    'game_rules_custom': 'game_rules_custom_data',
    'scheduled_matches': 'scheduled_matches_data',
    'game_loans': 'game_loans_data',
    'match_photos': 'match_photos_data',
    'game_exits': 'game_exits_data',
  };

  /// P0-02: a corrupt key falls back to empty for that collection
  /// only, with a log — it must never break app startup.
  void _loadFromPrefs() {
    if (_prefs == null) return;
    for (final entry in _prefKeys.entries) {
      final raw = _prefs!.getString(entry.value);
      if (raw == null) continue;
      _lastEncoded[entry.value] = raw;
      try {
        final decoded = json.decode(raw);
        if (decoded is! List) {
          throw const FormatException('expected a JSON list');
        }
        _memoryStorage[entry.key] = decoded.map((e) {
          if (e is! Map) {
            throw const FormatException('expected JSON objects');
          }
          return entry.key == 'wishlist'
              ? filterWishlistRow(e)
              : Map<String, dynamic>.from(e);
        }).toList();
      } catch (e) {
        debugPrint('WebDatabase: corrupt ${entry.value}, starting empty: $e');
        _memoryStorage[entry.key] = [];
      }
    }
  }

  /// P0-02: persist only the collections that changed.
  /// P1-11: skip payloads identical to the last write, serialize
  /// concurrent saves, and surface persistence failure — the bool
  /// from setString (false on quota/storage errors) used to be
  /// ignored, silently losing data while the UI said "saved".
  Future<void> _saveCollections(Iterable<String> collections) {
    if (_prefs == null) return Future.value();
    final names = collections.toList();
    final write = _writeChain.then((_) async {
      for (final name in names) {
        final key = _prefKeys[name];
        if (key == null) continue;
        final encoded = json.encode(_memoryStorage[name]);
        if (_lastEncoded[key] == encoded) continue;
        final ok = await _prefs!.setString(key, encoded);
        if (!ok) {
          throw StateError('WebDatabase: failed to persist $key');
        }
        _lastEncoded[key] = encoded;
      }
    });
    // Keep the chain alive after a failure; the caller still sees it.
    _writeChain = write.catchError((_) {});
    return write;
  }

  Future<void> _saveToPrefs() => _saveCollections(_prefKeys.keys);

  /// P1-01: legacy rows may carry created_at as double/String/null;
  /// sorting must not throw and kill the whole list.
  static int _createdAt(Map<String, dynamic> row) =>
      _asMillis(row['created_at']);

  static int _playedAt(Map<String, dynamic> row) => _asMillis(row['played_at']);

  static int _asMillis(Object? value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  @override
  Future<String> insertGame(Map<String, dynamic> game) async {
    await _ensureInitialized();
    _memoryStorage['games']!.add(game);
    await _saveCollections(['games']);
    return game['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllGames() async {
    await _ensureInitialized();
    return List<Map<String, dynamic>>.from(_memoryStorage['games']!)
      ..sort((a, b) => _createdAt(b).compareTo(_createdAt(a)));
  }

  @override
  Future<List<Map<String, dynamic>>> searchGames(String query) async {
    await _ensureInitialized();
    return _memoryStorage['games']!
        .where(
          (g) =>
              '${g['title'] ?? ''}'.toLowerCase().contains(query.toLowerCase()),
        )
        .toList()
      ..sort((a, b) => _createdAt(b).compareTo(_createdAt(a)));
  }

  @override
  Future<List<Map<String, dynamic>>> getGamesByCategory(String category) async {
    await _ensureInitialized();
    return _memoryStorage['games']!
        .where((g) => sameCategory('${g['category'] ?? ''}', category))
        .toList()
      ..sort((a, b) => _createdAt(b).compareTo(_createdAt(a)));
  }

  @override
  Future<List<String>> getDistinctCategories() async {
    await _ensureInitialized();
    // P2-13: one chip per category, variants collapsed.
    return dedupeCategories(
      _memoryStorage['games']!.map((g) => '${g['category'] ?? ''}'),
    );
  }

  @override
  Future<Map<String, dynamic>?> getGameById(String id) async {
    await _ensureInitialized();
    try {
      return _memoryStorage['games']!.firstWhere((g) => g['id'] == id);
    } catch (e) {
      return null;
    }
  }

  @override
  Future<int> updateGame(String id, Map<String, dynamic> game) async {
    await _ensureInitialized();
    final index = _memoryStorage['games']!.indexWhere((g) => g['id'] == id);
    if (index >= 0) {
      _memoryStorage['games']![index] = {
        ..._memoryStorage['games']![index],
        ...game,
      };
      await _saveCollections(['games']);
      return 1;
    }
    return 0;
  }

  @override
  Future<int> deleteGame(String id) async {
    await _ensureInitialized();
    final initialLength = _memoryStorage['games']!.length;
    _memoryStorage['games']!.removeWhere((g) => g['id'] == id);
    _memoryStorage['play_records']!.removeWhere((r) => r['game_id'] == id);
    _memoryStorage['game_expansions']!.removeWhere((e) => e['game_id'] == id);
    _memoryStorage['game_loans']!.removeWhere((e) => e['game_id'] == id);
    _memoryStorage['game_exits']!.removeWhere((e) => e['game_id'] == id);
    final removed = initialLength - _memoryStorage['games']!.length;
    await _saveCollections([
      'games',
      'play_records',
      'game_expansions',
      'game_loans',
      'game_exits',
    ]);
    return removed > 0 ? 1 : 0;
  }

  @override
  Future<String> insertPlayRecord(Map<String, dynamic> record) async {
    await _ensureInitialized();
    _memoryStorage['play_records']!.add(record);
    await _saveCollections(['play_records']);
    return record['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getPlayRecords(String gameId) async {
    await _ensureInitialized();
    return _memoryStorage['play_records']!
        .where((r) => r['game_id'] == gameId)
        .toList()
      ..sort((a, b) => _playedAt(b).compareTo(_playedAt(a)));
  }

  /// P1-04: whole history at once, newest first.
  @override
  Future<List<Map<String, dynamic>>> getAllPlayRecords() async {
    await _ensureInitialized();
    return List<Map<String, dynamic>>.from(_memoryStorage['play_records']!)
      ..sort((a, b) => _playedAt(b).compareTo(_playedAt(a)));
  }

  @override
  Future<int> deletePlayRecord(String id) async {
    await _ensureInitialized();
    final before = _memoryStorage['play_records']!.length;
    _memoryStorage['play_records']!.removeWhere((r) => r['id'] == id);
    await _saveCollections(['play_records']);
    return before - _memoryStorage['play_records']!.length;
  }

  @override
  Future<String> insertWishlistItem(Map<String, dynamic> item) async {
    await _ensureInitialized();
    _memoryStorage['wishlist']!.add(item);
    await _saveCollections(['wishlist']);
    return item['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllWishlistItems() async {
    await _ensureInitialized();
    return List<Map<String, dynamic>>.from(_memoryStorage['wishlist']!)
      ..sort((a, b) => _createdAt(b).compareTo(_createdAt(a)));
  }

  @override
  Future<int> updateWishlistItem(String id, Map<String, dynamic> item) async {
    await _ensureInitialized();
    final index = _memoryStorage['wishlist']!.indexWhere((w) => w['id'] == id);
    if (index >= 0) {
      _memoryStorage['wishlist']![index] = {
        ..._memoryStorage['wishlist']![index],
        ...item,
      };
      await _saveCollections(['wishlist']);
      return 1;
    }
    return 0;
  }

  @override
  Future<int> deleteWishlistItem(String id) async {
    await _ensureInitialized();
    final initialLength = _memoryStorage['wishlist']!.length;
    _memoryStorage['wishlist']!.removeWhere((w) => w['id'] == id);
    final removed = initialLength - _memoryStorage['wishlist']!.length;
    await _saveCollections(['wishlist']);
    return removed > 0 ? 1 : 0;
  }

  @override
  Future<String> insertPlayer(Map<String, dynamic> player) async {
    await _ensureInitialized();
    _memoryStorage['players']!.add(player);
    await _saveCollections(['players']);
    return player['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPlayers() async {
    await _ensureInitialized();
    return List<Map<String, dynamic>>.from(_memoryStorage['players']!)
      ..sort((a, b) => _createdAt(b).compareTo(_createdAt(a)));
  }

  @override
  Future<int> deletePlayer(String id) async {
    await _ensureInitialized();
    final initialLength = _memoryStorage['players']!.length;
    _memoryStorage['players']!.removeWhere((p) => p['id'] == id);
    final removed = initialLength - _memoryStorage['players']!.length;
    await _saveCollections(['players']);
    return removed > 0 ? 1 : 0;
  }

  @override
  Future<int> updatePlayer(String id, Map<String, dynamic> player) async {
    await _ensureInitialized();
    final rows = _memoryStorage['players']!;
    final index = rows.indexWhere((p) => p['id'] == id);
    if (index < 0) return 0;
    // Only the roster row changes: score history keeps its snapshot.
    rows[index] = {...rows[index], ...player};
    await _saveCollections(['players']);
    return 1;
  }

  List<Map<String, dynamic>> _scoreRows(String name) =>
      List<Map<String, dynamic>>.from(_memoryStorage[name]!);

  @override
  Future<void> insertScoreSession(
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  ) async {
    await _ensureInitialized();
    _memoryStorage['score_sessions']!.add(session);
    _memoryStorage['score_session_players']!.addAll(players);
    await _saveCollections(['score_sessions', 'score_session_players']);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreSessions({String? status}) async {
    await _ensureInitialized();
    return _scoreRows('score_sessions')
        .where((r) => status == null || r['status'] == status)
        .toList()
      ..sort(
        (a, b) =>
            _asMillis(b['started_at']).compareTo(_asMillis(a['started_at'])),
      );
  }

  @override
  Future<Map<String, dynamic>?> getScoreSession(String id) async {
    await _ensureInitialized();
    for (final row in _memoryStorage['score_sessions']!) {
      if (row['id'] == id) return row;
    }
    return null;
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreSessionPlayers(
    String sessionId,
  ) async {
    await _ensureInitialized();
    return _scoreRows('score_session_players')
        .where((r) => r['session_id'] == sessionId)
        .toList()
      ..sort(
        (a, b) =>
            _asMillis(a['seat_order']).compareTo(_asMillis(b['seat_order'])),
      );
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreRounds(String sessionId) async {
    await _ensureInitialized();
    return _scoreRows('score_rounds')
        .where((r) => r['session_id'] == sessionId)
        .toList()
      ..sort(
        (a, b) =>
            _asMillis(a['round_number'])
                .compareTo(_asMillis(b['round_number'])),
      );
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreEntries(String sessionId) async {
    await _ensureInitialized();
    final roundIds = _memoryStorage['score_rounds']!
        .where((r) => r['session_id'] == sessionId)
        .map((r) => r['id'])
        .toSet();
    return _scoreRows('score_entries')
        .where((r) => roundIds.contains(r['round_id']))
        .toList();
  }

  @override
  Future<void> insertScoreRound(
    Map<String, dynamic> round,
    List<Map<String, dynamic>> entries,
  ) async {
    await _ensureInitialized();
    _memoryStorage['score_rounds']!.add(round);
    _memoryStorage['score_entries']!.addAll(entries);
    await _saveCollections(['score_rounds', 'score_entries']);
  }

  @override
  Future<int> deleteLastScoreRound(String sessionId) async {
    await _ensureInitialized();
    final rounds = await getScoreRounds(sessionId);
    if (rounds.isEmpty) return 0;
    final id = rounds.last['id'];
    _memoryStorage['score_entries']!.removeWhere((r) => r['round_id'] == id);
    _memoryStorage['score_rounds']!.removeWhere((r) => r['id'] == id);
    await _saveCollections(['score_rounds', 'score_entries']);
    return 1;
  }

  @override
  Future<void> updateScoreSession(
    String id,
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  ) async {
    await _ensureInitialized();
    final index = _memoryStorage['score_sessions']!.indexWhere(
      (r) => r['id'] == id,
    );
    if (index >= 0) {
      _memoryStorage['score_sessions']![index] = {
        ..._memoryStorage['score_sessions']![index],
        ...session,
      };
    }
    for (final player in players) {
      final i = _memoryStorage['score_session_players']!.indexWhere(
        (r) => r['session_id'] == id && r['player_id'] == player['player_id'],
      );
      if (i >= 0) {
        _memoryStorage['score_session_players']![i] = {
          ..._memoryStorage['score_session_players']![i],
          ...player,
        };
      }
    }
    await _saveCollections(['score_sessions', 'score_session_players']);
  }

  @override
  Future<int> deleteScoreSession(String id) async {
    await _ensureInitialized();
    final roundIds = _memoryStorage['score_rounds']!
        .where((r) => r['session_id'] == id)
        .map((r) => r['id'])
        .toSet();
    _memoryStorage['score_entries']!.removeWhere(
      (r) => roundIds.contains(r['round_id']),
    );
    _memoryStorage['score_rounds']!.removeWhere((r) => r['session_id'] == id);
    _memoryStorage['score_session_players']!.removeWhere(
      (r) => r['session_id'] == id,
    );
    _memoryStorage['score_audit']!.removeWhere((r) => r['session_id'] == id);
    _memoryStorage['match_photos']!.removeWhere((r) => r['session_id'] == id);
    final before = _memoryStorage['score_sessions']!.length;
    _memoryStorage['score_sessions']!.removeWhere((r) => r['id'] == id);
    await _saveCollections([
      'score_sessions',
      'score_session_players',
      'score_rounds',
      'score_entries',
      'score_audit',
      'match_photos',
    ]);
    return before - _memoryStorage['score_sessions']!.length;
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreAudit(String sessionId) async {
    await _ensureInitialized();
    return _scoreRows('score_audit')
        .where((r) => r['session_id'] == sessionId)
        .toList()
      ..sort(
        (a, b) =>
            _asMillis(a['changed_at']).compareTo(_asMillis(b['changed_at'])),
      );
  }

  @override
  Future<void> applyScoreEdit(
    String sessionId,
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
    List<Map<String, dynamic>> rounds,
    List<Map<String, dynamic>> entries,
    List<Map<String, dynamic>> audit,
  ) async {
    await _ensureInitialized();
    final snapshot = {
      for (final name in [
        'score_sessions',
        'score_session_players',
        'score_rounds',
        'score_entries',
        'score_audit',
      ])
        name: List<Map<String, dynamic>>.from(_memoryStorage[name]!),
    };
    try {
      final index = _memoryStorage['score_sessions']!.indexWhere(
        (r) => r['id'] == sessionId,
      );
      if (index >= 0) {
        _memoryStorage['score_sessions']![index] = {
          ..._memoryStorage['score_sessions']![index],
          ...session,
        };
      }
      final oldRoundIds = _memoryStorage['score_rounds']!
          .where((r) => r['session_id'] == sessionId)
          .map((r) => r['id'])
          .toSet();
      _memoryStorage['score_entries']!.removeWhere(
        (r) => oldRoundIds.contains(r['round_id']),
      );
      _memoryStorage['score_rounds']!.removeWhere(
        (r) => r['session_id'] == sessionId,
      );
      _memoryStorage['score_session_players']!.removeWhere(
        (r) => r['session_id'] == sessionId,
      );
      _memoryStorage['score_session_players']!.addAll(players);
      _memoryStorage['score_rounds']!.addAll(rounds);
      _memoryStorage['score_entries']!.addAll(entries);
      _memoryStorage['score_audit']!.addAll(audit);
      await _saveCollections(snapshot.keys.toList());
    } catch (_) {
      snapshot.forEach((name, rows) => _memoryStorage[name] = rows);
      rethrow;
    }
  }

  @override
  Future<String> insertGameExpansion(Map<String, dynamic> expansion) async {
    await _ensureInitialized();
    _memoryStorage['game_expansions']!.add(expansion);
    await _saveCollections(['game_expansions']);
    return expansion['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getGameExpansions(String gameId) async {
    await _ensureInitialized();
    return _memoryStorage['game_expansions']!
        .where((e) => e['game_id'] == gameId)
        .toList()
      ..sort(
        (a, b) =>
            _asMillis(a['created_at']).compareTo(_asMillis(b['created_at'])),
      );
  }

  @override
  Future<int> deleteGameExpansion(String id) async {
    await _ensureInitialized();
    final before = _memoryStorage['game_expansions']!.length;
    _memoryStorage['game_expansions']!.removeWhere((e) => e['id'] == id);
    await _saveCollections(['game_expansions']);
    return before - _memoryStorage['game_expansions']!.length;
  }

  @override
  Future<int> updateGameExpansion(Map<String, dynamic> expansion) async {
    await _ensureInitialized();
    final rows = _memoryStorage['game_expansions']!;
    final index = rows.indexWhere((e) => e['id'] == expansion['id']);
    if (index < 0) return 0;
    rows[index] = {...rows[index], ...expansion};
    await _saveCollections(['game_expansions']);
    return 1;
  }

  @override
  Future<void> upsertScoringPreset(Map<String, dynamic> preset) async {
    await _ensureInitialized();
    final slug = preset['slug']?.toString() ?? '';
    final index = _memoryStorage['game_rules_custom']!.indexWhere(
      (p) => p['slug']?.toString() == slug,
    );
    if (index >= 0) {
      _memoryStorage['game_rules_custom']![index] = preset;
    } else {
      _memoryStorage['game_rules_custom']!.add(preset);
    }
    await _saveCollections(['game_rules_custom']);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoringPresets() async {
    await _ensureInitialized();
    return List<Map<String, dynamic>>.from(_memoryStorage['game_rules_custom']!)
      ..sort(
        (a, b) =>
            _asMillis(a['updated_at']).compareTo(_asMillis(b['updated_at'])),
      );
  }

  @override
  Future<int> deleteScoringPreset(String slug) async {
    await _ensureInitialized();
    final before = _memoryStorage['game_rules_custom']!.length;
    _memoryStorage['game_rules_custom']!.removeWhere(
      (p) => p['slug']?.toString() == slug,
    );
    await _saveCollections(['game_rules_custom']);
    return before - _memoryStorage['game_rules_custom']!.length;
  }

  Future<void> _insertRow(String name, Map<String, dynamic> row) async {
    await _ensureInitialized();
    _memoryStorage[name]!.add(row);
    await _saveCollections([name]);
  }

  Future<List<Map<String, dynamic>>> _rows(
    String name, {
    bool Function(Map<String, dynamic>)? where,
    required String sortKey,
    bool descending = false,
  }) async {
    await _ensureInitialized();
    final rows =
        _memoryStorage[name]!
            .where((r) => where?.call(r) ?? true)
            .map((r) => Map<String, dynamic>.from(r))
            .toList()
          ..sort(
            (a, b) => descending
                ? _asMillis(b[sortKey]).compareTo(_asMillis(a[sortKey]))
                : _asMillis(a[sortKey]).compareTo(_asMillis(b[sortKey])),
          );
    return rows;
  }

  Future<int> _updateRow(
    String name,
    String id,
    Map<String, dynamic> row,
  ) async {
    await _ensureInitialized();
    final rows = _memoryStorage[name]!;
    final index = rows.indexWhere((r) => r['id'] == id);
    if (index < 0) return 0;
    rows[index] = {...rows[index], ...row};
    await _saveCollections([name]);
    return 1;
  }

  Future<int> _deleteRow(String name, String id) async {
    await _ensureInitialized();
    final before = _memoryStorage[name]!.length;
    _memoryStorage[name]!.removeWhere((r) => r['id'] == id);
    await _saveCollections([name]);
    return before - _memoryStorage[name]!.length;
  }

  @override
  Future<void> insertScheduledMatch(Map<String, dynamic> match) =>
      _insertRow('scheduled_matches', match);

  @override
  Future<List<Map<String, dynamic>>> getScheduledMatches() =>
      _rows('scheduled_matches', sortKey: 'scheduled_at');

  @override
  Future<int> updateScheduledMatch(String id, Map<String, dynamic> match) =>
      _updateRow('scheduled_matches', id, match);

  @override
  Future<int> deleteScheduledMatch(String id) =>
      _deleteRow('scheduled_matches', id);

  @override
  Future<void> insertGameLoan(Map<String, dynamic> loan) =>
      _insertRow('game_loans', loan);

  @override
  Future<List<Map<String, dynamic>>> getGameLoans({String? gameId}) => _rows(
    'game_loans',
    where: gameId == null ? null : (r) => r['game_id'] == gameId,
    sortKey: 'loaned_at',
    descending: true,
  );

  @override
  Future<int> updateGameLoan(String id, Map<String, dynamic> loan) =>
      _updateRow('game_loans', id, loan);

  @override
  Future<int> deleteGameLoan(String id) => _deleteRow('game_loans', id);

  @override
  Future<void> insertMatchPhoto(Map<String, dynamic> photo) =>
      _insertRow('match_photos', photo);

  @override
  Future<List<Map<String, dynamic>>> getMatchPhotos(String sessionId) => _rows(
    'match_photos',
    where: (r) => r['session_id'] == sessionId,
    sortKey: 'created_at',
  );

  @override
  Future<int> deleteMatchPhoto(String id) => _deleteRow('match_photos', id);

  @override
  Future<void> insertGameExit(Map<String, dynamic> exit) =>
      _insertRow('game_exits', exit);

  @override
  Future<List<Map<String, dynamic>>> getGameExits({String? gameId}) => _rows(
    'game_exits',
    where: gameId == null ? null : (r) => r['game_id'] == gameId,
    sortKey: 'exited_at',
    descending: true,
  );

  @override
  Future<int> updateGameExit(String id, Map<String, dynamic> exit) =>
      _updateRow('game_exits', id, exit);

  @override
  Future<int> deleteGameExit(String id) => _deleteRow('game_exits', id);

  @override
  Future<Map<String, dynamic>> exportAllData() async {
    await _ensureInitialized();
    return {
      'games': _memoryStorage['games'],
      'wishlist': _memoryStorage['wishlist'],
      'players': _memoryStorage['players'],
      'play_records': _memoryStorage['play_records'],
      'settings': [],
      'score_sessions': _memoryStorage['score_sessions'],
      'score_session_players': _memoryStorage['score_session_players'],
      'score_rounds': _memoryStorage['score_rounds'],
      'score_entries': _memoryStorage['score_entries'],
      'score_presets': _memoryStorage['score_presets'],
      'score_audit': _memoryStorage['score_audit'],
      'game_expansions': _memoryStorage['game_expansions'],
      'game_rules_custom': _memoryStorage['game_rules_custom'],
      'scheduled_matches': _memoryStorage['scheduled_matches'],
      'game_loans': _memoryStorage['game_loans'],
      'match_photos': _memoryStorage['match_photos'],
      'game_exits': _memoryStorage['game_exits'],
      'export_date': DateTime.now().toIso8601String(),
      'version': 1,
    };
  }

  @override
  Future<void> recordPlayAtomic(
    Map<String, dynamic> record,
    String gameId,
    Map<String, dynamic> updatedGame,
  ) async {
    await _ensureInitialized();
    // P0-04: apply both changes in memory, persist once, roll back
    // the in-memory state if persistence fails.
    final gamesSnapshot = List<Map<String, dynamic>>.from(
      _memoryStorage['games']!,
    );
    final recordsSnapshot = List<Map<String, dynamic>>.from(
      _memoryStorage['play_records']!,
    );
    try {
      _memoryStorage['play_records']!.add(record);
      final index = _memoryStorage['games']!.indexWhere(
        (g) => g['id'] == gameId,
      );
      if (index >= 0) {
        _memoryStorage['games']![index] = {
          ..._memoryStorage['games']![index],
          ...updatedGame,
        };
      }
      await _saveCollections(['games', 'play_records']);
    } catch (_) {
      _memoryStorage['games'] = gamesSnapshot;
      _memoryStorage['play_records'] = recordsSnapshot;
      rethrow;
    }
  }

  @override
  Future<int> deletePlayRecordAtomic(
    String recordId,
    String gameId,
    Map<String, dynamic> updatedGame,
  ) async {
    await _ensureInitialized();
    final gamesSnapshot = List<Map<String, dynamic>>.from(
      _memoryStorage['games']!,
    );
    final recordsSnapshot = List<Map<String, dynamic>>.from(
      _memoryStorage['play_records']!,
    );
    try {
      final before = _memoryStorage['play_records']!.length;
      _memoryStorage['play_records']!.removeWhere((r) => r['id'] == recordId);
      final removed = before - _memoryStorage['play_records']!.length;
      if (removed == 0) return 0;
      final index = _memoryStorage['games']!.indexWhere(
        (g) => g['id'] == gameId,
      );
      if (index >= 0) {
        _memoryStorage['games']![index] = {
          ..._memoryStorage['games']![index],
          ...updatedGame,
        };
      }
      await _saveCollections(['games', 'play_records']);
      return removed;
    } catch (_) {
      _memoryStorage['games'] = gamesSnapshot;
      _memoryStorage['play_records'] = recordsSnapshot;
      rethrow;
    }
  }

  @override
  Future<void> importAllData(Map<String, dynamic> data) async {
    await _ensureInitialized();
    // P0-02: validate EVERY section before touching current data;
    // a missing section means empty (atomic replace-all, like
    // native), an invalid section aborts with data untouched.
    final parsed = <String, List<Map<String, dynamic>>>{};
    for (final name in _prefKeys.keys) {
      final raw = data[name];
      if (raw == null) {
        parsed[name] = [];
        continue;
      }
      if (raw is! List) {
        throw FormatException('Backup section "$name" is not a list');
      }
      parsed[name] = raw.map((e) {
        if (e is! Map) {
          throw FormatException('Backup section "$name" has a non-object row');
        }
        return name == 'wishlist'
            ? filterWishlistRow(e)
            : Map<String, dynamic>.from(e);
      }).toList();
    }
    final snapshot = {
      for (final name in _prefKeys.keys)
        name: List<Map<String, dynamic>>.from(_memoryStorage[name]!),
    };
    try {
      for (final name in _prefKeys.keys) {
        _memoryStorage[name] = parsed[name]!;
      }
      await _saveToPrefs();
    } catch (_) {
      for (final name in _prefKeys.keys) {
        _memoryStorage[name] = snapshot[name]!;
      }
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    await _saveToPrefs();
  }
}
