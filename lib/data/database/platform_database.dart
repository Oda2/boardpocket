/// Platform wiring for the sqflite database backend.
///
/// Native desktop platforms without a sqflite Flutter plugin (Linux and
/// Windows) use `sqflite_common_ffi`; Android, iOS and macOS keep the
/// regular plugin. Web gets a no-op stub because it uses [WebDatabase].
library;

export 'platform_database_stub.dart'
    if (dart.library.io) 'platform_database_io.dart';
