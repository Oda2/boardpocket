/// Web stub: the database is handled by `WebDatabase`, so there is no
/// sqflite FFI factory to configure.
Future<void> configurePlatformDatabase({
  Future<String> Function()? databasesDirectory,
}) async {}
