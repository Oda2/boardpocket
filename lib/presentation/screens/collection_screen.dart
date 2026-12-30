import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../providers/providers.dart';
import '../../data/services/onboarding_service.dart';
import '../widgets/widgets.dart';
import 'onboarding_screen.dart';

/// Collection home, redesigned in the approved "European game box"
/// direction: counter header, search + sort, recently-played rail,
/// informative cards and distinct empty states.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key, this.onboardingService});

  /// Injectable for tests; defaults to the real first-open check.
  final OnboardingService? onboardingService;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  /// Sentinel chip value for the wishlist category (never a stored
  /// game category, so it cannot collide with a real one).
  static const _wishlistCategory = '__wishlist__';
  static const _friendsCategory = GameProvider.friendsCategory;
  static const _playNowCategory = '__play_now__';

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  bool _listView = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<GameProvider>();
      await provider.loadGames();
      await _maybeShowOnboarding(provider);
    });
  }

  /// First open: tutorial + optional base download for fresh
  /// installs, a single notice for people updating. Shown once,
  /// never blocks, and any failure here just opens the app.
  Future<void> _maybeShowOnboarding(GameProvider provider) async {
    // A failed collection load owns the screen (error + retry);
    // onboarding waits for a healthy first open.
    if (provider.error != null) return;
    try {
      final service = widget.onboardingService ?? OnboardingService();
      final decision = await service.check(
        hasCollection: provider.allGames.isNotEmpty,
      );
      if (!mounted) return;
      switch (decision) {
        case OnboardingDecision.tutorial:
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OnboardingScreen(service: service),
            ),
          );
        case OnboardingDecision.upgradeNotice:
          await showCatalogUpgradeNotice(context, service: service);
        case OnboardingDecision.none:
          break;
      }
    } catch (_) {
      // Onboarding must never break startup.
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  IconData _categoryIcon(String category) => switch (category) {
    'Strategy' => Icons.psychology_outlined,
    'Family' => Icons.groups_outlined,
    'Party' => Icons.celebration_outlined,
    'Euro' => Icons.castle_outlined,
    'Solo' => Icons.person_outline,
    'Co-op' => Icons.handshake_outlined,
    'Abstract' => Icons.extension_outlined,
    _ => Icons.category_outlined,
  };

  String _sortLabel(AppLocalizations l10n, GameSort sort) => switch (sort) {
    GameSort.recent => l10n.sortRecent,
    GameSort.name => l10n.sortName,
    GameSort.mostPlayed => l10n.sortMostPlayed,
    GameSort.complexity => l10n.sortComplexity,
  };

  /// Filter button inside the search field: existing sort + category
  /// options in one sheet (no new backend/filtering invented).
  void _showFilterSheet(BuildContext context, GameProvider provider) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: Consumer<GameProvider>(
          builder: (context, provider, _) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.8,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.filters,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            provider.clearFilters();
                            Navigator.of(sheetContext).pop();
                          },
                          child: Text(l10n.clearFilters),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.sortBy,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final sort in GameSort.values)
                          ChoiceChip(
                            label: Text(_sortLabel(l10n, sort)),
                            selected: provider.sort == sort,
                            onSelected: (_) => provider.setSort(sort),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.category,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.grid_view_rounded, size: 16),
                          label: Text(l10n.all),
                          selected:
                              provider.selectedCategory ==
                              GameProvider.allCategories,
                          onSelected: (_) =>
                              provider.setCategory(GameProvider.allCategories),
                        ),
                        for (final category in provider.categories)
                          ChoiceChip(
                            avatar: Icon(_categoryIcon(category), size: 16),
                            label: Text(l10n.categoryLabel(category)),
                            selected: provider.selectedCategory == category,
                            onSelected: (_) => provider.setCategory(category),
                          ),
                        // Wishlist is a category of the collection now,
                        // not its own menu: the chip opens its list.
                        ChoiceChip(
                          avatar: const Icon(
                            Icons.favorite_border_rounded,
                            size: 16,
                          ),
                          label: Text(l10n.wishlist),
                          selected: false,
                          onSelected: (_) {
                            Navigator.of(sheetContext).pop();
                            context.push('/wishlist');
                          },
                        ),
                        ChoiceChip(
                          avatar: const Icon(Icons.people_outline, size: 16),
                          label: Text(l10n.friendsGames),
                          selected:
                              provider.selectedCategory == _friendsCategory,
                          onSelected: (_) =>
                              provider.setCategory(_friendsCategory),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.playersAtTable,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final n in [1, 2, 3, 4, 5, 6, 8])
                          ChoiceChip(
                            label: Text('$n'),
                            selected: provider.playerCount == n,
                            onSelected: (sel) =>
                                provider.setPlayerCount(sel ? n : null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.maxDuration,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in [30, 60, 90, 120])
                          ChoiceChip(
                            label: Text(l10n.upToMinutes(m)),
                            selected: provider.maxMinutes == m,
                            onSelected: (sel) =>
                                provider.setMaxMinutes(sel ? m : null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.complexity,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in [2.0, 3.0, 5.0])
                          ChoiceChip(
                            label: Text(
                              l10n.upToComplexity(c.toStringAsFixed(0)),
                            ),
                            selected: provider.maxComplexity == c,
                            onSelected: (sel) =>
                                provider.setMaxComplexity(sel ? c : null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.notPlayedFor,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in [1, 3, 6, 12])
                          ChoiceChip(
                            label: Text(l10n.monthsCount(m)),
                            selected: provider.notPlayedMonths == m,
                            onSelected: (sel) =>
                                provider.setNotPlayedMonths(sel ? m : null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.shelfState,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          label: Text(l10n.neverPlayed),
                          selected: provider.neverPlayedOnly,
                          onSelected: provider.setNeverPlayedOnly,
                        ),
                        FilterChip(
                          label: Text(l10n.recentlyAdded),
                          selected: provider.recentlyAddedOnly,
                          onSelected: provider.setRecentlyAddedOnly,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.gamesFound(provider.filteredGames.length),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Games tracked from the score keeper but not owned still appear in
  /// history/recent rails; this dedicated rail keeps all of them
  /// reachable without adding them to the collection grid.
  List<Widget> _outsideSlivers(
    BuildContext context,
    AppLocalizations l10n,
    List<Game> games,
  ) {
    if (games.isEmpty) return const [];
    return [
      SliverToBoxAdapter(
        child: _SectionTitle(title: l10n.scorePlayedOutsideTitle),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 178,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: games.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final game = games[index];
              return _OutsideGameTile(
                game: game,
                onTap: () => context.push('/game-detail/${game.id}'),
              );
            },
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
    ];
  }

  /// Localized day header: Hoje / Ontem / medium date.
  String _dayLabel(BuildContext context, DateTime day) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    final label = switch (diff) {
      0 => l10n.today,
      1 => l10n.yesterday,
      _ => l10n.formatDate(day),
    };
    return label.isEmpty
        ? label
        : '${label[0].toUpperCase()}${label.substring(1)}';
  }

  /// "Ver tudo": every played day grouped, newest first, initially
  /// capped so a long history stays scannable; expands on demand.
  void _showAllRecent(BuildContext context, GameProvider provider) {
    final l10n = AppLocalizations.of(context);
    final groups = provider.recentByDay;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Text(
                  l10n.recentlyPlayed,
                  style: Theme.of(sheetContext).textTheme.headlineSmall,
                ),
              ),
              Flexible(
                child: _RecentByDayList(
                  groups: groups,
                  dayLabel: (day) => _dayLabel(context, day),
                  onTapGame: (game) {
                    Navigator.of(sheetContext).pop();
                    context.push('/game-detail/${game.id}');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _clearAllFilters(GameProvider provider) {
    _searchController.clear();
    provider.clearFilters();
    _scrollToTop();
  }

  /// Filtering/clearing returns to the top so the active-filter
  /// bar (and, once cleared, the home hero) is what the user sees,
  /// not a grid changed somewhere below the fold.
  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Active filters stay visible inside Collection (never a dead-end
  /// screen): each chip removes only itself, Limpar/back restores
  /// the home hero and sections in one tap.
  Widget _activeFilterBar(
    BuildContext context,
    AppLocalizations l10n,
    GameProvider provider,
  ) {
    final chips = <Widget>[
      if (provider.selectedCategory != GameProvider.allCategories)
        InputChip(
          key: const ValueKey('active-filter-category'),
          label: Text(
            provider.selectedCategory == _friendsCategory
                ? l10n.friendsGames
                : l10n.categoryLabel(provider.selectedCategory),
          ),
          onDeleted: () => provider.setCategory(GameProvider.allCategories),
        ),
      if (provider.searchQuery.isNotEmpty)
        InputChip(
          key: const ValueKey('active-filter-search'),
          label: Text('"${provider.searchQuery}"'),
          onDeleted: () {
            _searchController.clear();
            provider.setSearchQuery('');
          },
        ),
      if (provider.neverPlayedOnly)
        InputChip(
          key: const ValueKey('active-filter-never'),
          label: Text(l10n.neverPlayed),
          onDeleted: () => provider.setNeverPlayedOnly(false),
        ),
      if (provider.notPlayedMonths != null)
        InputChip(
          key: const ValueKey('active-filter-dusty'),
          label: Text(
            '${l10n.notPlayedFor} ${l10n.monthsCount(provider.notPlayedMonths!)}',
          ),
          onDeleted: () => provider.setNotPlayedMonths(null),
        ),
      if (provider.playerCount != null)
        InputChip(
          key: const ValueKey('active-filter-players'),
          label: Text('${l10n.playersAtTable}: ${provider.playerCount}'),
          onDeleted: () => provider.setPlayerCount(null),
        ),
      if (provider.maxMinutes != null)
        InputChip(
          key: const ValueKey('active-filter-duration'),
          label: Text(l10n.upToMinutes(provider.maxMinutes!)),
          onDeleted: () => provider.setMaxMinutes(null),
        ),
      if (provider.maxComplexity != null)
        InputChip(
          key: const ValueKey('active-filter-complexity'),
          label: Text(
            l10n.upToComplexity(provider.maxComplexity!.toStringAsFixed(0)),
          ),
          onDeleted: () => provider.setMaxComplexity(null),
        ),
      if (provider.recentlyAddedOnly)
        InputChip(
          key: const ValueKey('active-filter-recent'),
          label: Text(l10n.recentlyAdded),
          onDeleted: () => provider.setRecentlyAddedOnly(false),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
      child: ThemeContainer(
        key: const ValueKey('active-filter-bar'),
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('collection-filter-back'),
                  tooltip: l10n.backToCollection,
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => _clearAllFilters(provider),
                ),
                Expanded(
                  child: Text(
                    '${l10n.activeFilters} · '
                    '${l10n.gamesFound(provider.filteredGames.length)}',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('clear-active-filters'),
                  onPressed: () => _clearAllFilters(provider),
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: Text(l10n.clearAll),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Wrap(spacing: 8, runSpacing: 8, children: chips),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = context.watch<GameProvider>();
    final games = provider.filteredGames;
    final outsideGames = provider.outsideCollectionGames;
    final recentGroups = provider.recentByDay;
    final friendsSelected = provider.selectedCategory == _friendsCategory;
    final showRecent =
        !friendsSelected &&
        recentGroups.isNotEmpty &&
        !provider.hasActiveFilter;
    // Small collections get a dashed CTA cell so the grid never looks dead.
    final showCta =
        !friendsSelected && !provider.hasActiveFilter && games.length <= 5;

    // System back clears an active filter first, restoring the
    // collection home instead of leaving the app from a filter.
    return PopScope(
      canPop: !provider.hasActiveFilter,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && provider.hasActiveFilter) {
          _clearAllFilters(provider);
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        // Empty/no-results states carry their own CTA; hiding the FAB
        // avoids two competing add buttons (and tap overlap).
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: games.isEmpty && !friendsSelected
            ? null
            : SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  key: const ValueKey('add-game-fab'),
                  onPressed: () => context.push(
                    friendsSelected ? '/add-game?friend=1' : '/add-game',
                  ),
                  icon: const Icon(Icons.add, size: 20),
                  label: Text(
                    friendsSelected ? l10n.friendsAddGame : l10n.addGame,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 4,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
        bottomNavigationBar: const BottomTabBar(activeRoute: '/'),
        body: PaperBackground(
          child: SafeArea(
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(
                  child: AppHeader(
                    subtitle: 'BoardPocket',
                    title: l10n.collection,
                    showBrand: true,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.collectionCounter(
                                  provider.games.length,
                                  provider.totalPlays,
                                ),
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              // Hand-drawn mustard underline under the
                              // counter, as in the approved mockup.
                              Container(
                                width: 72,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: AppColors.mustard,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('share-collection-button'),
                          tooltip: l10n.shareCollection,
                          icon: const Icon(Icons.share_outlined),
                          color: AppColors.primary,
                          onPressed: () =>
                              showCollectionShareSheet(context, provider.games),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: AppSearchBar(
                    hint: l10n.searchGames,
                    controller: _searchController,
                    onChanged: provider.setSearchQuery,
                    filterTooltip: l10n.filters,
                    onFilterTap: () => _showFilterSheet(context, provider),
                  ),
                ),
                SliverToBoxAdapter(
                  child: ChipSelector(
                    labelBuilder: (category) => switch (category) {
                      _wishlistCategory => l10n.wishlist,
                      _friendsCategory => l10n.friendsGames,
                      _playNowCategory => l10n.whatToPlayNow,
                      _ => l10n.categoryLabel(category),
                    },
                    iconBuilder: (category) => switch (category) {
                      _wishlistCategory => Icons.favorite_border_rounded,
                      _friendsCategory => Icons.people_outline,
                      _playNowCategory => Icons.casino_outlined,
                      _ when category == l10n.all => Icons.grid_view_rounded,
                      _ => _categoryIcon(category),
                    },
                    items: [
                      l10n.all,
                      ...provider.categories,
                      _wishlistCategory,
                      _friendsCategory,
                      _playNowCategory,
                    ],
                    // Provider stores the 'All' sentinel; the chip shows the
                    // localized label. Mapping both ways fixes pt/es, where
                    // selecting "Todos" used to filter everything out.
                    selected:
                        provider.selectedCategory == GameProvider.allCategories
                        ? l10n.all
                        : provider.selectedCategory,
                    onSelected: (category) {
                      // Wishlist lives inside Collection as a category:
                      // picking it opens the wishlist list.
                      if (category == _playNowCategory) {
                        _showFilterSheet(context, provider);
                        return;
                      }
                      if (category == _wishlistCategory) {
                        context.push('/wishlist');
                        return;
                      }
                      provider.setCategory(
                        category == l10n.all
                            ? GameProvider.allCategories
                            : category,
                      );
                    },
                  ),
                ),
                if (provider.hasActiveFilter && games.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _activeFilterBar(context, l10n, provider),
                  ),
                if (provider.isLoading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: AppLoading()),
                  )
                else if (provider.error != null &&
                    provider.games.isEmpty &&
                    outsideGames.isEmpty)
                  // P1-03: a load failure is not an empty collection.
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.error_outline,
                      title: l10n.loadError,
                      action: AppButton(
                        label: l10n.tryAgain,
                        icon: Icons.refresh,
                        width: 240,
                        onPressed: provider.loadGames,
                      ),
                    ),
                  )
                else if (!friendsSelected &&
                    provider.games.isEmpty &&
                    outsideGames.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      illustration: const OwlIllustration(),
                      icon: Icons.sports_esports_outlined,
                      title: l10n.noGamesYet,
                      subtitle: l10n.tapToAddFirstGame,
                      action: AppButton(
                        label: l10n.addGame,
                        icon: Icons.add,
                        width: 240,
                        onPressed: () => context.push('/add-game'),
                      ),
                    ),
                  )
                else if (provider.games.isEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: ThemeContainer(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.noGamesYet,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            AppButton(
                              label: l10n.addGame,
                              icon: Icons.add,
                              isSecondary: true,
                              onPressed: () => context.push('/add-game'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!friendsSelected)
                    ..._outsideSlivers(context, l10n, outsideGames),
                ] else if (games.isEmpty && friendsSelected)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      illustration: const OwlIllustration(size: 120),
                      icon: Icons.people_outline,
                      title: l10n.friendsGames,
                      subtitle: l10n.friendsEmpty,
                      action: AppButton(
                        label: l10n.friendsAddGame,
                        icon: Icons.add,
                        width: 240,
                        onPressed: () => context.push('/add-game?friend=1'),
                      ),
                    ),
                  )
                else if (games.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      illustration: const OwlIllustration(size: 120),
                      icon: Icons.search_off_rounded,
                      title: l10n.noResultsTitle,
                      subtitle: l10n.noResultsSubtitle,
                      action: AppButton(
                        label: l10n.clearFilters,
                        isSecondary: true,
                        width: 240,
                        onPressed: () {
                          _searchController.clear();
                          provider.clearFilters();
                        },
                      ),
                    ),
                  )
                else ...[
                  if (!friendsSelected)
                    SliverToBoxAdapter(
                      child: _TableTodaySection(
                        provider: provider,
                        onNeverPlayed: () {
                          provider.setNeverPlayedOnly(
                            !provider.neverPlayedOnly,
                          );
                          _scrollToTop();
                        },
                        onDusty: () {
                          provider.setNotPlayedMonths(
                            provider.notPlayedMonths == 3 ? null : 3,
                          );
                          _scrollToTop();
                        },
                        onPlayNow: () => _showFilterSheet(context, provider),
                      ),
                    ),
                  if (showRecent) ...[
                    SliverToBoxAdapter(
                      child: _SectionTitle(
                        title: l10n.recentlyPlayed,
                        trailing: TextButton.icon(
                          onPressed: () => _showAllRecent(context, provider),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                          ),
                          label: Text(l10n.seeAll),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Grouped by day (Hoje, Ontem, dates), capped at
                    // 3 days x 5 games so marathon sessions stay short;
                    // "Ver tudo" expands the full grouped history.
                    for (final group in recentGroups.take(3)) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                          child: Text(
                            _dayLabel(context, group.day),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 178,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: group.entries.take(5).length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final entry = group.entries[index];
                              return _RecentGameTile(
                                entry: entry,
                                onTap: () => context.push(
                                  '/game-detail/${entry.game.id}',
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 12)),
                    ],
                  ],
                  if (!provider.hasActiveFilter)
                    ..._outsideSlivers(context, l10n, outsideGames),
                  SliverToBoxAdapter(
                    child: _SectionTitle(
                      title: friendsSelected
                          ? l10n.friendsGames
                          : l10n.yourGames,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: const ValueKey('collection-view-toggle'),
                            tooltip: _listView ? l10n.gridView : l10n.listView,
                            icon: Icon(
                              _listView
                                  ? Icons.grid_view_rounded
                                  : Icons.view_list_rounded,
                            ),
                            onPressed: () =>
                                setState(() => _listView = !_listView),
                          ),
                          _SortButton(
                            label: _sortLabel(l10n, provider.sort),
                            tooltip: l10n.sortBy,
                            onSelected: provider.setSort,
                            labelFor: (sort) => _sortLabel(l10n, sort),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_listView)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
                      sliver: SliverList.builder(
                        itemCount: games.length,
                        itemBuilder: (context, index) {
                          final game = games[index];
                          return ListTile(
                            key: ValueKey('collection-list-${game.id}'),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 6,
                            ),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 64,
                                height: 64,
                                child: AdaptiveImage(
                                  localPath: game.imagePath,
                                  title: game.title,
                                  catalogSlug: game.catalogSlug,
                                ),
                              ),
                            ),
                            title: Text(
                              game.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              [
                                l10n.playerRangeLabel(game.players),
                                l10n.displayPlayTime(game.time),
                                if (game.complexity != null)
                                  '${l10n.complexity} ${game.complexity!.toStringAsFixed(1)}',
                              ].where((e) => e.isNotEmpty).join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(l10n.playsCount(game.totalPlays)),
                            onTap: () =>
                                context.push('/game-detail/${game.id}'),
                          );
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      // Bottom padding keeps the last row clear of the FAB.
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
                      sliver: SliverGrid.builder(
                        // Fixed compact height: an aspect cell grew
                        // with the column width and left a tall void
                        // between meta and footer on wide screens.
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: MediaQuery.sizeOf(context).width > 900
                              ? 4
                              : MediaQuery.sizeOf(context).width > 600
                              ? 3
                              : 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          mainAxisExtent: MediaQuery.sizeOf(context).width > 600
                              ? 256
                              : 240,
                        ),
                        itemCount: games.length + (showCta ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (showCta && index == games.length) {
                            return _AddGameCta(
                              title: l10n.addAnotherGame,
                              subtitle: l10n.expandCollection,
                              onTap: () => context.push('/add-game'),
                            );
                          }
                          final game = games[index];
                          return GameCard(
                            title: game.title,
                            imagePath: game.imagePath,
                            catalogSlug: game.catalogSlug,
                            players: l10n.playerRangeLabel(game.players),
                            time: l10n.displayPlayTime(game.time),
                            // Footer always present (mockup): plays on the
                            // left, trophy + win % on the right; an em dash
                            // while the game was never played.
                            playsLabel:
                                !game.isOwned &&
                                    (game.ownerName ?? '').isNotEmpty
                                ? l10n.friendsOwnedBy(game.ownerName!)
                                : l10n.playsCount(game.totalPlays),
                            winsLabel: game.totalPlays > 0
                                ? l10n.winsPercent(game.winRate.round())
                                : null,
                            onTap: () =>
                                context.push('/game-detail/${game.id}'),
                          );
                        },
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Na mesa hoje" hero (mockup): opens the collection with a
/// suggested match and the three discovery chips side by side,
/// instead of hiding below recent/outside sections.
class _TableTodaySection extends StatelessWidget {
  final GameProvider provider;
  final VoidCallback onNeverPlayed;
  final VoidCallback onDusty;
  final VoidCallback onPlayNow;
  const _TableTodaySection({
    required this.provider,
    required this.onNeverPlayed,
    required this.onDusty,
    required this.onPlayNow,
  });

  Game? get _suggestion {
    final owned = provider.games;
    if (owned.isEmpty) return null;
    final cutoff = DateTime.now().subtract(const Duration(days: 90));
    for (final g in owned) {
      if (g.totalPlays == 0 && g.lastPlayed == null) return g;
    }
    for (final g in owned) {
      if (g.lastPlayed != null && g.lastPlayed!.isBefore(cutoff)) return g;
    }
    return owned.first;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final game = _suggestion;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.homeShelf, style: theme.textTheme.headlineSmall),
          if (game != null) ...[
            const SizedBox(height: 12),
            Material(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('table-today-hero'),
                onTap: () => context.push('/game-detail/${game.id}'),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.homeHeroTitle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            Text(
                              game.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                l10n.playerRangeLabel(game.players),
                                l10n.displayPlayTime(game.time),
                              ].where((e) => e.isNotEmpty).join(' • '),
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              key: const ValueKey('table-today-play'),
                              onPressed: () => context.push(
                                '/score?gameId=${Uri.encodeQueryComponent(game.id)}',
                              ),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 18,
                              ),
                              label: Text(l10n.homePlayNow),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                      child: SizedBox(
                        width: 118,
                        height: 158,
                        child: AdaptiveImage(
                          localPath: game.imagePath,
                          title: game.title,
                          catalogSlug: game.catalogSlug,
                          // Whole box art at its own aspect: cover
                          // stretched/cropped small covers into a
                          // blurry half-card.
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _TableChip(
                  key: const ValueKey('table-chip-never'),
                  icon: Icons.auto_awesome_outlined,
                  label: l10n.homeNeverPlayed(provider.neverPlayedCount),
                  selected: provider.neverPlayedOnly,
                  onTap: onNeverPlayed,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TableChip(
                  key: const ValueKey('table-chip-dusty'),
                  icon: Icons.hourglass_empty_rounded,
                  label: l10n.homeDusty(provider.dustyCount),
                  selected: provider.notPlayedMonths == 3,
                  onTap: onDusty,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TableChip(
                  icon: Icons.casino_outlined,
                  label: l10n.whatToPlayNow,
                  highlighted: true,
                  onTap: onPlayNow,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TableChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlighted;
  final bool selected;
  final VoidCallback onTap;
  const _TableChip({
    super.key,
    required this.icon,
    required this.label,
    this.highlighted = false,
    this.selected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.secondaryContainer
          : highlighted
          ? AppColors.mustard.withValues(alpha: 0.35)
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.primary : theme.colorScheme.outline,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : icon,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _SectionTitle({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _SortButton extends StatelessWidget {
  final String label;
  final String tooltip;
  final ValueChanged<GameSort> onSelected;
  final String Function(GameSort) labelFor;

  const _SortButton({
    required this.label,
    required this.tooltip,
    required this.onSelected,
    required this.labelFor,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<GameSort>(
      tooltip: tooltip,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final sort in GameSort.values)
          PopupMenuItem(value: sort, child: Text(labelFor(sort))),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: Theme.of(context).colorScheme.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.swap_vert_rounded, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const Icon(Icons.arrow_drop_down_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}

class _RecentGameTile extends StatelessWidget {
  final RecentGameDay entry;
  final VoidCallback onTap;
  const _RecentGameTile({required this.entry, required this.onTap});

  Game get game => entry.game;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wide 16/10 cover, as in the mockup rail.
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AdaptiveImage(
                    localPath: game.imagePath,
                    title: game.title,
                    catalogSlug: game.catalogSlug,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  if (!game.isOwned)
                    Positioned(
                      top: 6,
                      left: 6,
                      right: 6,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _OutsideBadge(
                          key: ValueKey('recent-outside-badge-${game.id}'),
                          label: AppLocalizations.of(context)
                              .scoreOutsideCollection,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              game.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              entry.plays == null
                  ? AppLocalizations.of(context).formatDate(entry.lastPlayedAt)
                  : AppLocalizations.of(context)
                        .dayPlaysLabel(entry.plays!, entry.wins),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: secondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _OutsideBadge extends StatelessWidget {
  final String label;
  const _OutsideBadge({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.bookmark_border,
            size: 12,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OutsideGameTile extends StatelessWidget {
  final Game game;
  final VoidCallback onTap;
  const _OutsideGameTile({required this.game, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      key: ValueKey('outside-game-${game.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: AdaptiveImage(
                localPath: game.imagePath,
                title: game.title,
                catalogSlug: game.catalogSlug,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              game.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              '${l10n.scoreOutsideCollection} • '
              '${l10n.playsCount(game.totalPlays)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: secondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddGameCta extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _AddGameCta({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: AppColors.primary.withValues(alpha: 0.55),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.12),
                  ),
                  child: const Icon(Icons.add, color: AppColors.primary),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: secondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  const _DashedBorderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(16),
    );
    final path = Path()..addRRect(rrect);
    const dash = 7.0;
    const gap = 5.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Grouped-by-day list for the "Ver tudo" sheet: day headers with
/// one aggregated row per game, initially capped at 7 days and
/// expandable with "Mostrar mais dias".
class _RecentByDayList extends StatefulWidget {
  final List<RecentDayGroup> groups;
  final String Function(DateTime day) dayLabel;
  final ValueChanged<Game> onTapGame;

  const _RecentByDayList({
    required this.groups,
    required this.dayLabel,
    required this.onTapGame,
  });

  @override
  State<_RecentByDayList> createState() => _RecentByDayListState();
}

class _RecentByDayListState extends State<_RecentByDayList> {
  static const _initialDays = 7;
  int _visibleDays = _initialDays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visible = widget.groups.take(_visibleDays).toList();
    final hasMore = widget.groups.length > _visibleDays;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      children: [
        for (final group in visible) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Text(
              widget.dayLabel(group.day),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          for (final entry in group.entries)
            ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 64,
                  height: 40,
                  child: AdaptiveImage(
                    localPath: entry.game.imagePath,
                    title: entry.game.title,
                    catalogSlug: entry.game.catalogSlug,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              title: Text(
                entry.game.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                entry.game.isOwned
                    ? entry.plays == null
                          ? l10n.formatDate(entry.lastPlayedAt)
                          : l10n.dayPlaysLabel(entry.plays!, entry.wins)
                    : '${l10n.scoreOutsideCollection} • '
                          '${entry.plays == null ? l10n.formatDate(entry.lastPlayedAt) : l10n.dayPlaysLabel(entry.plays!, entry.wins)}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => widget.onTapGame(entry.game),
            ),
        ],
        if (hasMore)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              onPressed: () => setState(() => _visibleDays += _initialDays),
              child: Text(l10n.showMoreDays),
            ),
          ),
      ],
    );
  }
}
