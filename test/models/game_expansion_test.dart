import 'package:boardpocket/data/models/game_expansion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('round-trips maps and interprets owned flags', () {
    final expansion = GameExpansion(
      id: 'e1',
      gameId: 'g1',
      name: 'Seafarers',
      description: 'Ships and islands',
      isOwned: true,
      createdAt: DateTime.fromMillisecondsSinceEpoch(1234),
    );
    final map = expansion.toMap();
    expect(map['is_owned'], 1);
    expect(map['description'], 'Ships and islands');
    expect(GameExpansion.fromMap(map), expansion);

    final ownedVariants = <Object?>[true, 1, '1', 'true', 'TRUE'];
    for (final raw in ownedVariants) {
      final parsed = GameExpansion.fromMap({
        'id': 'e1',
        'game_id': 'g1',
        'name': 'Seafarers',
        'description': '  Ships  ',
        'is_owned': raw,
        'created_at': '1234',
      });
      expect(parsed.isOwned, isTrue, reason: '$raw');
      expect(parsed.description, 'Ships');
      expect(parsed.createdAt.millisecondsSinceEpoch, 1234);
    }

    final minimal = GameExpansion.fromMap({
      'description': '   ',
      'created_at': 'bad',
    });
    expect(minimal.id, '');
    expect(minimal.gameId, '');
    expect(minimal.name, '');
    expect(minimal.description, isNull);
    expect(minimal.isOwned, isFalse);
    expect(minimal.createdAt.millisecondsSinceEpoch, 0);
    expect(GameExpansion.fromMap({}).createdAt.millisecondsSinceEpoch, 0);

    final numericCreated = GameExpansion.fromMap({'created_at': 99.0});
    expect(numericCreated.createdAt.millisecondsSinceEpoch, 99);
  });

  test('copyWith and equality cover description clearing and identity', () {
    final base = GameExpansion(
      id: 'e1',
      gameId: 'g1',
      name: 'Base',
      description: 'Description',
      createdAt: DateTime.fromMillisecondsSinceEpoch(1),
    );
    expect(base.copyWith(), base);
    expect(base.copyWith(name: 'Renamed').name, 'Renamed');
    expect(base.copyWith(description: null).description, isNull);
    expect(base.copyWith(description: 'Other').description, 'Other');
    expect(base.copyWith(isOwned: true).isOwned, isTrue);
    expect(base, isNot('not expansion'));
    expect(
      base,
      isNot(
        GameExpansion(
          id: 'e2',
          gameId: 'g1',
          name: 'Base',
          description: 'Description',
          createdAt: DateTime.fromMillisecondsSinceEpoch(1),
        ),
      ),
    );
    expect(
      base.hashCode,
      GameExpansion(
        id: 'e1',
        gameId: 'g1',
        name: 'Base',
        description: 'Description',
        createdAt: DateTime.fromMillisecondsSinceEpoch(999),
      ).hashCode,
    );
  });
}
