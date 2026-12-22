import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/services/analytics_service.dart';

void main() {
  group('AnalyticsService', () {
    late AnalyticsService analyticsService;

    setUp(() {
      analyticsService = AnalyticsService();
    });

    test('should have singleton instance', () {
      final instance1 = AnalyticsService();
      final instance2 = AnalyticsService();
      expect(identical(instance1, instance2), true);
    });

    test('should be initialized by default', () {
      expect(analyticsService.isInitialized, true);
    });

    test('should init successfully', () async {
      await analyticsService.init();
      expect(analyticsService.isInitialized, true);
    });

    test('should log error without throwing', () async {
      await analyticsService.logError('Test error', null);
      expect(analyticsService.isInitialized, true);
    });

    test('should log error with stack trace', () async {
      final stack = StackTrace.current;
      await analyticsService.logError('Test error', stack);
      expect(analyticsService.isInitialized, true);
    });

    test('should log screen view without throwing', () async {
      await analyticsService.logScreenView('TestScreen');
      expect(analyticsService.isInitialized, true);
    });

    test('should log event without throwing', () async {
      await analyticsService.logEvent('test_event');
      expect(analyticsService.isInitialized, true);
    });

    group('P2-08 global error capture (local log only)', () {
      tearDown(() => analyticsService.resetErrorHandlers());

      test('init installs both handlers, idempotently', () async {
        analyticsService.resetErrorHandlers();
        final beforeFlutter = FlutterError.onError;
        await analyticsService.init();
        expect(analyticsService.errorHandlersInstalled, isTrue);
        expect(FlutterError.onError, isNot(same(beforeFlutter)));
        expect(PlatformDispatcher.instance.onError, isNotNull);
        final installed = FlutterError.onError;
        analyticsService.installErrorHandlers();
        expect(FlutterError.onError, same(installed));
      });

      test('framework and async errors are logged locally', () async {
        analyticsService.resetErrorHandlers();
        analyticsService.installErrorHandlers();
        final lines = <String>[];
        await runZoned(
          () async {
            FlutterError.onError!(
              FlutterErrorDetails(exception: StateError('boom-framework')),
            );
            final handled = PlatformDispatcher.instance.onError!(
              StateError('boom-async'),
              StackTrace.current,
            );
            expect(handled, isTrue);
            // logError is fire-and-forget from the handlers.
            await Future<void>.delayed(Duration.zero);
          },
          zoneSpecification: ZoneSpecification(
            print: (_, _, _, line) => lines.add(line),
          ),
        );
        expect(lines.join('\n'), contains('boom-framework'));
        expect(lines.join('\n'), contains('boom-async'));
      });

      test('reset restores the previous handlers', () {
        analyticsService.resetErrorHandlers();
        final beforeFlutter = FlutterError.onError;
        final beforePlatform = PlatformDispatcher.instance.onError;
        analyticsService.installErrorHandlers();
        analyticsService.resetErrorHandlers();
        expect(analyticsService.errorHandlersInstalled, isFalse);
        expect(FlutterError.onError, same(beforeFlutter));
        expect(PlatformDispatcher.instance.onError, same(beforePlatform));
      });
    });

    test('should log event with parameters', () async {
      await analyticsService.logEvent(
        'test_event',
        parameters: {'key': 'value'},
      );
      expect(analyticsService.isInitialized, true);
    });
  });
}
