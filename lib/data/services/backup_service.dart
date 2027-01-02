import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../database/database_helper.dart';
import '../database/database_interface.dart';
import '../repositories/settings_repository.dart';
import 'cover_storage_service.dart';
import 'platform_files.dart';

/// Outcome of a backup import (P0-03): cancelling, an invalid file
/// and a real failure are different things and the UI says so.
enum BackupImportResult { imported, cancelled, invalid, failed }

/// Counts shown to the user before an import replaces their data.
class BackupSummary {
  final int games;
  final int wishlist;
  final int players;
  final int playRecords;

  const BackupSummary({
    required this.games,
    required this.wishlist,
    required this.players,
    required this.playRecords,
  });
}

/// Thrown when a backup file does not match the expected format.
class InvalidBackupException implements Exception {
  final String message;
  const InvalidBackupException(this.message);

  @override
  String toString() => 'InvalidBackupException: $message';
}

class BackupService {
  final DatabaseInterface? _dbOverride;
  final SettingsRepository _settings;

  DatabaseInterface get _db => _dbOverride ?? DatabaseHelper.instance;

  final CoverStorageService _images;

  BackupService({
    DatabaseInterface? db,
    SettingsRepository? settings,
    CoverStorageService? avatars,
  }) : _dbOverride = db,
       _settings = settings ?? SettingsRepository(),
       _images = avatars ?? CoverStorageService();

  /// P2-03: top-level backup key for the user display name, which
  /// lives in SharedPreferences (not in the database sections).
  /// Backups written before this key existed simply lack it; on
  /// import that means "keep the current name", never clear it.
  static const String userNameKey = 'user_name';

  /// Backup format version this app writes and can read.
  static const int supportedVersion = 1;

  static const List<String> _sections = [
    'games',
    'wishlist',
    'players',
    'play_records',
    'settings',
  ];

  /// Local avatar files (`avatars/<file>`) only exist on this
  /// device: embed their bytes as data URIs in the backup so a
  /// restore elsewhere keeps the photo instead of a broken path.
  Future<void> _embedAvatars(Map<String, dynamic> data) async {
    final players = data['players'];
    if (players is! List) return;
    for (final row in players) {
      if (row is! Map) continue;
      final avatar = row['avatar']?.toString();
      if (avatar == null || !CoverStorageService.isRelativeAvatarPath(avatar)) {
        continue;
      }
      final bytes = await _images.readRelativeAvatar(avatar);
      if (bytes == null) {
        row['avatar'] = null; // missing file: honest empty, not broken path
        continue;
      }
      final mime = avatar.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';
      row['avatar'] = 'data:$mime;base64,${base64Encode(bytes)}';
    }
  }

  /// Inverse of [_embedAvatars] on import: data-URI avatars are
  /// written to this device's durable storage; legacy relative
  /// paths from another device have no file here and are cleared.
  Future<void> _restoreAvatars(Map<String, dynamic> data) async {
    final players = data['players'];
    if (players is! List) return;
    for (final row in players) {
      if (row is! Map) continue;
      final avatar = row['avatar']?.toString();
      if (avatar == null) continue;
      if (CoverStorageService.isRelativeAvatarPath(avatar)) {
        final bytes = await _images.readRelativeAvatar(avatar);
        if (bytes == null) row['avatar'] = null;
        continue;
      }
      row['avatar'] = await _images.restoreAvatarValue(avatar);
    }
  }

  /// Local cover files (`covers/<file>`) only exist on this device:
  /// embed their bytes as data URIs in the backup so restoring on
  /// another device keeps the cover offline instead of a broken path.
  Future<void> _embedCovers(Map<String, dynamic> data) async {
    for (final section in const ['games', 'wishlist']) {
      final rows = data[section];
      if (rows is! List) continue;
      for (final row in rows) {
        if (row is! Map) continue;
        final imagePath = row['image_path']?.toString();
        if (imagePath == null ||
            !CoverStorageService.isRelativeCoverPath(imagePath)) {
          continue;
        }
        final bytes = await _images.readRelativeCover(imagePath);
        if (bytes == null) {
          row['image_path'] = null; // missing file: honest empty
          continue;
        }
        final lower = imagePath.toLowerCase();
        final mime = lower.endsWith('.png')
            ? 'image/png'
            : lower.endsWith('.webp')
            ? 'image/webp'
            : lower.endsWith('.gif')
            ? 'image/gif'
            : 'image/jpeg';
        row['image_path'] = 'data:$mime;base64,${base64Encode(bytes)}';
      }
    }
  }

  /// Inverse of [_embedCovers]: data-URI covers are written to this
  /// device's durable storage; legacy relative paths from another
  /// device have no file here and are cleared so the UI shows the
  /// illustrated fallback instead of a broken path.
  Future<void> _restoreCovers(Map<String, dynamic> data) async {
    for (final section in const ['games', 'wishlist']) {
      final rows = data[section];
      if (rows is! List) continue;
      for (final row in rows) {
        if (row is! Map) continue;
        final imagePath = row['image_path']?.toString();
        if (imagePath == null) continue;
        if (CoverStorageService.isRelativeCoverPath(imagePath)) {
          final bytes = await _images.readRelativeCover(imagePath);
          if (bytes == null) row['image_path'] = null;
          continue;
        }
        row['image_path'] = await _images.restoreCoverValue(imagePath);
      }
    }
  }

  Future<String> exportToJson() async {
    final data = await _db.exportAllData();
    await _embedAvatars(data);
    await _embedCovers(data);
    // P2-03: include the display name (empty string included, so a
    // cleared name round-trips). If preferences are unavailable the
    // backup still exports, just without the name.
    try {
      data[userNameKey] = await _settings.getUserName();
    } catch (e) {
      debugPrint('Backup export without user name: $e');
    }
    return jsonEncode(data);
  }

  /// P2-03: applies the backed-up name after a successful data
  /// import. Absent key (old backup) leaves the current name alone.
  Future<void> _applyUserName(Map<String, dynamic> data) async {
    final name = data[userNameKey];
    if (name is String) await _settings.setUserName(name);
  }

  /// Validates [data] without touching the database (P0-03).
  /// Returns the summary for the confirmation dialog.
  static BackupSummary validateBackup(Map<String, dynamic> data) {
    final version = data['version'];
    if (version != null && (version is! int || version > supportedVersion)) {
      throw InvalidBackupException('Unsupported backup version: $version');
    }
    final userName = data[userNameKey];
    if (userName != null && userName is! String) {
      throw const InvalidBackupException('user_name is not a string');
    }
    final counts = <String, int>{};
    for (final section in _sections) {
      final raw = data[section];
      if (raw == null) {
        counts[section] = 0;
        continue;
      }
      if (raw is! List) {
        throw InvalidBackupException('Section "$section" is not a list');
      }
      for (final row in raw) {
        if (row is! Map) {
          throw InvalidBackupException(
            'Section "$section" has a non-object row',
          );
        }
        // Every row except settings is keyed by a string id; settings
        // rows are key/value pairs.
        if (section == 'settings') {
          if (row['key'] is! String) {
            throw const InvalidBackupException('Settings row without a key');
          }
        } else if (row['id'] is! String || (row['id'] as String).isEmpty) {
          throw InvalidBackupException(
            'Section "$section" has a row without a valid id',
          );
        }
      }
      counts[section] = raw.length;
    }
    return BackupSummary(
      games: counts['games']!,
      wishlist: counts['wishlist']!,
      players: counts['players']!,
      playRecords: counts['play_records']!,
    );
  }

  static Map<String, dynamic> _decodeBackup(String jsonString) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map) {
      throw const InvalidBackupException('Backup is not a JSON object');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> importFromJson(String jsonString) async {
    final data = _decodeBackup(jsonString);
    validateBackup(data);
    await _restoreAvatars(data);
    await _restoreCovers(data);
    await _db.importAllData(data);
    await _applyUserName(data);
  }

  Future<void> shareBackup() async {
    final jsonData = await exportToJson();
    if (kIsWeb) {
      // P0-06: no filesystem on web — share/download the bytes.
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(jsonData)),
              name: 'boardpocket_backup.json',
              mimeType: 'application/json',
            ),
          ],
          subject: 'BoardPocket Backup',
        ),
      );
      return;
    }
    // P2-15: file writes go through the conditional platform_files
    // door; this branch is native-only (web returned above).
    final directory = await getTemporaryDirectory();
    final path = await writeTextFile(
      directory.path,
      'boardpocket_backup.json',
      jsonData,
    );

    await SharePlus.instance.share(
      ShareParams(files: [XFile(path)], subject: 'BoardPocket Backup'),
    );
  }

  Future<void> exportToFile() async {
    final jsonData = await exportToJson();
    if (kIsWeb) {
      // P0-06: browser download of the JSON bytes.
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(jsonData)),
              name:
                  'boardpocket_backup_${DateTime.now().millisecondsSinceEpoch}.json',
              mimeType: 'application/json',
            ),
          ],
          subject: 'BoardPocket Backup',
        ),
      );
      return;
    }
    final directory = await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    await writeTextFile(
      directory.path,
      'boardpocket_backup_$timestamp.json',
      jsonData,
    );
  }

  /// Picks, validates and — after [confirm] approves the summary —
  /// imports a backup file. Nothing is replaced before validation
  /// and confirmation (P0-03).
  Future<BackupImportResult> importFromFile({
    Future<bool> Function(BackupSummary summary)? confirm,
  }) async {
    final PlatformFile? picked;
    try {
      // file_picker 13 returns a single PlatformFile (null when cancelled).
      picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
    } catch (e) {
      debugPrint('Error picking backup file: $e');
      return BackupImportResult.failed;
    }
    if (picked == null) return BackupImportResult.cancelled;

    final Map<String, dynamic> data;
    final BackupSummary summary;
    try {
      // readAsBytes() works on both web and mobile/desktop.
      final jsonString = utf8.decode(await picked.readAsBytes());
      data = _decodeBackup(jsonString);
      summary = validateBackup(data);
    } on FormatException catch (e) {
      debugPrint('Invalid backup file: $e');
      return BackupImportResult.invalid;
    } on InvalidBackupException catch (e) {
      debugPrint('Invalid backup file: $e');
      return BackupImportResult.invalid;
    }

    if (confirm != null && !await confirm(summary)) {
      return BackupImportResult.cancelled;
    }

    try {
      await _restoreAvatars(data);
      await _restoreCovers(data);
      await _db.importAllData(data);
      await _applyUserName(data);
      return BackupImportResult.imported;
    } catch (e) {
      debugPrint('Error importing backup: $e');
      return BackupImportResult.failed;
    }
  }

  Future<String> getDatabasePath() async {
    return await _db.getDatabasePath();
  }

  Future<void> shareDatabase() async {
    if (kIsWeb) {
      // No database file on web; the JSON backup is the equivalent.
      await shareBackup();
      return;
    }
    final dbPath = await getDatabasePath();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(dbPath)],
        subject: 'BoardPocket Database Backup',
      ),
    );
  }
}
