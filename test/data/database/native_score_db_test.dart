import 'package:boardpocket/data/database/native_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('native score sessions, rounds, audit and edits round-trip', () async {
    final path = join(await getDatabasesPath(), 'native_score_flow.db');
    await deleteDatabase(path);
    final native = NativeDatabase(dbName: 'native_score_flow.db');
    final raw = await native.database;

    final session = <String, dynamic>{
      'id': 's1',
      'game_id': 'g1',
      'game_title': 'Catan',
      'mode': 'target',
      'target_score': 10,
      'total_rounds': null,
      'tie_break': 'shared',
      'allow_negative': 1,
      'scoring_rule': 'standard',
      'scoring_config': null,
      'track_time': 1,
      'judge_name': null,
      'status': 'active',
      'winner_player_id': null,
      'started_at': 1000,
      'finished_at': null,
      'play_record_id': null,
    };
    final players = [
      {
        'session_id': 's1',
        'player_id': 'a',
        'player_name': 'Ana',
        'seat_order': 0,
      },
      {
        'session_id': 's1',
        'player_id': 'b',
        'player_name': 'Beto',
        'seat_order': 1,
      },
    ];

    await native.insertScoreSession(session, players);
    expect(await native.getScoreSessions(), hasLength(1));
    expect(await native.getScoreSessions(status: 'active'), hasLength(1));
    expect(await native.getScoreSessions(status: 'finished'), isEmpty);
    expect((await native.getScoreSession('s1'))!['game_title'], 'Catan');
    expect(await native.getScoreSession('missing'), isNull);
    expect(
      (await native.getScoreSessionPlayers('s1'))
          .map((row) => row['player_id']),
      ['a', 'b'],
    );

    await native.insertScoreRound(
      {'id': 'r1', 'session_id': 's1', 'round_number': 1, 'created_at': 1100},
      [
        {'round_id': 'r1', 'player_id': 'a', 'points': 5},
        {'round_id': 'r1', 'player_id': 'b', 'points': 2},
      ],
    );
    await native.insertScoreRound(
      {'id': 'r2', 'session_id': 's1', 'round_number': 2, 'created_at': 1200},
      [
        {'round_id': 'r2', 'player_id': 'a', 'points': 3},
      ],
    );
    expect(
      (await native.getScoreRounds('s1')).map((row) => row['round_number']),
      [1, 2],
    );
    expect(await native.getScoreEntries('s1'), hasLength(3));

    expect(await native.deleteLastScoreRound('s1'), 1);
    expect(
      (await native.getScoreRounds('s1')).map((row) => row['round_number']),
      [1],
    );
    expect(await native.getScoreEntries('s1'), hasLength(2));
    expect(await native.deleteLastScoreRound('missing'), 0);

    await native.updateScoreSession(
      's1',
      {
        'game_title': 'Catan: Cities & Knights',
        'status': 'finished',
        'finished_at': 1300,
      },
      [
        {
          'session_id': 's1',
          'player_id': 'a',
          'player_name': 'Ana',
          'seat_order': 0,
          'final_total': 8,
        },
      ],
    );
    final updated = (await native.getScoreSession('s1'))!;
    expect(updated['status'], 'finished');
    expect((await native.getScoreSessionPlayers('s1')).first['final_total'], 8);
    expect(await native.getScoreAudit('s1'), isEmpty);

    await native.applyScoreEdit(
      's1',
      {'game_title': 'Edited', 'target_score': 20, 'status': 'active'},
      [
        {
          'session_id': 's1',
          'player_id': 'a',
          'player_name': 'Ana',
          'seat_order': 0,
        },
        {
          'session_id': 's1',
          'player_id': 'c',
          'player_name': 'Caio',
          'seat_order': 1,
        },
      ],
      [
        {'id': 'r3', 'session_id': 's1', 'round_number': 1, 'created_at': 2100},
      ],
      [
        {'round_id': 'r3', 'player_id': 'a', 'points': 7},
        {'round_id': 'r3', 'player_id': 'c', 'points': 4},
      ],
      [
        {
          'id': 'audit-1',
          'session_id': 's1',
          'changed_at': 2000,
          'field': 'target_score',
          'before_value': '10',
          'after_value': '20',
        },
        {
          'id': 'audit-2',
          'session_id': 's1',
          'changed_at': 2100,
          'field': 'status',
          'before_value': 'finished',
          'after_value': 'active',
        },
      ],
    );

    final edited = (await native.getScoreSession('s1'))!;
    expect(edited['game_title'], 'Edited');
    expect(edited['target_score'], 20);
    expect(
      (await native.getScoreSessionPlayers('s1'))
          .map((row) => row['player_id']),
      ['a', 'c'],
    );
    expect((await native.getScoreRounds('s1')).map((row) => row['id']), ['r3']);
    expect(await native.getScoreEntries('s1'), hasLength(2));
    expect((await native.getScoreAudit('s1')).map((row) => row['id']), [
      'audit-1',
      'audit-2',
    ]);

    expect(await native.deleteScoreSession('s1'), 1);
    expect(await native.getScoreSession('s1'), isNull);
    expect(await native.getScoreRounds('s1'), isEmpty);
    expect(await native.getScoreEntries('s1'), isEmpty);
    expect(await native.getScoreSessionPlayers('s1'), isEmpty);
    expect(await native.getScoreAudit('s1'), isEmpty);
    expect(await native.deleteScoreSession('missing'), 0);

    await raw.close();
    await deleteDatabase(path);
  });
}
