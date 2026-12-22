import 'dart:async';

import 'package:flutter/foundation.dart';

/// Local-only diagnostics (P2-08).
///
/// Despite the historical name there is no analytics backend, no
/// telemetry and no network here: events and errors are written to
/// the device log (`debugPrint`) and nowhere else. [init] also
/// installs the global error handlers so framework and async errors
/// are at least recorded locally instead of vanishing — still
/// without sending anything anywhere.
class AnalyticsService {
  static final AnalyticsService _instance = AnalyticsService._internal();
  factory AnalyticsService() => _instance;
  AnalyticsService._internal();

  bool _isInitialized = true;
  bool _handlersInstalled = false;
  FlutterExceptionHandler? _previousFlutterHandler;
  bool Function(Object, StackTrace)? _previousPlatformHandler;

  bool get isInitialized => _isInitialized;

  /// Whether [installErrorHandlers] has run (tests/diagnostics).
  bool get errorHandlersInstalled => _handlersInstalled;

  Future<void> init() async {
    installErrorHandlers();
    _isInitialized = true;
  }

  /// Captures uncaught errors locally (P2-08):
  ///
  /// - [FlutterError.onError] for framework/build errors — logged,
  ///   then presented as usual ([FlutterError.presentError]) so the
  ///   console/red-screen behaviour developers rely on is unchanged;
  /// - [PlatformDispatcher.onError] for uncaught async errors —
  ///   logged and marked handled (chaining a previously installed
  ///   handler when there is one) instead of crashing silently.
  ///
  /// Idempotent: installing twice never double-wraps. Nothing is
  /// sent over the network; the log line is the whole record.
  void installErrorHandlers() {
    if (_handlersInstalled) return;
    _handlersInstalled = true;
    _previousFlutterHandler = FlutterError.onError;
    _previousPlatformHandler = PlatformDispatcher.instance.onError;
    FlutterError.onError = (details) {
      unawaited(logError(details.exceptionAsString(), details.stack));
      FlutterError.presentError(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(logError(error.toString(), stack));
      return _previousPlatformHandler?.call(error, stack) ?? true;
    };
  }

  /// Restores the handlers that were in place before
  /// [installErrorHandlers]. For tests, which must not leak global
  /// handlers into the framework's own error reporting.
  @visibleForTesting
  void resetErrorHandlers() {
    if (!_handlersInstalled) return;
    FlutterError.onError = _previousFlutterHandler;
    PlatformDispatcher.instance.onError = _previousPlatformHandler;
    _previousFlutterHandler = null;
    _previousPlatformHandler = null;
    _handlersInstalled = false;
  }

  Future<void> logError(String message, StackTrace? stack) async {
    if (!_isInitialized) return;
    debugPrint('[Analytics] Error: $message');
    if (stack != null) {
      debugPrint('[Analytics] Stack: $stack');
    }
  }

  Future<void> logScreenView(String screenName) async {
    if (!_isInitialized) return;
    debugPrint('[Analytics] Screen: $screenName');
  }

  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    if (!_isInitialized) return;
    debugPrint('[Analytics] Event: $name');
    if (parameters != null) {
      debugPrint('[Analytics] Params: $parameters');
    }
  }
}
