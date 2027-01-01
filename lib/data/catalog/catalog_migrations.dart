import 'dart:convert';

import 'package:brotli/brotli.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/scoring_preset.dart';
import 'catalog_game.dart';
import 'sha256.dart';

export 'sha256.dart' show sha256Hex;

/// Online catalog migrations (see catalog/README.md).
///
/// The APK ships only the light search index (assets/database/
/// index.json). The full base (description + rules) is an optional
/// one-time download: a snapshot under `catalog/snapshot/` plus any
/// newer immutable numbered migrations under `catalog/`, served via
/// raw.githubusercontent.com. Updates are MANUAL: nothing here runs
/// on app start or in background; the only network calls happen from
/// explicit user actions (onboarding card, contextual invite, or
/// Settings → Catalog).
///
/// Applied migrations live in a small persisted overlay (upserted game
/// payloads, deleted slugs, renames) merged over the index/snapshot
/// by CatalogService. Applying is transactional: every migration is
/// downloaded, hash-checked and validated first, staged in memory, and
/// persisted in one write — any failure leaves the previous version
/// fully intact.

const catalogBaseUrl =
    'https://raw.githubusercontent.com/Oda2/boardpocket/main/catalog/';

/// CDN mirror tried when raw.githubusercontent.com is unreachable
/// (some networks/ISPs block it even while the device has internet).
const catalogFallbackBaseUrl =
    'https://cdn.jsdelivr.net/gh/Oda2/boardpocket@main/catalog/';
const catalogSchemaVersion = 1;
const _overlayKey = 'catalog_overlay_v1';
const _maxMigrationBytes = 2 * 1024 * 1024;
const _maxOpsPerMigration = 500;
final _slugPattern = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');

class CatalogOverlay {
  CatalogOverlay({
    this.version = 0,
    Map<String, Map<String, dynamic>>? upserts,
    Set<String>? deletes,
    Map<String, String>? renames,
    Map<String, Map<String, dynamic>>? ruleUpserts,
    Set<String>? ruleDeletes,
    this.updatedAt,
  }) : upserts = upserts ?? {},
       deletes = deletes ?? {},
       renames = renames ?? {},
       ruleUpserts = ruleUpserts ?? {},
       ruleDeletes = ruleDeletes ?? {};

  int version;
  final Map<String, Map<String, dynamic>> upserts;
  final Set<String> deletes;

  /// old slug -> new slug, for rewriting user references.
  final Map<String, String> renames;

  /// Scoring presets (`game_rules_custom`) updated or removed by
  /// catalog migrations (`upsert_rule`, `patch_rule`, `delete_rule`).
  final Map<String, Map<String, dynamic>> ruleUpserts;
  final Set<String> ruleDeletes;
  DateTime? updatedAt;

  CatalogOverlay copy() => CatalogOverlay(
    version: version,
    upserts: Map.of(upserts),
    deletes: Set.of(deletes),
    renames: Map.of(renames),
    ruleUpserts: Map.of(ruleUpserts),
    ruleDeletes: Set.of(ruleDeletes),
    updatedAt: updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'version': version,
    'upserts': upserts,
    'deletes': deletes.toList(),
    'renames': renames,
    if (ruleUpserts.isNotEmpty) 'rule_upserts': ruleUpserts,
    if (ruleDeletes.isNotEmpty) 'rule_deletes': ruleDeletes.toList(),
    'updated_at': updatedAt?.toIso8601String(),
  };

  static CatalogOverlay fromJson(Map<String, dynamic> json) => CatalogOverlay(
    version: (json['version'] as num?)?.toInt() ?? 0,
    upserts: {
      for (final e in ((json['upserts'] as Map?) ?? {}).entries)
        e.key.toString(): (e.value as Map).cast<String, dynamic>(),
    },
    deletes: {for (final e in ((json['deletes'] as List?) ?? [])) e.toString()},
    renames: {
      for (final e in ((json['renames'] as Map?) ?? {}).entries)
        e.key.toString(): e.value.toString(),
    },
    ruleUpserts: {
      for (final e in ((json['rule_upserts'] as Map?) ?? {}).entries)
        e.key.toString(): (e.value as Map).cast<String, dynamic>(),
    },
    ruleDeletes: {
      for (final e in ((json['rule_deletes'] as List?) ?? [])) e.toString(),
    },
    updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
  );
}

/// Persistence for the overlay. Injectable for tests.
abstract class CatalogOverlayStore {
  Future<CatalogOverlay> load();
  Future<void> save(CatalogOverlay overlay);
}

class SharedPrefsOverlayStore implements CatalogOverlayStore {
  @override
  Future<CatalogOverlay> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_overlayKey);
      if (raw == null || raw.isEmpty) return CatalogOverlay();
      return CatalogOverlay.fromJson(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      // Corrupt overlay = fall back to the seed, never block the app.
      return CatalogOverlay();
    }
  }

  @override
  Future<void> save(CatalogOverlay overlay) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_overlayKey, jsonEncode(overlay.toJson()));
  }
}

class ManifestMigration {
  const ManifestMigration({
    required this.version,
    required this.file,
    required this.bytes,
    required this.sha256,
    this.added = 0,
    this.updated = 0,
    this.deleted = 0,
    this.minAppVersion,
  });
  final int version;
  final String file;
  final int bytes;
  final String sha256;
  final int added, updated, deleted;
  final String? minAppVersion;
}

/// One downloadable snapshot file (full base or light index).
class ManifestSnapshotFile {
  const ManifestSnapshotFile({
    required this.file,
    required this.bytes,
    required this.sha256,
  });
  final String file;
  final int bytes;
  final String sha256;
}

/// Full-base snapshot published under `catalog/snapshot/`: the base
/// as of [version], so a fresh install downloads this plus only the
/// migrations after [version] (usually none). Regenerated at a
/// threshold (every 20 migrations), not per migration, so the repo
/// history does not accumulate a 5 MB binary per commit.
class ManifestSnapshot {
  const ManifestSnapshot({
    required this.version,
    required this.games,
    required this.fullBase,
    required this.index,
  });
  final int version;
  final int games;
  final ManifestSnapshotFile fullBase;
  final ManifestSnapshotFile index;

  int get totalBytes => fullBase.bytes + index.bytes;
}

class CatalogManifest {
  const CatalogManifest({
    required this.catalogVersion,
    required this.schema,
    required this.migrations,
    this.snapshot,
  });
  final int catalogVersion;
  final int schema;
  final List<ManifestMigration> migrations;

  /// Published full-base snapshot, when the repo carries one.
  final ManifestSnapshot? snapshot;

  static CatalogManifest parse(Map<String, dynamic> json) {
    final migrations = <ManifestMigration>[];
    for (final raw in (json['migrations'] as List? ?? [])) {
      final m = (raw as Map).cast<String, dynamic>();
      final file = m['file']?.toString() ?? '';
      // Allowlist: only migration files inside this repo's catalog/.
      if (!RegExp(r'^migrations/\d{4}\.json\.br$').hasMatch(file)) {
        throw FormatException('invalid migration file: $file');
      }
      migrations.add(
        ManifestMigration(
          version: (m['version'] as num).toInt(),
          file: file,
          bytes: (m['bytes'] as num?)?.toInt() ?? 0,
          sha256: m['sha256']?.toString() ?? '',
          added: (m['games_added'] as num?)?.toInt() ?? 0,
          updated: (m['games_updated'] as num?)?.toInt() ?? 0,
          deleted: (m['games_deleted'] as num?)?.toInt() ?? 0,
          minAppVersion: m['min_app_version']?.toString(),
        ),
      );
    }
    migrations.sort((a, b) => a.version.compareTo(b.version));
    return CatalogManifest(
      catalogVersion: (json['catalog_version'] as num?)?.toInt() ?? 0,
      schema: (json['schema'] as num?)?.toInt() ?? 1,
      migrations: migrations,
      snapshot: _parseSnapshot(json['snapshot']),
    );
  }

  static ManifestSnapshot? _parseSnapshot(Object? raw) {
    if (raw == null) return null;
    final snap = (raw as Map).cast<String, dynamic>();
    ManifestSnapshotFile file(String key, String expected) {
      final entry = (snap[key] as Map?)?.cast<String, dynamic>();
      final name = entry?['file']?.toString() ?? '';
      // Allowlist: only the two known snapshot files in this repo.
      if (name != expected) {
        throw FormatException('invalid snapshot file: $name');
      }
      return ManifestSnapshotFile(
        file: name,
        bytes: (entry?['bytes'] as num?)?.toInt() ?? 0,
        sha256: entry?['sha256']?.toString() ?? '',
      );
    }

    return ManifestSnapshot(
      version: (snap['version'] as num?)?.toInt() ?? 0,
      games: (snap['games'] as num?)?.toInt() ?? 0,
      fullBase: file('full_base', 'snapshot/games.json.br'),
      index: file('index', 'snapshot/index.json.br'),
    );
  }
}

/// What an update would do, shown to the user before downloading.
class CatalogUpdatePlan {
  const CatalogUpdatePlan({
    required this.fromVersion,
    required this.toVersion,
    required this.migrations,
    required this.added,
    required this.updated,
    required this.deleted,
    required this.downloadBytes,
    this.blockedByAppVersion,
  });
  final int fromVersion, toVersion, added, updated, deleted, downloadBytes;
  final List<ManifestMigration> migrations;

  /// Set when a pending migration needs a newer app; update stops
  /// before it (order is sacred, never skip).
  final String? blockedByAppVersion;
  bool get isUpToDate => migrations.isEmpty && blockedByAppVersion == null;
}

class CatalogUpdateException implements Exception {
  CatalogUpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

bool _versionAtLeast(String current, String minimum) {
  List<int> parts(String v) =>
      v.split('+').first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final a = parts(current), b = parts(minimum);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return true;
}

/// Validates one game payload from a migration. Throws on invalid.
void validateCatalogGamePayload(Map<String, dynamic> game) {
  final slug = game['slug']?.toString() ?? '';
  if (!_slugPattern.hasMatch(slug)) {
    throw FormatException('invalid slug: $slug');
  }
  if ((game['nome']?.toString() ?? '').trim().isEmpty) {
    throw FormatException('game $slug without name');
  }
  final cover = game['link_capa']?.toString() ?? '';
  if (cover.isNotEmpty && !cover.startsWith('https://')) {
    throw FormatException('game $slug cover must be https');
  }
  if (jsonEncode(game).length > 256 * 1024) {
    throw FormatException('game $slug payload too large');
  }
}

/// Validates one scoring preset payload from a catalog migration.
void validateCatalogRulePayload(Map<String, dynamic> rule) {
  final preset = ScoringPreset.fromJson(rule);
  if (jsonEncode(preset.toJson()).length > 64 * 1024) {
    throw FormatException('rule ${preset.slug} payload too large');
  }
}

/// Applies one decoded migration to [overlay] (staged copy).
/// Returns renames performed, for rewriting user references.
Map<String, String> applyMigrationOps(
  CatalogOverlay overlay,
  Map<String, dynamic> migration, {
  required int expectedVersion,
}) {
  final version = (migration['version'] as num?)?.toInt();
  if (version != expectedVersion) {
    throw FormatException('migration version $version != $expectedVersion');
  }
  if (((migration['schema'] as num?)?.toInt() ?? 1) > catalogSchemaVersion) {
    throw FormatException('migration schema newer than app');
  }
  final ops = migration['ops'] as List? ?? [];
  if (ops.length > _maxOpsPerMigration) {
    throw const FormatException('too many ops');
  }
  final renames = <String, String>{};
  for (final raw in ops) {
    final op = (raw as Map).cast<String, dynamic>();
    switch (op['op']) {
      case 'upsert':
        final game = (op['game'] as Map).cast<String, dynamic>();
        validateCatalogGamePayload(game);
        final slug = game['slug'].toString();
        overlay.upserts[slug] = game;
        overlay.deletes.remove(slug);
      case 'patch':
        final slug = op['slug']?.toString() ?? '';
        final base = overlay.upserts[slug];
        if (base == null) {
          throw FormatException('patch of unknown/seed game $slug');
        }
        final merged = {...base, ...(op['set'] as Map).cast<String, dynamic>()};
        validateCatalogGamePayload(merged);
        overlay.upserts[slug] = merged;
      case 'delete':
        final slug = op['slug']?.toString() ?? '';
        if (!_slugPattern.hasMatch(slug)) {
          throw FormatException('invalid delete slug $slug');
        }
        overlay.upserts.remove(slug);
        overlay.deletes.add(slug);
      case 'rename':
        final from = op['from']?.toString() ?? '';
        final to = op['to']?.toString() ?? '';
        if (!_slugPattern.hasMatch(from) || !_slugPattern.hasMatch(to)) {
          throw const FormatException('invalid rename slug');
        }
        final payload = overlay.upserts.remove(from);
        if (payload != null) {
          overlay.upserts[to] = {...payload, 'slug': to};
        }
        // Seed games keep identity via the rename map; CatalogService
        // rewrites the slug when merging, delete prevents resurrection.
        overlay.deletes.add(from);
        overlay.deletes.remove(to);
        overlay.renames[from] = to;
        renames[from] = to;
      case 'upsert_rule':
        final rule = (op['rule'] as Map).cast<String, dynamic>();
        final preset = ScoringPreset.fromJson(rule);
        validateCatalogRulePayload(rule);
        overlay.ruleUpserts[preset.slug] = rule;
        overlay.ruleDeletes.remove(preset.slug);
      case 'patch_rule':
        final slug = op['slug']?.toString() ?? '';
        final base = overlay.ruleUpserts[slug];
        if (base == null) {
          throw FormatException('patch of unknown rule $slug');
        }
        final merged = {...base, ...(op['set'] as Map).cast<String, dynamic>()};
        validateCatalogRulePayload(merged);
        overlay.ruleUpserts[slug] = merged;
      case 'delete_rule':
        final slug = op['slug']?.toString() ?? '';
        if (!_slugPattern.hasMatch(slug)) {
          throw FormatException('invalid delete rule slug $slug');
        }
        overlay.ruleUpserts.remove(slug);
        overlay.ruleDeletes.add(slug);
      default:
        throw FormatException('unknown op ${op['op']}');
    }
  }
  overlay.version = expectedVersion;
  return renames;
}

class CatalogUpdateService {
  CatalogUpdateService({
    http.Client? client,
    CatalogOverlayStore? store,
    this.appVersion = '0.0.0',
    this.baseUrl = catalogBaseUrl,
    this.fallbackBaseUrls = const [catalogFallbackBaseUrl],
    this._onRenames,
  }) : _client = client ?? http.Client(),
       _store = store ?? SharedPrefsOverlayStore();

  final http.Client _client;
  final CatalogOverlayStore _store;
  final String appVersion;
  final String baseUrl;
  final List<String> fallbackBaseUrls;
  final Future<void> Function(Map<String, String>)? _onRenames;

  Future<CatalogOverlay> currentOverlay() => _store.load();

  Iterable<String> get _baseUrls sync* {
    yield baseUrl;
    for (final fallback in fallbackBaseUrls) {
      if (fallback.isNotEmpty && fallback != baseUrl) yield fallback;
    }
  }

  /// GET [path] trying the primary base URL then mirrors. Network and
  /// HTTP failures move to the next base; the last error is surfaced
  /// when every mirror fails.
  Future<http.Response> _getFile(String path) async {
    Object? lastError;
    StackTrace? lastStack;
    for (final base in _baseUrls) {
      final url = '$base$path';
      try {
        final response = await _client
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 30));
        if (response.statusCode != 200) {
          throw CatalogUpdateException('$path HTTP ${response.statusCode}');
        }
        return response;
      } catch (e, stack) {
        lastError = e;
        lastStack = stack;
      }
    }
    Error.throwWithStackTrace(lastError!, lastStack!);
  }

  /// Downloads ONLY the manifest (KBs). Manual actions only.
  Future<CatalogManifest> fetchManifest() async {
    final response = await _getFile('manifest.json');
    final manifest = CatalogManifest.parse(
      (jsonDecode(response.body) as Map).cast<String, dynamic>(),
    );
    if (manifest.schema > catalogSchemaVersion) {
      throw CatalogUpdateException('catalog schema newer than app');
    }
    return manifest;
  }

  /// Manual check: downloads ONLY the manifest (KBs).
  Future<CatalogUpdatePlan> checkForUpdate() async {
    final overlay = await _store.load();
    return planFromManifest(await fetchManifest(), overlay.version);
  }

  /// Migrations pending after [fromVersion] in [manifest].
  CatalogUpdatePlan planFromManifest(
    CatalogManifest manifest,
    int fromVersion,
  ) {
    final pending = <ManifestMigration>[];
    String? blocked;
    for (final m in manifest.migrations) {
      if (m.version <= fromVersion) continue;
      if (m.version != fromVersion + pending.length + 1) {
        throw CatalogUpdateException('migration gap at ${m.version}');
      }
      if (m.minAppVersion != null &&
          !_versionAtLeast(appVersion, m.minAppVersion!)) {
        blocked = m.minAppVersion;
        break;
      }
      pending.add(m);
    }
    return CatalogUpdatePlan(
      fromVersion: fromVersion,
      toVersion: pending.isEmpty ? fromVersion : pending.last.version,
      migrations: pending,
      added: pending.fold(0, (s, m) => s + m.added),
      updated: pending.fold(0, (s, m) => s + m.updated),
      deleted: pending.fold(0, (s, m) => s + m.deleted),
      downloadBytes: pending.fold(0, (s, m) => s + m.bytes),
      blockedByAppVersion: blocked,
    );
  }

  /// Downloads, verifies and applies [plan] transactionally.
  /// [onProgress] receives (done, total) migration counts.
  Future<CatalogOverlay> applyUpdate(
    CatalogUpdatePlan plan, {
    void Function(int done, int total)? onProgress,
  }) async {
    final staged = (await _store.load()).copy();
    if (staged.version != plan.fromVersion) {
      throw CatalogUpdateException('catalog changed since check');
    }
    final allRenames = <String, String>{};
    var done = 0;
    for (final m in plan.migrations) {
      final response = await _getFile(m.file);
      final bytes = response.bodyBytes;
      if (bytes.length > _maxMigrationBytes ||
          (m.bytes > 0 && bytes.length != m.bytes)) {
        throw CatalogUpdateException('${m.file} size mismatch');
      }
      if (m.sha256.isNotEmpty && sha256Hex(bytes) != m.sha256) {
        throw CatalogUpdateException('${m.file} hash mismatch');
      }
      final decoded = brotli.decodeToString(bytes);
      final migration = (jsonDecode(decoded) as Map).cast<String, dynamic>();
      allRenames.addAll(
        applyMigrationOps(staged, migration, expectedVersion: m.version),
      );
      onProgress?.call(++done, plan.migrations.length);
    }
    staged.updatedAt = DateTime.now();
    await _store.save(staged); // single write = transaction commit
    if (allRenames.isNotEmpty) await _onRenames?.call(allRenames);
    return staged;
  }
}

/// Merges [overlay] over seed [games]: deletes removed, renames
/// re-slugged, upserts replace/add. Result name-sorted.
List<CatalogGame> mergeOverlay(
  List<CatalogGame> games,
  CatalogOverlay overlay,
) {
  if (overlay.version == 0 &&
      overlay.upserts.isEmpty &&
      overlay.deletes.isEmpty) {
    return games;
  }
  final bySlug = <String, CatalogGame>{};
  for (final game in games) {
    if (overlay.deletes.contains(game.slug)) {
      final renamedTo = overlay.renames[game.slug];
      if (renamedTo != null && !overlay.upserts.containsKey(renamedTo)) {
        bySlug[renamedTo] = CatalogGame(
          name: game.name,
          slug: renamedTo,
          descriptionEn: game.descriptionEn,
          descriptionPt: game.descriptionPt,
          rulesEn: game.rulesEn,
          rulesPt: game.rulesPt,
          playerCountLabel: game.playerCountLabel,
          playTimeLabel: game.playTimeLabel,
          designer: game.designer,
          bggId: game.bggId,
          year: game.year,
          country: game.country,
          coverUrl: game.coverUrl,
          originalLanguage: game.originalLanguage,
          verification: game.verification,
          aliases: game.aliases,
          scoringRule: game.scoringRule,
          scoringTarget: game.scoringTarget,
        );
      }
      continue;
    }
    bySlug[game.slug] = game;
  }
  for (final payload in overlay.upserts.values) {
    final game = CatalogGame.fromJson(payload);
    bySlug[game.slug] = game;
  }
  final result = bySlug.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return result;
}
