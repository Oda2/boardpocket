import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../database/database_helper.dart';
import '../database/database_interface.dart';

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

  DatabaseInterface get _db => _dbOverride ?? DatabaseHelper.instance;

  BackupService({DatabaseInterface? db}) : _dbOverride = db;

  /// Backup format version this app writes and can read.
  static const int supportedVersion = 1;

  static const List<String> _sections = [
    'games',
    'wishlist',
    'players',
    'play_records',
    'settings',
  ];

  Future<String> exportToJson() async {
    final data = await _db.exportAllData();
    return jsonEncode(data);
  }

  /// Validates [data] without touching the database (P0-03).
  /// Returns the summary for the confirmation dialog.
  static BackupSummary validateBackup(Map<String, dynamic> data) {
    final version = data['version'];
    if (version != null && (version is! int || version > supportedVersion)) {
      throw InvalidBackupException('Unsupported backup version: $version');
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
    await _db.importAllData(data);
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
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/boardpocket_backup.json');
    await file.writeAsString(jsonData);

    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: 'BoardPocket Backup'),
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
    final file = File('${directory.path}/boardpocket_backup_$timestamp.json');
    await file.writeAsString(jsonData);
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
      await _db.importAllData(data);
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
