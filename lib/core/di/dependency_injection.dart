import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../data/database/database_helper.dart';
import '../../data/repositories/game_repository.dart';
import '../../data/repositories/player_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/wishlist_repository.dart';
import '../../data/services/ludopedia_play_sync_service.dart';
import '../../data/services/ludopedia_service.dart';
import '../../data/repositories/interfaces/game_repository_interface.dart';
import '../../data/repositories/interfaces/player_repository_interface.dart';
import '../../data/repositories/interfaces/wishlist_repository_interface.dart';
import '../../presentation/providers/game_provider.dart';
import '../../presentation/providers/player_provider.dart';
import '../../presentation/providers/settings_provider.dart';
import '../../presentation/providers/wishlist_provider.dart';
import '../../presentation/providers/challenge_provider.dart';
import '../../presentation/providers/dice_provider.dart';
import '../../presentation/providers/session_timer_provider.dart';
import '../../presentation/providers/score_provider.dart';

class DependencyInjection {
  static final DependencyInjection _instance = DependencyInjection._internal();
  factory DependencyInjection() => _instance;
  DependencyInjection._internal();

  // Not `late final`: overrideRepositories() resets initialization for
  // tests, and a second init() must be able to assign it again instead
  // of crashing with a LateInitializationError (P1-43).
  DatabaseHelper? _databaseHelper;

  IGameRepository? gameRepository;
  IWishlistRepository? wishlistRepository;
  IPlayerRepository? playerRepository;
  SettingsRepository? settingsRepository;

  bool _initialized = false;

  bool get isInitialized => _initialized;

  /// True only when every repository the providers need exists. A
  /// half-finished init must fail here, at startup, not later as a
  /// null-check crash inside getProviders() (P1-43).
  bool get isReady =>
      gameRepository != null &&
      wishlistRepository != null &&
      playerRepository != null &&
      settingsRepository != null;

  Future<void> init({DatabaseHelper? databaseHelper}) async {
    if (_initialized) return;

    _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

    gameRepository = GameRepository(databaseHelper: _databaseHelper!);
    wishlistRepository = WishlistRepository(databaseHelper: _databaseHelper!);
    playerRepository = PlayerRepository(databaseHelper: _databaseHelper!);
    settingsRepository = SettingsRepository();

    _initialized = true;
  }

  /// Test-only seam: lets tests inject fakes (see
  /// test/helpers/fake_repositories.dart) without shipping mock
  /// implementations in lib/.
  @visibleForTesting
  void overrideRepositories({
    IGameRepository? game,
    IWishlistRepository? wishlist,
    IPlayerRepository? player,
    SettingsRepository? settings,
  }) {
    _initialized = false;
    gameRepository = game;
    wishlistRepository = wishlist;
    playerRepository = player;
    settingsRepository = settings;
  }
}

/// Returns the app-wide providers.
///
/// The list is typed as `SingleChildWidget` on purpose: with a raw
/// `List<ChangeNotifierProvider>` the generic collapses to
/// `ChangeNotifierProvider<ChangeNotifier>`, and `context.read<GameProvider>()`
/// would then fail to resolve at runtime.
List<SingleChildWidget> getProviders({SettingsProvider? settingsProvider}) {
  final di = DependencyInjection();
  if (!di.isReady) {
    throw StateError(
      'DependencyInjection.init() did not complete; '
      'providers cannot be created.',
    );
  }

  return [
    ChangeNotifierProvider(
      create: (_) => GameProvider(
        repository: di.gameRepository!,
        playSyncService: LudopediaPlaySyncService(
          service: LudopediaService(),
          settings: di.settingsRepository!,
        ),
      ),
    ),
    ChangeNotifierProvider(
      create: (_) => WishlistProvider(repository: di.wishlistRepository!),
    ),
    ChangeNotifierProvider(
      create: (_) => PlayerProvider(repository: di.playerRepository!),
    ),
    if (settingsProvider != null)
      ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider)
    else
      ChangeNotifierProvider(
        create: (_) =>
            SettingsProvider(repository: di.settingsRepository!)
              ..loadSettings(),
      ),
    ChangeNotifierProvider(create: (_) => ChallengeProvider()),
    ChangeNotifierProvider(create: (_) => DiceProvider()),
    ChangeNotifierProvider(create: (_) => SessionTimerProvider()),
    ChangeNotifierProvider(create: (_) => ScoreProvider()),
  ];
}
