import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';

/// Collection home, redesigned in the approved "European game box"
/// direction: counter header, search + sort, recently-played rail,
/// informative cards and distinct empty states.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GameProvider>().loadGames();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _complexityLabel(AppLocalizations l10n, double? complexity) {
    if (complexity == null) return '';
    if (complexity < 2) return l10n.light;
    if (complexity < 3) return l10n.medium;
    if (complexity < 4) return l10n.heavy;
    return l10n.expert;
  }

  String _sortLabel(AppLocalizations l10n, GameSort sort) => switch (sort) {
    GameSort.recent => l10n.sortRecent,
    GameSort.name => l10n.sortName,
    GameSort.mostPlayed => l10n.sortMostPlayed,
    GameSort.complexity => l10n.sortComplexity,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = context.watch<GameProvider>();
    final games = provider.filteredGames;
    final recent = provider.recentlyPlayed();
    final showRecent = recent.isNotEmpty && !provider.hasActiveFilter;
    // Small collections get a dashed CTA cell so the grid never looks dead.
    final showCta = !provider.hasActiveFilter && games.length <= 5;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      // Empty/no-results states carry their own CTA; hiding the FAB
      // avoids two competing add buttons (and tap overlap).
      floatingActionButton: games.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/add-game'),
              icon: const Icon(Icons.add),
              label: Text(l10n.addGame),
            ),
      bottomNavigationBar: const BottomTabBar(activeRoute: '/'),
      body: PaperBackground(
        child: SafeArea(
          child: CustomScrollView(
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.collectionCounter(
                          provider.games.length,
                          provider.totalPlays,
                        ),
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Hand-drawn mustard underline under the counter,
                      // as in the approved mockup.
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
              ),
              SliverToBoxAdapter(
                child: AppSearchBar(
                  hint: l10n.searchGames,
                  controller: _searchController,
                  onChanged: provider.setSearchQuery,
                ),
              ),
              SliverToBoxAdapter(
                child: ChipSelector(
                  labelBuilder: l10n.categoryLabel,
                  items: [l10n.all, ...provider.categories],
                  // Provider stores the 'All' sentinel; the chip shows the
                  // localized label. Mapping both ways fixes pt/es, where
                  // selecting "Todos" used to filter everything out.
                  selected:
                      provider.selectedCategory == GameProvider.allCategories
                      ? l10n.all
                      : provider.selectedCategory,
                  onSelected: (category) => provider.setCategory(
                    category == l10n.all
                        ? GameProvider.allCategories
                        : category,
                  ),
                ),
              ),
              if (provider.isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: AppLoading()),
                )
              else if (provider.games.isEmpty)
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
                if (showRecent) ...[
                  SliverToBoxAdapter(
                    child: _SectionTitle(title: l10n.recentlyPlayed),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 148,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        itemCount: recent.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final game = recent[index];
                          return _RecentGameTile(
                            game: game,
                            onTap: () =>
                                context.push('/game-detail/${game.id}'),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: _SectionTitle(
                    title: l10n.yourGames,
                    trailing: _SortButton(
                      label: _sortLabel(l10n, provider.sort),
                      tooltip: l10n.sortBy,
                      onSelected: provider.setSort,
                      labelFor: (sort) => _sortLabel(l10n, sort),
                    ),
                  ),
                ),
                SliverPadding(
                  // Bottom padding keeps the last row clear of the FAB.
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 260,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 0.74,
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
                      final complexity = _complexityLabel(
                        l10n,
                        game.complexity,
                      );
                      return GameCard(
                        title: game.title,
                        imagePath: game.imagePath,
                        players: game.players,
                        time: game.time,
                        category: l10n.categoryLabel(game.category),
                        complexityLabel: complexity.isEmpty ? null : complexity,
                        playsLabel: game.totalPlays > 0
                            ? l10n.playsCount(game.totalPlays)
                            : null,
                        winsLabel: game.totalPlays > 0
                            ? l10n.winsPercent(game.winRate.round())
                            : null,
                        onTap: () => context.push('/game-detail/${game.id}'),
                      );
                    },
                  ),
                ),
              ],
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
  final Game game;
  final VoidCallback onTap;
  const _RecentGameTile({required this.game, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AdaptiveImage(
                localPath: game.imagePath,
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
              MaterialLocalizations.of(context)
                  .formatMediumDate(game.lastPlayed!),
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
