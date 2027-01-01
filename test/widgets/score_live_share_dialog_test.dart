import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:boardpocket/data/services/score_share_server_types.dart';
import 'package:boardpocket/presentation/widgets/score_live_share_dialog.dart';

import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> openDialog(WidgetTester tester) async {
    await pumpTestApp(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const ScoreLiveShareDialog(
                url: 'http://192.168.0.10:8765/s/test',
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('copy link marks it copied', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openDialog(tester);
    await tester.tap(find.byKey(const ValueKey('score-share-copy')));
    await tester.pumpAndSettle();
    expect(copied, 'http://192.168.0.10:8765/s/test');
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('copy failure shows the copy-failed snackbar', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          throw PlatformException(code: 'denied');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openDialog(tester);
    await tester.tap(find.byKey(const ValueKey('score-share-copy')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not copy'), findsOneWidget);
  });

  testWidgets('guests list supports role changes and revoking', (tester) async {
    final guests = ValueNotifier<List<ScoreGuest>>([
      ScoreGuest(
        id: 'g1',
        displayName: 'Ana Guest',
        playerId: 'a',
        playerName: 'Ana',
        joinedAt: DateTime(2026),
        lastSeenAt: DateTime(2026),
      ),
      ScoreGuest(
        id: 'g2',
        displayName: 'Beto Guest',
        joinedAt: DateTime(2026),
        lastSeenAt: DateTime(2026),
        role: ScoreGuestRole.editor,
      ),
    ]);
    addTearDown(guests.dispose);
    final roleChanges = <(String, ScoreGuestRole)>[];
    final revoked = <String>[];
    await pumpTestApp(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => ScoreLiveShareDialog(
                url: 'http://192.168.0.10:8765/s/test',
                guests: guests,
                onGuestRole: (guest, role) => roleChanges.add((guest.id, role)),
                onGuestRevoke: (guest) => revoked.add(guest.id),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('score-guest-g1')), findsOneWidget);
    expect(find.text('Ana Guest · Ana'), findsOneWidget);
    expect(find.text('Beto Guest'), findsOneWidget);

    await tester.ensureVisible(find.text('Co-editor').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Co-editor').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spectator').last);
    await tester.pumpAndSettle();
    expect(roleChanges, [('g2', ScoreGuestRole.viewer)]);

    final revokeButton = find.descendant(
      of: find.byKey(const ValueKey('score-guest-g1')),
      matching: find.byIcon(Icons.block),
    );
    await tester.ensureVisible(revokeButton);
    await tester.pumpAndSettle();
    await tester.tap(revokeButton);
    await tester.pumpAndSettle();
    expect(revoked, ['g1']);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-share-live-dialog')), findsNothing);
  });
}
