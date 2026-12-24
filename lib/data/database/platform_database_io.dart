import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// True on desktop platforms that do not ship a native sqflite plugin.
///
/// macOS uses `sqflite_darwin`, so only Linux and Windows need the FFI
/// factory and an app-writable database directory.
bool get usesFfiDatabase => !kIsWeb && (Platform.isLinux || Platform.isWindows);

/// Wires sqflite to the FFI factory on Linux/Windows before any database
/// is opened.
///
/// The default FFI path (`.dart_tool/sqflite_common_ffi/databases`) is
/// relative to the working directory, which is not writable for an
/// installed app, so the database lives in the application support
/// directory instead. [databasesDirectory] is injectable for tests.
Future<void> configurePlatformDatabase({
  Future<String> Function()? databasesDirectory,
}) async {
  if (!usesFfiDatabase) return;
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final directory =
      await (databasesDirectory ??
          () async => (await getApplicationSupportDirectory()).path)();
  await databaseFactory.setDatabasesPath(directory);
}
