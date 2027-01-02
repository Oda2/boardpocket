import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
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
  final http.Client? _client;

  CoverStorageService({
    Future<String> Function()? documentsDir,
    http.Client? httpClient,
  }) : _documentsDir =
           documentsDir ??
           (() async => (await getApplicationDocumentsDirectory()).path),
       _client = httpClient;

  /// Timeout for downloading a remote cover into local storage.
  static const Duration remoteDownloadTimeout = Duration(seconds: 15);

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

  static String _extensionFromUrl(String url, String? contentType) {
    final path = Uri.tryParse(url)?.path ?? '';
    final ext = p.extension(path).toLowerCase();
    if (ext == '.jpeg') return '.jpg';
    if (ext == '.jpg' || ext == '.png' || ext == '.webp' || ext == '.gif') {
      return ext;
    }
    final mime = contentType?.toLowerCase() ?? '';
    if (mime.startsWith('image/')) {
      if (mime.contains('png')) return '.png';
      if (mime.contains('webp')) return '.webp';
      if (mime.contains('gif')) return '.gif';
      if (mime.contains('jpeg') || mime.contains('jpg')) return '.jpg';
    }
    return '.jpg';
  }

  static String _mimeForExtension(String ext) => switch (ext.toLowerCase()) {
    '.png' => 'image/png',
    '.webp' => 'image/webp',
    '.gif' => 'image/gif',
    _ => 'image/jpeg',
  };

  static String _normalizeExtension(String ext) {
    final lower = ext.toLowerCase();
    if (lower.isEmpty) return '.jpg';
    final withDot = lower.startsWith('.') ? lower : '.$lower';
    if (withDot == '.jpeg') return '.jpg';
    if (withDot == '.jpg' ||
        withDot == '.png' ||
        withDot == '.webp' ||
        withDot == '.gif') {
      return withDot;
    }
    return '.jpg';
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

  /// Persists already-downloaded cover bytes under `covers/`.
  /// On web the bytes become a data URI, matching picked covers.
  Future<String> persistCoverBytes(
    List<int> bytes, {
    String ext = '.jpg',
  }) async {
    final normalizedExt = _normalizeExtension(ext);
    if (kIsWeb) {
      final mime = _mimeForExtension(normalizedExt);
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
    final docs = await _documentsDir();
    final fileName = '${const Uuid().v4()}$normalizedExt';
    await writeBytesFile(p.join(docs, coversDirName, fileName), bytes);
    return '$coversDirName/$fileName';
  }

  /// Downloads a remote cover (`http`/`https`) once and stores it in
  /// durable local storage so the game no longer depends on the host.
  ///
  /// Returns the stored relative path (native) or data URI (web).
  /// Already-local/data values are returned untouched; any download
  /// or validation failure keeps the original URL instead of losing
  /// the cover or blocking the save.
  Future<String?> cacheRemoteCover(
    String? value, {
    http.Client? client,
    Duration timeout = remoteDownloadTimeout,
  }) async {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return value;
    final lower = trimmed.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      return value;
    }
    final url = lower.startsWith('http://')
        ? 'https://${trimmed.substring(7)}'
        : trimmed;
    final httpClient = client ?? _client ?? http.Client();
    final ownsClient = client == null && _client == null;
    try {
      final response = await httpClient
          .get(
            Uri.parse(url),
            headers: const {
              'Accept': 'image/avif,image/webp,image/png,image/jpeg,image/*',
              'User-Agent':
                  'BoardPocket/0.9.2 (https://github.com/Oda2/boardpocket)',
            },
          )
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return url;
      }
      final bytes = response.bodyBytes;
      if (bytes.isEmpty) return url;
      final contentType = response.headers['content-type']?.toLowerCase();
      if (contentType != null &&
          (contentType.startsWith('text/') || contentType.contains('json'))) {
        return url;
      }
      final ext = _extensionFromUrl(url, contentType);
      return await persistCoverBytes(bytes, ext: ext);
    } catch (e) {
      debugPrint('CoverStorageService: could not cache $url: $e');
      return url;
    } finally {
      if (ownsClient) httpClient.close();
    }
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

  /// Bytes behind a stored relative cover, or null when missing.
  Future<List<int>?> readRelativeCover(String relative) async {
    if (kIsWeb || !isRelativeCoverPath(relative)) return null;
    final docs = await _documentsDir();
    return readBytesFile(p.join(docs, relative));
  }

  /// Restores a cover value coming from a backup: a data URI is
  /// written back to durable storage on native (web keeps the data
  /// URI as-is), while remote/relative values pass through so the
  /// caller can validate relative files.
  Future<String?> restoreCoverValue(String? stored) async {
    if (stored == null || stored.isEmpty) return stored;
    if (!stored.startsWith('data:')) return stored;
    if (kIsWeb) return stored;
    final comma = stored.indexOf(',');
    if (comma < 0) return null;
    try {
      final header = stored.substring(5, comma).toLowerCase();
      final mime = header.split(';').first;
      final ext = switch (mime) {
        'image/png' => '.png',
        'image/webp' => '.webp',
        'image/gif' => '.gif',
        _ => '.jpg',
      };
      final bytes = base64Decode(stored.substring(comma + 1));
      if (bytes.isEmpty) return null;
      return await persistCoverBytes(bytes, ext: ext);
    } catch (_) {
      return null;
    }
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
