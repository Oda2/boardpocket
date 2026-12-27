/// A running live-score share endpoint. [url] is the read-only page
/// guests open in any browser on the same network.
class ScoreShareSession {
  final String url;
  final String token;

  const ScoreShareSession({required this.url, required this.token});
}

class ScoreShareException implements Exception {
  final String message;

  const ScoreShareException(this.message);

  @override
  String toString() => 'ScoreShareException: $message';
}
