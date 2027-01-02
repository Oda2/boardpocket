import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/category_normalize.dart';
import '../../data/models/models.dart';
import '../providers/providers.dart';
import '../../data/services/onboarding_service.dart';
import '../../data/repositories/mesa_repository.dart';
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
  static const _friendsCategory = GameProvider.friendsCategory;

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

  /// Unified filter / "what to play now?" sheet: the search filter
  /// button and the "O que jogar agora?" shortcut open the same place,
  /// combining sort, category and play-now constraints in one scroll.
  void _showFilterSheet(BuildContext context, GameProvider provider) {
    final l10n = AppLocalizations.of(context);
    var players = provider.playerCount ?? 3;
    var minutes = (provider.maxMinutes ?? 60).clamp(15, 120);
    var complexity = provider.maxComplexity ?? 3.0;
    var dusty = provider.notPlayedMonths == 3;
    var onlyOwned = provider.onlyOwned;

    int count() {
      final cutoff = DateTime.now().subtract(const Duration(days: 90));
      final pool = onlyOwned ? provider.games : provider.allGames;
      final query = provider.searchQuery.trim().toLowerCase();
      final category = provider.selectedCategory;
      return pool.where((g) {
        if (category == _friendsCategory) return false;
        if (category != GameProvider.allCategories &&
            !sameCategory(g.category, category)) {
          return false;
        }
        if (query.isNotEmpty && !g.title.toLowerCase().contains(query)) {
          return false;
        }
        final min = g.minPlayers, max = g.maxPlayers;
        if (min == null && max == null) return false;
        if (min != null && players < min) return false;
        if (max != null && players > max) return false;
        if (g.playTime == null || g.playTime! > minutes) return false;
        if (g.complexity == null || g.complexity! > complexity) {
          return false;
        }
        if (dusty && g.lastPlayed != null && !g.lastPlayed!.isBefore(cutoff)) {
          return false;
        }
        if (provider.neverPlayedOnly &&
            !(g.totalPlays == 0 && g.lastPlayed == null)) {
          return false;
        }
        if (provider.recentlyAddedOnly &&
            !g.createdAt.isAfter(
              DateTime.now().subtract(const Duration(days: 30)),
            )) {
          return false;
        }
        return true;
      }).length;
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: Consumer<GameProvider>(
          builder: (context, provider, _) => StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              final theme = Theme.of(sheetContext);
              final found = count();
              final levels = <(double, String, IconData)>[
                (2.0, l10n.complexityLight, Icons.looks_one_outlined),
                (3.0, l10n.complexityModerate, Icons.drag_handle_rounded),
                (5.0, l10n.complexityChallenging, Icons.bar_chart_rounded),
              ];
              final levelIndex = levels.indexWhere((l) => l.$1 == complexity);
              Widget card(Widget child) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Material(type: MaterialType.transparency, child: child),
              );
              return SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.92,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.whatToPlayNow,
                                style: theme.textTheme.headlineSmall,
                              ),
                            ),
                            IconButton(
                              tooltip: MaterialLocalizations.of(sheetContext)
                                  .closeButtonTooltip,
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => Navigator.of(sheetContext).pop(),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.filters,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            TextButton(
                              key: const ValueKey('filter-sheet-clear'),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                textStyle: theme.textTheme.labelMedium,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                provider.clearFilters();
                                Navigator.of(sheetContext).pop();
                              },
                              child: Text(l10n.clearFilters),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(l10n.sortBy, style: theme.textTheme.titleMedium),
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
                        Text(l10n.category, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              avatar: const Icon(
                                Icons.grid_view_rounded,
                                size: 16,
                              ),
                              label: Text(l10n.all),
                              selected:
                                  provider.selectedCategory ==
                                  GameProvider.allCategories,
                              onSelected: (_) => provider.setCategory(
                                GameProvider.allCategories,
                              ),
                            ),
                            for (final category in provider.categories)
                              ChoiceChip(
                                avatar: Icon(_categoryIcon(category), size: 16),
                                label: Text(l10n.categoryLabel(category)),
                                selected: provider.selectedCategory == category,
                                onSelected: (_) =>
                                    provider.setCategory(category),
                              ),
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
                              avatar: const Icon(
                                Icons.people_outline,
                                size: 16,
                              ),
                              label: Text(l10n.friendsGames),
                              selected:
                                  provider.selectedCategory == _friendsCategory,
                              onSelected: (_) =>
                                  provider.setCategory(_friendsCategory),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        card(
                          Row(
                            children: [
                              const Icon(
                                Icons.people_outline,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.playersAtTable,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    Text(
                                      l10n.peopleCount(players),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton.outlined(
                                style: IconButton.styleFrom(
                                  minimumSize: const Size(36, 36),
                                  padding: EdgeInsets.zero,
                                ),
                                key: const ValueKey('play-now-players-minus'),
                                tooltip: '-',
                                icon: const Icon(Icons.remove),
                                onPressed: players <= 1
                                    ? null
                                    : () => setSheetState(() => players--),
                              ),
                              Container(
                                width: 40,
                                height: 40,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: AppColors.sageDark,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$players',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              IconButton.outlined(
                                style: IconButton.styleFrom(
                                  minimumSize: const Size(36, 36),
                                  padding: EdgeInsets.zero,
                                ),
                                key: const ValueKey('play-now-players-plus'),
                                tooltip: '+',
                                icon: const Icon(Icons.add),
                                onPressed: players >= 8
                                    ? null
                                    : () => setSheetState(() => players++),
                              ),
                            ],
                          ),
                        ),
                        card(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.schedule_outlined,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      l10n.maxDuration,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  Text(
                                    l10n.upToMinutes(minutes),
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: AppColors.primary),
                                  ),
                                ],
                              ),
                              Slider(
                                key: const ValueKey('play-now-minutes'),
                                value: minutes.toDouble(),
                                min: 15,
                                max: 120,
                                divisions: 7,
                                label: l10n.upToMinutes(minutes),
                                onChanged: (v) =>
                                    setSheetState(() => minutes = v.round()),
                              ),
                              Row(
                                children: [
                                  for (final mark in [
                                    '15 min',
                                    '30 min',
                                    '60 min',
                                    '90 min',
                                    '120 min+',
                                  ])
                                    Expanded(
                                      child: Text(
                                        mark,
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        card(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.bar_chart_rounded,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      l10n.complexity,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      l10n.upToComplexity(
                                        complexity.toStringAsFixed(0),
                                      ),
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  for (var i = 0; i < levels.length; i++) ...[
                                    if (i > 0) const SizedBox(width: 8),
                                    Expanded(
                                      child: InkWell(
                                        key: ValueKey('play-now-complexity-$i'),
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => setSheetState(
                                          () => complexity = levels[i].$1,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 16,
                                            horizontal: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: complexity == levels[i].$1
                                                ? AppColors.primary
                                                : theme
                                                      .colorScheme
                                                      .secondaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: complexity == levels[i].$1
                                                  ? AppColors.primary
                                                  : theme
                                                        .colorScheme
                                                        .outlineVariant,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(
                                                levels[i].$3,
                                                size: 26,
                                                color:
                                                    complexity == levels[i].$1
                                                    ? Colors.white
                                                    : theme
                                                          .colorScheme
                                                          .onSurface,
                                              ),
                                              const SizedBox(height: 6),
                                              FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  levels[i].$2,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        complexity ==
                                                            levels[i].$1
                                                        ? Colors.white
                                                        : theme
                                                              .colorScheme
                                                              .onSurface,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '≤ ${levels[i].$1.toStringAsFixed(0)}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      complexity == levels[i].$1
                                                      ? Colors.white.withValues(
                                                          alpha: 0.85,
                                                        )
                                                      : theme
                                                            .colorScheme
                                                            .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 8),
                              Center(
                                child: Text(
                                  l10n.levelSelected(
                                    (levelIndex < 0 ? 1 : levelIndex) + 1,
                                  ),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        card(
                          Column(
                            children: [
                              SwitchListTile(
                                key: const ValueKey('play-now-dusty'),
                                contentPadding: EdgeInsets.zero,
                                secondary: const Icon(
                                  Icons.calendar_month_outlined,
                                  color: AppColors.primary,
                                ),
                                title: Text(l10n.notPlayed3Months),
                                subtitle: Text(l10n.notPlayed3MonthsSub),
                                value: dusty,
                                onChanged: (v) =>
                                    setSheetState(() => dusty = v),
                              ),
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final m in const [1, 3, 6, 12])
                                      ChoiceChip(
                                        label: Text(l10n.monthsCount(m)),
                                        selected: provider.notPlayedMonths == m,
                                        onSelected: (sel) => provider
                                            .setNotPlayedMonths(sel ? m : null),
                                      ),
                                    ChoiceChip(
                                      label: Text(l10n.neverPlayed),
                                      selected: provider.neverPlayedOnly,
                                      onSelected: provider.setNeverPlayedOnly,
                                    ),
                                    ChoiceChip(
                                      label: Text(l10n.recentlyAdded),
                                      selected: provider.recentlyAddedOnly,
                                      onSelected: provider.setRecentlyAddedOnly,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        card(
                          SwitchListTile(
                            key: const ValueKey('play-now-owned'),
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(
                              Icons.favorite_border_rounded,
                              color: AppColors.primary,
                            ),
                            title: Text(l10n.onlyOwned),
                            subtitle: Text(l10n.onlyOwnedSub),
                            value: onlyOwned,
                            onChanged: (v) =>
                                setSheetState(() => onlyOwned = v),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.mustard.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.lightbulb_outline_rounded,
                                color: AppColors.mustardDark,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.playNowTip(players, minutes, found),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          key: const ValueKey('play-now-show'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            provider.setPlayerCount(players);
                            provider.setMaxMinutes(minutes);
                            provider.setMaxComplexity(complexity);
                            provider.setNotPlayedMonths(dusty ? 3 : null);
                            provider.setOnlyOwned(onlyOwned);
                            Navigator.of(sheetContext).pop();
                            _scrollToTop();
                          },
                          icon: const Icon(Icons.arrow_forward_rounded),
                          iconAlignment: IconAlignment.end,
                          label: Text(l10n.showGames),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.gamesFound(found),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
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

  /// Long-press on a collection game: same options sheet as the
  /// detail overflow menu, plus start match / edit / remove
  /// (print 2 Jan 2027). Short tap still opens the detail.
  Future<void> _openGameActions(
    BuildContext context,
    AppLocalizations l10n,
    Game game,
  ) async {
    final repo =
        context.read<GameProvider>().mesaRepository ?? MesaRepository();
    var hasActiveLoan = false;
    var hasActiveExit = false;
    try {
      hasActiveLoan = (await repo.loans(gameId: game.id))
          .any((loan) => loan.isActive);
      hasActiveExit = (await repo.exits(gameId: game.id))
          .any((exit) => exit.isActive);
    } catch (_) {}
    if (!context.mounted) return;
    final onWishlist =
        context.read<WishlistProvider>().findByTitle(game.title) != null;
    final action = await showGameActionsSheet(
      context,
      title: game.title,
      options: [
        GameActionOption(
          value: 'start',
          key: const ValueKey('collection-action-start'),
          icon: Icons.play_arrow_rounded,
          label: l10n.startMatch,
        ),
        GameActionOption(
          value: 'edit',
          key: const ValueKey('collection-action-edit'),
          icon: Icons.edit_outlined,
          label: l10n.editGame,
        ),
        GameActionOption(
          value: 'wishlist',
          key: const ValueKey('game-wishlist-action'),
          icon: onWishlist ? Icons.favorite : Icons.favorite_border,
          label: onWishlist ? l10n.alreadyOnWishlist : l10n.addToWishlist,
        ),
        if (hasActiveExit)
          GameActionOption(
            value: 'back',
            key: const ValueKey('former-back'),
            icon: Icons.undo_rounded,
            label: l10n.formerBack,
          )
        else if (game.isOwned && hasActiveLoan)
          GameActionOption(
            value: 'return',
            key: const ValueKey('loan-return'),
            icon: Icons.inbox_outlined,
            label: l10n.loanReturn,
          )
        else if (game.isOwned) ...[
          GameActionOption(
            value: 'lend',
            key: const ValueKey('loan-lend'),
            icon: Icons.outbox_outlined,
            label: l10n.loanLend,
          ),
          GameActionOption(
            value: 'exit',
            key: const ValueKey('former-register'),
            icon: Icons.history_outlined,
            label: l10n.formerRegisterExit,
          ),
        ],
        GameActionOption(
          value: 'delete',
          key: const ValueKey('collection-action-delete'),
          icon: Icons.delete_outline,
          label: l10n.delete,
          destructive: true,
        ),
      ],
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case 'start':
        context.push('/score?gameId=${Uri.encodeQueryComponent(game.id)}');
      case 'edit':
        context.push('/edit-game/${game.id}');
      case 'wishlist':
        if (onWishlist) {
          context.push('/wishlist');
        } else {
          await context.read<WishlistProvider>().addItem(
            WishlistItem(
              id: 'wishlist-${game.id}',
              title: game.title,
              imagePath: game.imagePath,
              players: game.players,
              time: game.time,
              category: game.category,
              createdAt: DateTime.now(),
            ),
          );
        }
      case 'lend':
        await showGameLoanSheet(context, game: game, repository: repo);
      case 'exit':
        await showGameExitSheet(context, game: game, repository: repo);
      case 'return':
        final loan = (await repo.loans(gameId: game.id))
            .where((loan) => loan.isActive)
            .firstOrNull;
        if (loan != null) await repo.returnLoan(loan);
        if (context.mounted) {
          await context.read<GameProvider>().loadGames();
        }
      case 'back':
        final exit = (await repo.exits(gameId: game.id))
            .where((exit) => exit.isActive)
            .firstOrNull;
        if (exit != null) await repo.markExitReturned(exit);
        if (context.mounted) {
          await context.read<GameProvider>().updateGame(
            game.copyWith(
              isOwned: true,
              isFormer: false,
              updatedAt: DateTime.now(),
            ),
          );
        }
      case 'delete':
        final confirmed = await showConfirmDeleteDialog(
          context,
          name: game.title,
        );
        if (confirmed && context.mounted) {
          await context.read<GameProvider>().deleteGame(game.id);
        }
    }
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

  /// Visible category row: Todos · De amigos · Emprestado ·
  /// Já tive · Lista de Desejos (last, print 2 Jan 2027).
  /// Friends' games are a category of the collection, never hidden
  /// inside the filter sheet and never in the shelf count.
  Widget _categoryChips(
    BuildContext context,
    AppLocalizations l10n,
    GameProvider provider,
  ) {
    final friendsCount = provider.outsideCollectionGames.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
      child: Row(
        key: const ValueKey('collection-category-chips'),
        children: [
          ChoiceChip(
            key: const ValueKey('category-chip-all'),
            avatar: const Icon(Icons.grid_view_rounded, size: 16),
            label: Text(l10n.all),
            selected: provider.selectedCategory == GameProvider.allCategories,
            onSelected: (_) {
              provider.setCategory(GameProvider.allCategories);
              _scrollToTop();
            },
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const ValueKey('category-chip-friends'),
            avatar: const Icon(Icons.people_outline, size: 16),
            label: Text(
              friendsCount > 0
                  ? '${l10n.friendsGames} ($friendsCount)'
                  : l10n.friendsGames,
            ),
            selected: provider.selectedCategory == _friendsCategory,
            onSelected: (_) {
              provider.setCategory(_friendsCategory);
              _scrollToTop();
            },
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const ValueKey('category-chip-loaned'),
            avatar: const Icon(Icons.outbox_outlined, size: 16),
            label: Text(
              provider.loanedGames.isNotEmpty
                  ? '${l10n.loanCategory} (${provider.loanedGames.length})'
                  : l10n.loanCategory,
            ),
            selected: provider.selectedCategory == GameProvider.loanedCategory,
            onSelected: (_) {
              provider.setCategory(GameProvider.loanedCategory);
              _scrollToTop();
            },
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const ValueKey('category-chip-former'),
            avatar: const Icon(Icons.history_outlined, size: 16),
            label: Text(
              provider.formerGames.isNotEmpty
                  ? '${l10n.formerCategory} (${provider.formerGames.length})'
                  : l10n.formerCategory,
            ),
            selected: provider.selectedCategory == GameProvider.formerCategory,
            onSelected: (_) {
              provider.setCategory(GameProvider.formerCategory);
              _scrollToTop();
            },
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const ValueKey('category-chip-wishlist'),
            avatar: const Icon(Icons.favorite_border_rounded, size: 16),
            label: Text(l10n.wishlist),
            selected: false,
            onSelected: (_) => context.push('/wishlist'),
          ),
        ],
      ),
    );
  }

  /// Owner filter inside De amigos: whose game is it?
  Widget _ownerChips(
    BuildContext context,
    AppLocalizations l10n,
    GameProvider provider,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Row(
        key: const ValueKey('friends-owner-chips'),
        children: [
          ChoiceChip(
            key: const ValueKey('friends-owner-all'),
            label: Text(l10n.friendsAllOwners),
            selected: provider.friendOwner == null,
            onSelected: (_) => provider.setFriendOwner(null),
          ),
          for (final owner in provider.friendOwners) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              key: ValueKey('friends-owner-$owner'),
              avatar: const Icon(Icons.person_outline, size: 16),
              label: Text(owner),
              selected: provider.friendOwner == owner,
              onSelected: (sel) => provider.setFriendOwner(sel ? owner : null),
            ),
          ],
        ],
      ),
    );
  }

  /// Active filters stay visible inside Collection (never a dead-end
  /// screen): each chip removes only itself, Limpar/back restores
  /// the home hero and sections in one tap.
  Widget _activeFilterBar(
    BuildContext context,
    AppLocalizations l10n,
    GameProvider provider,
  ) {
    // The visible category row already shows friends/loaned/former
    // selected, and the owner row shows the owner: repeating them
    // here was a third redundant chip level (print 2 Jan 2027).
    // Only filters with no visible row above get a removable chip;
    // back/clear below and the Todos chip restore the home view.
    final visibleCategory =
        provider.selectedCategory == _friendsCategory ||
        provider.selectedCategory == GameProvider.loanedCategory ||
        provider.selectedCategory == GameProvider.formerCategory;
    final chips = <Widget>[
      if (provider.selectedCategory != GameProvider.allCategories &&
          !visibleCategory)
        InputChip(
          key: const ValueKey('active-filter-category'),
          label: Text(l10n.categoryLabel(provider.selectedCategory)),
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
    if (chips.isEmpty) return const SizedBox.shrink();
    // One compact row integrated under the category chips.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: Row(
        key: const ValueKey('active-filter-bar'),
        children: [
          IconButton(
            key: const ValueKey('collection-filter-back'),
            tooltip: l10n.backToCollection,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            onPressed: () => _clearAllFilters(provider),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final chip in chips) ...[chip, const SizedBox(width: 8)],
                ],
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('clear-active-filters'),
            onPressed: () => _clearAllFilters(provider),
            child: Text(l10n.clearAll),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = context.watch<GameProvider>();
    final games = provider.filteredGames;
    final outsideGames = provider.outsideCollectionGames;
    // Friends' games live in their own category and as score-wizard
    // suggestions; the main "outside collection" rail only carries
    // games the user actually tracked outside the shelf.
    final homeOutsideGames = [
      for (final game in outsideGames)
        if ((game.ownerName ?? '').trim().isEmpty) game,
    ];
    final recentGroups = provider.recentByDay;
    final friendsSelected = provider.selectedCategory == _friendsCategory;
    final loanedSelected =
        provider.selectedCategory == GameProvider.loanedCategory;
    final formerSelected =
        provider.selectedCategory == GameProvider.formerCategory;
    final showRecent =
        !friendsSelected &&
        recentGroups.isNotEmpty &&
        !provider.hasActiveFilter;
    // No dashed add cell: the FAB is the single add action.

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
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(child: BrandLogo()),
                            IconButton(
                              key: const ValueKey('collection-wishlist-button'),
                              tooltip: l10n.wishlist,
                              icon: const Icon(Icons.favorite_border_rounded),
                              color: AppColors.primary,
                              onPressed: () => context.push('/wishlist'),
                            ),
                            IconButton(
                              key: const ValueKey('share-collection-button'),
                              tooltip: l10n.shareCollection,
                              icon: const Icon(Icons.share_outlined),
                              color: AppColors.primary,
                              onPressed: () => showCollectionShareSheet(
                                context,
                                provider.games,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(switch (DateTime.now().hour) {
                          < 12 => l10n.greetingMorning,
                          < 18 => l10n.greetingAfternoon,
                          _ => l10n.greetingEvening,
                        }, style: Theme.of(context).textTheme.titleLarge),
                        Text(
                          l10n.yourCollection,
                          style: Theme.of(context).textTheme.displaySmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.gamesOnShelf(provider.games.length),
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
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
                  child: _categoryChips(context, l10n, provider),
                ),
                if (friendsSelected && provider.friendOwners.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _ownerChips(context, l10n, provider),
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
                    ..._outsideSlivers(context, l10n, homeOutsideGames),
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
                else if (games.isEmpty && (loanedSelected || formerSelected))
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      illustration: const OwlIllustration(size: 120),
                      icon: loanedSelected
                          ? Icons.outbox_outlined
                          : Icons.history_outlined,
                      title: loanedSelected
                          ? l10n.loanCategory
                          : l10n.formerCategory,
                      subtitle: loanedSelected
                          ? l10n.loanEmptyCategory
                          : l10n.formerEmptyCategory,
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
                  if (!friendsSelected && !loanedSelected && !formerSelected)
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
                    // One compact rail (print 2 Jan 2027): three
                    // day groups of large cards stole the focus
                    // from the collection. Flattened, capped at 8
                    // small tiles; "Ver tudo" keeps the full
                    // grouped-by-day history.
                    SliverToBoxAdapter(
                      child: SizedBox(
                        key: const ValueKey('recent-rail'),
                        height: 166,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          itemCount: [
                            for (final group in recentGroups) ...group.entries,
                          ].take(8).length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final entry = [
                              for (final group in recentGroups)
                                ...group.entries,
                            ][index];
                            return _RecentGameTile(
                              entry: entry,
                              compact: true,
                              onTap: () =>
                                  context.push('/game-detail/${entry.game.id}'),
                              onLongPress: () =>
                                  _openGameActions(context, l10n, entry.game),
                            );
                          },
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 8)),
                  ],
                  SliverToBoxAdapter(
                    child: _SectionTitle(
                      title: friendsSelected
                          ? l10n.friendsGames
                          : l10n.yourCollection,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.gamesFound(games.length),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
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
                        ],
                      ),
                    ),
                  ),
                  if (_listView)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        0,
                        24,
                        homeOutsideGames.isNotEmpty &&
                                !friendsSelected &&
                                !provider.hasActiveFilter
                            ? 24
                            : 96,
                      ),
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
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    AdaptiveImage(
                                      localPath: game.imagePath,
                                      title: game.title,
                                      catalogSlug: game.catalogSlug,
                                    ),
                                    if (provider.isLoaned(game.id))
                                      LoanRibbon(
                                        label: l10n.loanRibbon,
                                        scale: 0.6,
                                      ),
                                  ],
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
                                if (!game.isOwned &&
                                    (game.ownerName ?? '').isNotEmpty)
                                  l10n.friendsOwnedBy(game.ownerName!),
                                if (!game.isOwned)
                                  (game.totalPlays > 0 ||
                                          game.lastPlayed != null)
                                      ? l10n.friendsAlreadyPlayed
                                      : l10n.friendsNeverPlayed,
                              ].where((e) => e.isNotEmpty).join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(l10n.playsCount(game.totalPlays)),
                            onTap: () =>
                                context.push('/game-detail/${game.id}'),
                            onLongPress: () =>
                                _openGameActions(context, l10n, game),
                          );
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      // Bottom padding keeps the last row clear of the FAB.
                      padding: EdgeInsets.fromLTRB(
                        24,
                        0,
                        24,
                        homeOutsideGames.isNotEmpty &&
                                !friendsSelected &&
                                !provider.hasActiveFilter
                            ? 24
                            : 96,
                      ),
                      sliver: SliverGrid.builder(
                        // Fixed compact height: an aspect cell grew
                        // with the column width and left a tall void
                        // between meta and footer on wide screens.
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          // Mockup: three compact columns, square
                          // covers, name + dot meta underneath.
                          crossAxisCount: MediaQuery.sizeOf(context).width > 900
                              ? 5
                              : 3,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 16,
                          mainAxisExtent:
                              ((MediaQuery.sizeOf(context).width - 48 - 24) /
                                      (MediaQuery.sizeOf(context).width > 900
                                          ? 5
                                          : 3))
                                  .clamp(72.0, 220.0) +
                              (friendsSelected ? 74 : 52),
                        ),
                        itemCount: games.length,
                        itemBuilder: (context, index) {
                          final game = games[index];
                          return _CompactGameTile(
                            game: game,
                            loaned: provider.isLoaned(game.id),
                            loanRibbonLabel: l10n.loanRibbon,
                            complexity: game.complexity,
                            meta: [
                              l10n.playerRangeLabel(game.players),
                              l10n.displayPlayTime(game.time),
                            ].where((e) => e.isNotEmpty).join(' • '),
                            ownerLabel:
                                !game.isOwned &&
                                    (game.ownerName ?? '').isNotEmpty
                                ? l10n.friendsOwnedBy(game.ownerName!)
                                : null,
                            playedLabel: game.isOwned
                                ? null
                                : (game.totalPlays > 0 ||
                                      game.lastPlayed != null)
                                ? '${l10n.friendsAlreadyPlayed} · ${l10n.playsCount(game.totalPlays)}'
                                : l10n.friendsNeverPlayed,
                            onTap: () =>
                                context.push('/game-detail/${game.id}'),
                            onLongPress: () =>
                                _openGameActions(context, l10n, game),
                          );
                        },
                      ),
                    ),
                  // Outside-collection games belong after the owned
                  // shelf, never before "Minha coleção".
                  if (!friendsSelected &&
                      !provider.hasActiveFilter &&
                      homeOutsideGames.isNotEmpty) ...[
                    ..._outsideSlivers(context, l10n, homeOutsideGames),
                    const SliverToBoxAdapter(child: SizedBox(height: 96)),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact mockup tile: square cover, name, green-dot meta line.
class _CompactGameTile extends StatelessWidget {
  final Game game;
  final bool loaned;
  final String loanRibbonLabel;
  final double? complexity;
  final String meta;
  final String? ownerLabel;
  final String? playedLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const _CompactGameTile({
    required this.game,
    this.loaned = false,
    this.loanRibbonLabel = '',
    this.complexity,
    required this.meta,
    required this.ownerLabel,
    this.playedLabel,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: ValueKey('collection-tile-${game.id}'),
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AdaptiveImage(
                    localPath: game.imagePath,
                    title: game.title,
                    catalogSlug: game.catalogSlug,
                    fit: BoxFit.cover,
                  ),
                  if (loaned) LoanRibbon(label: loanRibbonLabel),
                  if (complexity != null)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        key: ValueKey('collection-complexity-${game.id}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bar_chart_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              complexity!.toStringAsFixed(1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            game.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (meta.isNotEmpty)
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppColors.sageDark,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          if (ownerLabel != null)
            Text(
              ownerLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          if (playedLabel != null)
            Row(
              children: [
                Icon(
                  game.totalPlays > 0 || game.lastPlayed != null
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  size: 13,
                  color: game.totalPlays > 0 || game.lastPlayed != null
                      ? AppColors.sageDark
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    playedLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
        ],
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
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.eco_outlined, color: AppColors.sageDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.homeShelf,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              TextButton.icon(
                key: const ValueKey('table-today-see-all'),
                onPressed: onPlayNow,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: Text(l10n.seeAll),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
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
                                if (game.complexity != null)
                                  game.complexity!.toStringAsFixed(1),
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
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        height: 168,
                        child: AdaptiveImage(
                          localPath: game.imagePath,
                          title: game.title,
                          catalogSlug: game.catalogSlug,
                          // Whole box art at its own aspect: cover
                          // stretched/cropped small covers into a
                          // blurry half-card.
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _TableChip(
                    key: const ValueKey('table-chip-never'),
                    icon: Icons.inventory_2_outlined,
                    badge: provider.neverPlayedCount,
                    label: l10n.neverPlayedLabel,
                    selected: provider.neverPlayedOnly,
                    onTap: onNeverPlayed,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TableChip(
                    key: const ValueKey('table-chip-dusty'),
                    icon: Icons.nightlight_outlined,
                    badge: provider.dustyCount,
                    label: l10n.dustyLabel,
                    selected: provider.notPlayedMonths == 3,
                    onTap: onDusty,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TableChip(
                    key: const ValueKey('table-chip-play-now'),
                    icon: Icons.help_outline_rounded,
                    label: l10n.whatToPlayNow,
                    highlighted: true,
                    onTap: onPlayNow,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TableChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final int? badge;
  final bool highlighted;
  final bool selected;
  final VoidCallback onTap;
  const _TableChip({
    super.key,
    required this.icon,
    required this.label,
    this.badge,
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
          ? AppColors.mustard
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          // One fixed height for the three cards: a one-line label
          // ("Nunca jogados") and a two-line one ("Empoeirados
          // 3+ meses") must not shift icon or text between cards.
          height: 88,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.primary : theme.colorScheme.outline,
              width: selected ? 2 : 1,
            ),
          ),
          child: Stack(
            children: [
              // Fill the card so icon and label center on the card
              // itself, not on the label's own width.
              Positioned.fill(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      selected ? Icons.check_circle_rounded : icon,
                      size: 22,
                      color: highlighted ? Colors.black87 : AppColors.primary,
                    ),
                    const SizedBox(height: 6),
                    // Reserve two lines for every label so one-line
                    // labels sit at the same height as two-line ones.
                    SizedBox(
                      height: 32,
                      child: Center(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: highlighted ? Colors.black87 : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (badge != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 22,
                      minHeight: 22,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

class _RecentGameTile extends StatelessWidget {
  final RecentGameDay entry;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool compact;
  const _RecentGameTile({
    required this.entry,
    required this.onTap,
    this.onLongPress,
    this.compact = false,
  });

  Game get game => entry.game;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      key: ValueKey('recent-tile-${game.id}'),
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: compact ? 104 : 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wide 16/10 cover, as in the mockup rail.
            AspectRatio(
              aspectRatio: compact ? 1 : 16 / 10,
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
