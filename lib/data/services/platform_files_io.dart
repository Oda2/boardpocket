import 'dart:io';

/// Writes [contents] to `<dirPath>/<name>` and returns the full path.
Future<String> writeTextFile(
  String dirPath,
  String name,
  String contents,
) async {
  final file = File('$dirPath/$name');
  await file.writeAsString(contents);
  return file.path;
}

/// Writes [bytes] to [path], creating parent directories as needed.
Future<void> writeBytesFile(String path, List<int> bytes) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes);
}

Future<bool> platformFileExists(String path) => File(path).exists();

/// Copies [from] to [to], creating parent directories as needed.
Future<void> copyPlatformFile(String from, String to) async {
  await File(to).parent.create(recursive: true);
  await File(from).copy(to);
}
