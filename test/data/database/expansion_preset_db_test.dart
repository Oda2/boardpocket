import 'package:boardpocket/data/database/native_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('v16 native table stores expansions and user scoring presets', () async {
    final path = join(await getDatabasesPath(), 'expansion_preset_test.db');
    await deleteDatabase(path);
    final native = NativeDatabase(dbName: 'expansion_preset_test.db');
    final raw = await native.database;
    expect(await raw.getVersion(), 19);
    final tables = await raw.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = tables.map((row) => row['name']).toSet();
    expect(names, containsAll(['game_expansions', 'game_rules_custom']));

    await native.insertGame({
      'id': 'g1',
      'title': 'Catan',
      'players': '3-4',
      'time': '60m',
      'category': 'Strategy',
      'created_at': 1,
      'updated_at': 1,
    });
    await native.insertGameExpansion({
      'id': 'e1',
      'game_id': 'g1',
      'name': 'Seafarers',
      'description': 'Ships',
      'created_at': 2,
    });
    expect(await native.getGameExpansions('g1'), hasLength(1));
    await native.updateGameExpansion({
      'id': 'e1',
      'game_id': 'g1',
      'name': 'Seafarers',
      'description': 'Ships',
      'is_owned': 1,
      'created_at': 2,
    });
    expect((await native.getGameExpansions('g1')).single['is_owned'], 1);

    await native.upsertScoringPreset({
      'slug': 'user-a',
      'data': '{"slug":"user-a","nome":"A","regra":"custom","categorias":[]}',
      'built_in': 0,
      'updated_at': 3,
    });
    await native.upsertScoringPreset({
      'slug': 'user-a',
      'data': '{"slug":"user-a","nome":"B","regra":"custom","categorias":[]}',
      'built_in': 0,
      'updated_at': 4,
    });
    final presets = await native.getScoringPresets();
    expect(presets, hasLength(1));
    expect('${presets.single['data']}', contains('"B"'));

    final exported = await native.exportAllData();
    expect(exported['game_expansions'], hasLength(1));
    expect(exported['game_rules_custom'], hasLength(1));
    await native.importAllData({
      'games': [
        {
          'id': 'g2',
          'title': 'Azul',
          'players': '2-4',
          'time': '45m',
          'category': 'Abstract',
          'created_at': 5,
          'updated_at': 5,
        },
      ],
    });
    expect(await native.getGameExpansions('g1'), isEmpty);
    expect(await native.getScoringPresets(), isEmpty);

    await native.deleteGameExpansion('missing');
    expect(await native.deleteScoringPreset('user-a'), 0);
    await raw.close();
    await deleteDatabase(path);
  });
}
