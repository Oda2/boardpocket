import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:boardpocket/data/database/platform_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('desktop FFI setup uses the supplied app database directory', () async {
    if (!(Platform.isLinux || Platform.isWindows)) return;

    final temp = await Directory.systemTemp.createTemp('boardpocket-ffi');
    final previous = databaseFactoryOrNull;
    try {
      await configurePlatformDatabase(
        databasesDirectory: () async => temp.path,
      );

      expect(await databaseFactory.getDatabasesPath(), temp.path);
      final db = await openDatabase('smoke.db');
      await db.execute('CREATE TABLE smoke (id INTEGER PRIMARY KEY)');
      await db.insert('smoke', {'id': 1});
      expect(await db.query('smoke'), hasLength(1));
      await db.close();
      expect(File(p.join(temp.path, 'smoke.db')).existsSync(), isTrue);
    } finally {
      databaseFactoryOrNull = previous;
      await temp.delete(recursive: true);
    }
  });

  test('main configures the platform database before startup', () {
    final source = File('lib/main.dart').readAsStringSync();
    expect(source, contains('await configurePlatformDatabase();'));
  });
}
