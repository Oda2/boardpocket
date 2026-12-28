import '../models/score_session.dart';
import 'score_share_server_types.dart';

/// Web has no local HTTP server, so live sharing (page, chart,
/// avatars and guest suggestions) is native-only.
class ScoreShareServer {
  ScoreShareServer({Object? bindAddress, String? publicHost, int port = 0});

  static bool get isSupported => false;

  bool get isRunning => false;

  ScoreShareSession? get session => null;

  List<ScoreShareSuggestion> get suggestions => const [];

  List<ScoreGuest> get guests => const [];

  Future<ScoreShareSession?> start({
    required ScoreSessionDetail detail,
    required Map<String, String> labels,
    Map<String, ScoreShareAvatar> avatars = const {},
    void Function(List<ScoreShareSuggestion>)? onSuggestionsChanged,
    void Function(List<ScoreGuest>)? onGuestsChanged,
    Future<ScoreGuestRoundResult> Function(ScoreGuestRound)? onGuestRound,
  }) async => null;

  void update(
    ScoreSessionDetail detail, {
    Map<String, ScoreShareAvatar>? avatars,
  }) {}

  void removeSuggestion(String playerId) {}

  void clearSuggestions() {}

  void setGuestRole(String guestId, ScoreGuestRole role) {}

  void revokeGuest(String guestId) {}

  Future<void> stop() async {}
}
