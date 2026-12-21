import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Durable storage for user-picked covers (P0-05).
///
/// The picker hands back a temporary/cache path (or a blob URL on
/// web) that can disappear. Persisting copies the bytes into the
/// app documents directory and stores a RELATIVE path
/// (`covers/<uuid>.<ext>`), so the cover survives restarts and the
/// stored value does not depend on the install's absolute path.
/// On web there is no documents directory, so the bytes are stored
/// as a data URI, which renders everywhere and travels in backups.
class CoverStorageService {
  static const String coversDirName = 'covers';

  final Future<Directory> Function() _documentsDir;

  CoverStorageService({Future<Directory> Function()? documentsDir})
    : _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  static bool isRelativeCoverPath(String path) =>
      path.startsWith('$coversDirName/');

  static String _extensionFor(String name, String? mimeType) {
    final ext = p.extension(name).toLowerCase();
    if (ext.isNotEmpty && ext.length <= 5) return ext;
    return switch (mimeType) {
      'image/png' => '.png',
      'image/webp' => '.webp',
      'image/gif' => '.gif',
      _ => '.jpg',
    };
  }

  /// Persists a freshly picked image and returns the value to store
  /// in `image_path`.
  Future<String> persistPickedImage(XFile picked) async {
    final bytes = await picked.readAsBytes();
    if (kIsWeb) {
      final mime = picked.mimeType ?? 'image/jpeg';
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
    final docs = await _documentsDir();
    final dir = Directory(p.join(docs.path, coversDirName));
    await dir.create(recursive: true);
    final fileName =
        '${const Uuid().v4()}${_extensionFor(picked.name, picked.mimeType)}';
    await File(p.join(dir.path, fileName)).writeAsBytes(bytes);
    return '$coversDirName/$fileName';
  }

  /// Migrates a legacy cover value: remote/data/relative values are
  /// already durable; an absolute temp/cache path that still exists
  /// is copied into documents. A vanished file returns null so the
  /// caller falls back explicitly instead of showing a broken path.
  Future<String?> migrateLegacyCover(String? stored) async {
    if (stored == null || stored.isEmpty) return stored;
    final lower = stored.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('data:') ||
        isRelativeCoverPath(stored)) {
      return stored;
    }
    if (kIsWeb) return null; // blob/local paths do not survive reload
    final source = File(stored);
    if (!await source.exists()) return null;
    final docs = await _documentsDir();
    if (p.isWithin(docs.path, stored)) return stored;
    final dir = Directory(p.join(docs.path, coversDirName));
    await dir.create(recursive: true);
    final fileName = '${const Uuid().v4()}${_extensionFor(stored, null)}';
    await source.copy(p.join(dir.path, fileName));
    return '$coversDirName/$fileName';
  }

  /// Absolute path for a stored relative cover (native only).
  Future<String> resolveRelativeCover(String relative) async {
    final docs = await _documentsDir();
    return p.join(docs.path, relative);
  }
}
