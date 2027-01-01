import 'dart:io';
import 'dart:math';

import 'package:boardpocket/data/services/cover_storage_service.dart';
import 'package:boardpocket/data/services/person_avatar_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('resolveGender falls back to random only for unknown names', () {
    expect(PersonAvatarService.guessGender('  '), isNull);
    expect(PersonAvatarService.guessGender('Xyzzy'), isNull);
    expect(PersonAvatarService.guessGender('Luca'), AvatarGender.male);
    expect(PersonAvatarService.guessGender('Cleo'), AvatarGender.female);
    expect(PersonAvatarService.guessGender('Qwerty Zxcv'), isNull);
    expect(PersonAvatarService.guessGender('Ana Maria'), AvatarGender.female);
    expect(PersonAvatarService.guessGender('João Pedro'), AvatarGender.male);
    expect(PersonAvatarService.guessGender('Érica'), AvatarGender.female);
    expect(PersonAvatarService.guessGender('Ítalo'), AvatarGender.male);

    final seen = <AvatarGender>{};
    for (final seed in Iterable.generate(30)) {
      seen.add(PersonAvatarService.resolveGender('Xyzzy', Random(seed)));
    }
    expect(seen, containsAll(AvatarGender.values));
  });

  test('randomAvatar downloads, persists and handles failures', () async {
    final tempDir = await Directory.systemTemp.createTemp('avatar_service');
    addTearDown(() => tempDir.delete(recursive: true));
    final storage = CoverStorageService(documentsDir: () async => tempDir.path);

    final saved = await PersonAvatarService.randomAvatar(
      random: Random(7),
      storage: storage,
      client: MockClient((_) async => http.Response.bytes([1, 2, 3, 4], 200)),
    );
    expect(saved, startsWith('avatars/'));
    expect(saved, endsWith('.png'));
    expect(await File('${tempDir.path}/$saved').readAsBytes(), [1, 2, 3, 4]);

    final nonOk = await PersonAvatarService.randomAvatar(
      random: Random(7),
      storage: storage,
      client: MockClient((_) async => http.Response('', 500)),
    );
    expect(nonOk, startsWith(PersonAvatarService.robohashBase));

    final empty = await PersonAvatarService.randomAvatar(
      random: Random(7),
      storage: storage,
      client: MockClient((_) async => http.Response.bytes([], 200)),
    );
    expect(empty, startsWith(PersonAvatarService.robohashBase));

    final failing = await PersonAvatarService.randomAvatar(
      random: Random(7),
      storage: storage,
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(failing, startsWith(PersonAvatarService.robohashBase));

    final robohash = await PersonAvatarService.generateAvatar(
      name: 'Ana',
      style: PersonAvatarStyle.robohash,
      random: Random(7),
      storage: storage,
      client: MockClient((_) async => http.Response.bytes([9, 8, 7], 200)),
    );
    expect(robohash, startsWith('avatars/'));
  });

  test('covers random drawing branches across styles, genders and seeds', () {
    for (final style in [PersonAvatarStyle.person, PersonAvatarStyle.anime]) {
      for (final gender in AvatarGender.values) {
        for (var seed = 0; seed < 24; seed++) {
          final bytes = PersonAvatarService.generateAvatarPng(
            name: 'Person $seed',
            style: style,
            gender: gender,
            seed: seed,
          );
          expect(bytes, isNotEmpty);
        }
      }
    }
    // Unknown names exercise the random gender fallback inside generation.
    expect(
      PersonAvatarService.generateAvatarPng(
        name: 'Xyzzy',
        style: PersonAvatarStyle.anime,
        seed: 3,
      ),
      isNotEmpty,
    );
  });
}
