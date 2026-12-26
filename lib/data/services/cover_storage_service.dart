import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'platform_files.dart';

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
  static const String avatarsDirName = 'avatars';

  /// Documents directory *path* (P2-15: a `String`, not a `dart:io`
  /// `Directory`, so this service's API is web-safe; file writes go
  /// through the conditional `platform_files` door). Only invoked on
  /// native paths — every web branch returns before touching it.
  final Future<String> Function() _documentsDir;

  CoverStorageService({Future<String> Function()? documentsDir})
    : _documentsDir =
          documentsDir ??
          (() async => (await getApplicationDocumentsDirectory()).path);

  static bool isRelativeCoverPath(String path) =>
      path.startsWith('$coversDirName/');

  static bool isRelativeAvatarPath(String path) =>
      path.startsWith('$avatarsDirName/');

  /// Any relative image owned by the app (covers or person avatars).
  static bool isRelativeImagePath(String path) =>
      isRelativeCoverPath(path) || isRelativeAvatarPath(path);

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

  /// Persists a freshly picked cover image and returns the value to
  /// store in `image_path`.
  Future<String> persistPickedImage(XFile picked) =>
      _persistPicked(picked, coversDirName);

  /// Persists a freshly picked person photo and returns the value to
  /// store in `avatar` (`avatars/<file>`, or a data URI on web).
  Future<String> persistPickedAvatar(XFile picked) =>
      _persistPicked(picked, avatarsDirName);

  Future<String> _persistPicked(XFile picked, String dirName) async {
    final bytes = await picked.readAsBytes();
    if (kIsWeb) {
      final mime = picked.mimeType ?? 'image/jpeg';
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
    final docs = await _documentsDir();
    final fileName =
        '${const Uuid().v4()}${_extensionFor(picked.name, picked.mimeType)}';
    await writeBytesFile(p.join(docs, dirName, fileName), bytes);
    return '$dirName/$fileName';
  }

  /// Persists already-downloaded avatar bytes (e.g. a Robohash icon
  /// fetched once) so the avatar works offline and travels in
  /// backups instead of depending on the remote service forever.
  Future<String> persistAvatarBytes(
    List<int> bytes, {
    String ext = '.png',
  }) async {
    if (kIsWeb) {
      final mime = ext == '.png' ? 'image/png' : 'image/jpeg';
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
    final docs = await _documentsDir();
    final fileName = '${const Uuid().v4()}$ext';
    await writeBytesFile(p.join(docs, avatarsDirName, fileName), bytes);
    return '$avatarsDirName/$fileName';
  }

  /// Bytes behind a stored relative avatar, or null when missing.
  Future<List<int>?> readRelativeAvatar(String relative) async {
    if (kIsWeb || !isRelativeAvatarPath(relative)) return null;
    final docs = await _documentsDir();
    return readBytesFile(p.join(docs, relative));
  }

  /// Restores an avatar value coming from a backup: a data URI is
  /// written back to durable storage (native) so the restored
  /// roster does not depend on a path from another device; remote
  /// URLs and already-relative values pass through unchanged.
  Future<String?> restoreAvatarValue(String? stored) async {
    if (stored == null || stored.isEmpty) return stored;
    if (!stored.startsWith('data:') || kIsWeb) return stored;
    final comma = stored.indexOf(',');
    if (comma < 0) return null;
    try {
      final bytes = base64Decode(stored.substring(comma + 1));
      final ext = stored.contains('image/png') ? '.png' : '.jpg';
      return await persistAvatarBytes(bytes, ext: ext);
    } catch (_) {
      return null;
    }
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
    if (!await platformFileExists(stored)) return null;
    final docs = await _documentsDir();
    if (p.isWithin(docs, stored)) return stored;
    final fileName = '${const Uuid().v4()}${_extensionFor(stored, null)}';
    await copyPlatformFile(stored, p.join(docs, coversDirName, fileName));
    return '$coversDirName/$fileName';
  }

  /// Absolute path for a stored relative cover/avatar, or null on web
  /// (P2-15): a relative image imported from a mobile backup has no
  /// file behind it in the browser, so the caller shows its
  /// placeholder instead of asking path_provider for a documents
  /// directory that does not exist there.
  Future<String?> resolveRelativeCover(String relative) async {
    if (kIsWeb) return null;
    final docs = await _documentsDir();
    return p.join(docs, relative);
  }

  /// Resolves any app-owned relative image path (covers or avatars).
  Future<String?> resolveRelativeImage(String relative) =>
      resolveRelativeCover(relative);
}
