import '../models/score_session.dart';
import 'score_share_server_types.dart';

class ScoreShareServer {
  ScoreShareServer({Object? bindAddress, String? publicHost, int port = 0});

  static bool get isSupported => false;

  bool get isRunning => false;

  ScoreShareSession? get session => null;

  Future<ScoreShareSession?> start({
    required ScoreSessionDetail detail,
    required Map<String, String> labels,
  }) async => null;

  void update(ScoreSessionDetail detail) {}

  Future<void> stop() async {}
}
