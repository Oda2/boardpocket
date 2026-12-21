import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';

void main() {
  group('SessionTimerProvider', () {
    late SessionTimerProvider provider;

    setUp(() => provider = SessionTimerProvider());
    tearDown(() => provider.dispose());

    test('starts with no session', () {
      expect(provider.hasSession, isFalse);
      expect(provider.isRunning, isFalse);
      expect(provider.elapsed, Duration.zero);
      expect(provider.gameId, isNull);
      expect(provider.hasSessionFor('g1'), isFalse);
      expect(provider.hasSessionForOtherGame('g1'), isFalse);
    });

    test('start binds the session to the game and ticks listeners', () async {
      var notifications = 0;
      provider.addListener(() => notifications++);

      provider.start(gameId: 'g1');
      expect(provider.hasSession, isTrue);
      expect(provider.isRunning, isTrue);
      expect(provider.gameId, 'g1');
      expect(provider.hasSessionFor('g1'), isTrue);
      expect(provider.hasSessionForOtherGame('g2'), isTrue);
      expect(provider.hasSessionForOtherGame('g1'), isFalse);

      // P1-10: the 1s ticker keeps notifying while running.
      final before = notifications;
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(notifications, greaterThan(before));
      expect(provider.elapsed, greaterThan(Duration.zero));
    });

    test('pause freezes elapsed; start resumes from the same value', () async {
      provider.start(gameId: 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      provider.pause();
      expect(provider.isRunning, isFalse);
      expect(provider.hasSession, isTrue);
      final frozen = provider.elapsed;
      expect(frozen, greaterThan(Duration.zero));

      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(provider.elapsed, frozen);

      provider.start(gameId: 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(provider.elapsed, greaterThan(frozen));
    });

    test('starting another game discards the previous session', () async {
      provider.start(gameId: 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      provider.pause();
      final previous = provider.elapsed;

      provider.start(gameId: 'g2');
      expect(provider.gameId, 'g2');
      expect(provider.isRunning, isTrue);
      expect(provider.elapsed, lessThan(previous));
    });

    test(
      'finish stops and returns duration, keeping session visible',
      () async {
        provider.start(gameId: 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 120));
        final duration = provider.finish();

        expect(duration, greaterThan(Duration.zero));
        expect(provider.isRunning, isFalse);
        expect(provider.hasSession, isTrue);
        expect(provider.elapsed, duration);
      },
    );

    test('reset clears session, game binding and elapsed', () async {
      provider.start(gameId: 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      provider.reset();

      expect(provider.hasSession, isFalse);
      expect(provider.isRunning, isFalse);
      expect(provider.elapsed, Duration.zero);
      expect(provider.gameId, isNull);
    });

    test('dispose cancels the ticker without errors', () async {
      provider.start(gameId: 'g1');
      provider.dispose();
      // A leaked periodic timer would keep firing (and, in tests, fail the
      // pending-timer check); reaching here after a delay proves it stopped.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      // Avoid double-dispose in tearDown.
      provider = SessionTimerProvider();
    });
  });
}
