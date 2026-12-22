/// P2-15: the only door to `dart:io` file writes for backup/cover
/// storage. Native builds get real files; web gets explicit
/// [UnsupportedError] stubs, and every caller guards with `kIsWeb`
/// before reaching here (bytes/share/data-URI paths instead), so no
/// web runtime path touches a native API.
library;

export 'platform_files_web.dart' if (dart.library.io) 'platform_files_io.dart';
