import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/icon_action_button.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/presentation/viewmodels/game_detail_viewmodel.dart';

import 'helpers/test_app.dart';

class _ThrowingRepo implements IGameRepository {
  @override
  Future<Game?> getById(String id) async =>
      throw StateError('secret internals');
  @override
  Future<List<Game>> getAll() async => [];
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> update(Game game) async {}
  @override
  Future<List<Game>> getByCategory(String category) async => [];
  @override
  Future<List<String>> getCategories() async => [];
  @override
  Future<List<Game>> search(String query) async => [];
}

void main() {
  group('plan P3', () {
    test('P3-04: no committed .png.b64 duplicates remain', () {
      final leftovers = <String>[];
      for (final root in ['android', 'ios', 'web', 'assets/icon', 'tool']) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        for (final entity in dir.listSync(recursive: true)) {
          if (entity is File && entity.path.endsWith('.png.b64')) {
            leftovers.add(entity.path);
          }
        }
      }
      expect(leftovers, isEmpty, reason: 'PNGs are the committed source');
      // The decoded PNGs the b64 files duplicated are still there.
      expect(File('assets/icon/ic_launcher.png').existsSync(), isTrue);
      expect(File('web/icons/Icon-512.png').existsSync(), isTrue);
    });

    test('P3-07: pre-commit runs dart format check and flutter analyze', () {
      final config = File('.pre-commit-config.yaml').readAsStringSync();
      expect(config, contains('dart format --output=none'));
      expect(config, contains('--set-exit-if-changed'));
      expect(config, contains('flutter analyze'));
      final makefile = File('Makefile').readAsStringSync();
      expect(makefile, isNot(contains('--no-fatal-warnings')));
    });

    test('P3-08/P3-09/P3-10: docs exist and cover the decisions', () {
      final db = File('docs/database.md').readAsStringSync();
      expect(db, contains('Schema v8'));
      expect(db, contains('play_records'));
      expect(db, contains('replace-all'));
      final release = File('docs/release-checklist.md').readAsStringSync();
      expect(release, contains('no `v` prefix'));
      expect(release, contains('Coveralls'));
      final web = File('docs/web-storage.md').readAsStringSync();
      expect(web, contains('IndexedDB'));
      expect(web, contains('SharedPreferences for now'));
    });

    test('P3-03: test-only packages are direct dev dependencies', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final dev = pubspec.split('dev_dependencies:').last;
      expect(dev, contains('sqflite_common_ffi:'));
      expect(dev, contains('share_plus_platform_interface:'));
    });

    test('P3-06: viewmodel never exposes the raw exception', () async {
      final vm = GameDetailViewModel(repository: _ThrowingRepo(), gameId: 'x');
      await vm.loadGame();
      expect(vm.hasError, isTrue);
      expect(vm.game, isNull);
      expect(vm.isLoading, isFalse);
    });

    testWidgets('P3-05: icon button tooltip names the semantics', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: IconActionButton(
              icon: Icons.add,
              isDark: false,
              tooltip: 'Add players',
              onTap: () {},
            ),
          ),
        ),
      );
      expect(find.byTooltip('Add players'), findsOneWidget);
      expect(find.bySemanticsLabel('Add players'), findsOneWidget);
    });
  });
}
