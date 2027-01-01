import '../../core/services/platform_check.dart';
import '../models/game.dart';
import '../repositories/settings_repository.dart';
import 'ludopedia_service.dart';
import 'ludopedia_sync_service.dart';

/// One participant of a recorded play, as far as BoardPocket knows it.
///
/// The logged Ludopedia user is identified by [isOwner] (or by a name
/// match fallback); everyone else is sent as a non-site player.
class LudopediaPlayPlayer {
  final String name;
  final int? points;
  final bool won;
  final bool isOwner;

  const LudopediaPlayPlayer({
    required this.name,
    this.points,
    this.won = false,
    this.isOwner = false,
  });
}

/// Outcome of trying to mirror one local play to Ludopedia.
///
/// [status] is null when nothing was attempted because the integration
/// is off, disabled on this platform, has no token, or the game did
/// not match a Ludopedia record ([notFound]).
class LudopediaPlaySyncResult {
  final LudopediaStatus? status;
  final int? playId;
  final int? gameId;
  final bool sent;
  final bool notFound;

  const LudopediaPlaySyncResult({
    this.status,
    this.playId,
    this.gameId,
    this.sent = false,
    this.notFound = false,
  });

  bool get isOk => sent && status == LudopediaStatus.ok;
  bool get isSkipped => !sent && !notFound && status == null;
}

/// Sends recorded plays to `POST /partidas` when the user explicitly
/// opted in and the platform supports integrations.
///
/// Fully non-throwing: failures collapse to a [LudopediaStatus] so the
/// local play history is never affected. Requires `/me` so the logged
/// user always appears in `jogadores`, as the API mandates.
class LudopediaPlaySyncService {
  static const int _maxDurationMinutes = 1435;

  final LudopediaService service;
  final SettingsRepository settings;
  final bool integrationsSupported;

  LudopediaPlaySyncService({
    LudopediaService? service,
    required this.settings,
    bool? integrationsSupported,
  }) : service = service ?? LudopediaService(),
       integrationsSupported = integrationsSupported ?? supportsIntegrations;

  Future<LudopediaPlaySyncResult> syncPlay({
    required Game game,
    required bool? won,
    required DateTime playedAt,
    int? durationMs,
    List<LudopediaPlayPlayer>? players,
  }) async {
    if (!integrationsSupported) {
      return const LudopediaPlaySyncResult();
    }

    final String token;
    final bool enabled;
    try {
      token = (await settings.getLudopediaToken()).trim();
      if (token.isEmpty) return const LudopediaPlaySyncResult();
      enabled = await settings.getLudopediaPlaySyncEnabled();
    } catch (_) {
      return const LudopediaPlaySyncResult(
        status: LudopediaStatus.networkError,
      );
    }
    if (!enabled) return const LudopediaPlaySyncResult();

    var gameId = game.ludopediaId;
    if (gameId == null || gameId <= 0) {
      if (game.title.trim().isEmpty) {
        return const LudopediaPlaySyncResult(notFound: true);
      }
      final search = await service.search(token, game.title);
      if (!search.isOk) {
        return LudopediaPlaySyncResult(status: search.status);
      }
      final match = bestLudopediaMatch(game.title, search.games);
      if (match == null) {
        return const LudopediaPlaySyncResult(notFound: true);
      }
      gameId = match.id;
    }

    final me = await service.me(token);
    if (!me.isOk || me.user == null) {
      return LudopediaPlaySyncResult(status: me.status);
    }
    final user = me.user!;
    final userId = user.id;
    if (userId == null) {
      return const LudopediaPlaySyncResult(status: LudopediaStatus.badResponse);
    }

    final payload = buildPlayPayload(
      ludopediaGameId: gameId,
      userId: userId,
      userName: user.name,
      playedAt: playedAt,
      durationMs: durationMs,
      won: won,
      players: players,
    );
    final submission = await service.createPlay(token, payload);
    return LudopediaPlaySyncResult(
      status: submission.status,
      playId: submission.id,
      gameId: gameId,
      sent: submission.isOk,
    );
  }

  /// Builds the documented `POST /partidas` body. Exposed for tests
  /// and to keep the wire format in one place.
  static Map<String, dynamic> buildPlayPayload({
    required int ludopediaGameId,
    required int userId,
    required String userName,
    required DateTime playedAt,
    int? durationMs,
    bool? won,
    List<LudopediaPlayPlayer>? players,
  }) {
    final source = players ?? const <LudopediaPlayPlayer>[];
    final built = <Map<String, dynamic>>[];
    var userAssigned = false;
    final cleanUserName = userName.trim();
    final fallbackName = cleanUserName.isEmpty ? 'Player' : cleanUserName;

    for (final player in source) {
      final cleanedName = player.name.trim();
      final isUser = !userAssigned && player.isOwner;
      if (cleanedName.isEmpty && !isUser) continue;
      if (isUser) userAssigned = true;
      built.add({
        'id_partida_jogador': 0,
        'nome': cleanedName.isEmpty
            ? (isUser ? fallbackName : cleanedName)
            : cleanedName,
        'id_usuario': isUser ? userId : null,
        'fl_vencedor': player.won ? 1 : 0,
        'vl_pontos': _validPoints(player.points),
        'observacao': null,
      });
    }

    if (source.isEmpty) {
      built.add({
        'id_partida_jogador': 0,
        'nome': fallbackName,
        'id_usuario': userId,
        'fl_vencedor': won == true ? 1 : 0,
        'vl_pontos': null,
        'observacao': null,
      });
      userAssigned = true;
    } else if (!userAssigned) {
      final matchIndex = built.indexWhere((entry) {
        final name = (entry['nome'] as String).trim().toLowerCase();
        if (name.isEmpty) return false;
        return name == cleanUserName.toLowerCase() ||
            name == fallbackName.toLowerCase();
      });
      if (matchIndex >= 0) {
        built[matchIndex] = {...built[matchIndex], 'id_usuario': userId};
        userAssigned = true;
      }
    }

    if (!userAssigned || built.isEmpty) {
      built.add({
        'id_partida_jogador': 0,
        'nome': fallbackName,
        'id_usuario': userId,
        'fl_vencedor': 0,
        'vl_pontos': null,
        'observacao': null,
      });
    }

    return {
      'id_partida': 0,
      'qt_partidas': 1,
      'fl_digital': 0,
      'duracao': _durationMinutes(durationMs),
      'dt_partida': _dateOnly(playedAt),
      'descricao': null,
      'jogo': {'id_jogo': ludopediaGameId},
      'expansoes': const <Object>[],
      'jogadores': built,
    };
  }

  static int? _durationMinutes(int? durationMs) {
    if (durationMs == null || durationMs <= 0) return null;
    final minutes = (durationMs / Duration.millisecondsPerMinute).round();
    if (minutes < 1) return 1;
    if (minutes > _maxDurationMinutes) return _maxDurationMinutes;
    return minutes;
  }

  static int? _validPoints(int? points) {
    if (points == null) return null;
    if (points < -999 || points > 999) return null;
    return points;
  }

  static String _dateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
