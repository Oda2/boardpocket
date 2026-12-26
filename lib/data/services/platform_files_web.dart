/// Web stubs for `platform_files.dart` (P2-15): there is no
/// filesystem in the browser. Callers must take their `kIsWeb`
/// branch (share/download bytes, data URIs) and never call these;
/// reaching one is a programming error, said out loud instead of
/// crashing inside a stubbed `dart:io`.
Never _noFilesystem() =>
    throw UnsupportedError('No filesystem on web; use the kIsWeb path.');

Future<String> writeTextFile(String dirPath, String name, String contents) =>
    _noFilesystem();

Future<void> writeBytesFile(String path, List<int> bytes) => _noFilesystem();

Future<bool> platformFileExists(String path) => _noFilesystem();

Future<void> copyPlatformFile(String from, String to) => _noFilesystem();

Future<List<int>?> readBytesFile(String path) => _noFilesystem();

Future<void> deletePlatformFile(String path) => _noFilesystem();

Future<void> renamePlatformFile(String from, String to) => _noFilesystem();
