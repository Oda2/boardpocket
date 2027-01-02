import 'package:go_router/go_router.dart';

import '../presentation/screens/screens.dart';

final GoRouter appRouter = buildAppRouter();

/// Builds the app router. A factory (instead of only the global) so
/// tests can start at an unknown location and exercise the 404 path
/// without polluting the shared router state.
GoRouter buildAppRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
    // P1-44: unknown deep links/typos land on a localized 404 with a
    // way back, not go_router's default error page.
    errorBuilder: (context, state) =>
        NotFoundScreen(onBackHome: () => context.go('/')),
    // Guards: normalize trailing slashes (web deep links) and send
    // detail/edit routes with a blank id back to the collection
    // instead of opening a screen that can only fail to load.
    redirect: (context, state) {
      final path = state.uri.path;
      if (path.length > 1 && path.endsWith('/')) {
        return path.substring(0, path.length - 1);
      }
      final id = state.pathParameters['id'];
      if (id != null && id.trim().isEmpty) return '/';
      // Legacy links: Tools is gone (Score is a tab, Wishlist lives in
      // Collection) and the score keeper moved out of the Randomizer.
      if (path == '/tools') return '/score';
      if (path == '/randomizer-score') {
        final gameId = state.uri.queryParameters['gameId'];
        return gameId == null ? '/score' : '/score?gameId=$gameId';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const CollectionScreen()),
      // Add flow is catalog-first; the manual form is the fallback.
      GoRoute(
        path: '/add-game',
        builder: (context, state) => CatalogSearchScreen(
          friend: state.uri.queryParameters['friend'] == '1',
        ),
      ),
      GoRoute(
        path: '/add-game/manual',
        builder: (context, state) =>
            AddGameScreen(friend: state.uri.queryParameters['friend'] == '1'),
      ),
      GoRoute(
        path: '/edit-game/:id',
        builder: (context, state) =>
            AddGameScreen(gameId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/game-detail/:id',
        builder: (context, state) =>
            GameDetailScreen(gameId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/randomizer',
        builder: (context, state) => const RandomizerScreen(),
      ),
      GoRoute(
        path: '/randomizer-finger',
        builder: (context, state) => const FingerPickerScreen(),
      ),
      GoRoute(
        path: '/randomizer-name',
        builder: (context, state) => const NameDrawScreen(),
      ),
      GoRoute(
        path: '/score',
        builder: (context, state) => ScoreScreen(
          initialGameId: state.uri.queryParameters['gameId'],
          asTab: true,
        ),
      ),
      GoRoute(
        path: '/score-schedule',
        builder: (context, state) => const ScheduledMatchesScreen(),
      ),
      GoRoute(
        path: '/score-history',
        builder: (context, state) => const ScoreHistoryScreen(),
      ),
      GoRoute(
        path: '/score-join',
        builder: (context, state) =>
            ScoreGuestScreen(initialLink: state.uri.queryParameters['link']),
      ),
      GoRoute(
        path: '/people',
        builder: (context, state) => const PeopleScreen(),
      ),
      GoRoute(
        path: '/people/:id',
        builder: (context, state) =>
            PersonProfileScreen(playerId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/ranking',
        builder: (context, state) => const RankingScreen(),
      ),
      GoRoute(
        path: '/statistics',
        builder: (context, state) => const StatisticsScreen(),
      ),
      GoRoute(
        path: '/randomizer-challenge',
        builder: (context, state) => const ChallengeScreen(),
      ),
      GoRoute(
        path: '/randomizer-game',
        builder: (context, state) => const RandomGamePickerScreen(),
      ),
      GoRoute(
        path: '/randomizer-dice',
        builder: (context, state) => const DiceRollerScreen(),
      ),
      GoRoute(
        path: '/search-cover',
        builder: (context, state) =>
            CoverSearchScreen(initialQuery: state.uri.queryParameters['q']),
      ),
      GoRoute(
        path: '/wishlist',
        builder: (context, state) => const WishlistScreen(),
      ),
      GoRoute(
        path: '/add-wishlist',
        builder: (context, state) => const AddWishlistScreen(),
      ),
      GoRoute(
        path: '/edit-wishlist/:id',
        builder: (context, state) =>
            AddWishlistScreen(itemId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(markDone: false),
      ),
      GoRoute(
        path: '/privacy-policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
    ],
  );
}
