import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../providers/game_provider.dart';
import '../providers/wishlist_provider.dart';
import '../providers/session_timer_provider.dart';

import 'package:uuid/uuid.dart';

class GameDetailScreen extends StatefulWidget {
  final String gameId;

  const GameDetailScreen({super.key, required this.gameId});

  @override
  State<GameDetailScreen> createState() => _GameDetailScreenState();
}

class _GameDetailScreenState extends State<GameDetailScreen> {
  Game? _game;
  List<PlayRecord> _history = const [];
  bool _isLoading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadGame();
    });
  }

  Future<void> _loadGame() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final provider = context.read<GameProvider>();
      final game = await provider.getGameById(widget.gameId);
      final history = game == null
          ? const <PlayRecord>[]
          : await provider.getPlayHistory(widget.gameId);
      if (!mounted) return;
      setState(() {
        _game = game;
        _history = history;
        _isLoading = false;
        _loadFailed = game == null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(body: Center(child: AppLoading()));
    }
    if (_loadFailed || _game == null) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.error_outline,
          title: l10n.gameNotFound,
          subtitle: l10n.loadError,
          action: ElevatedButton(
            onPressed: () => context.popOrGo(),
            child: Text(l10n.goBack),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              _buildSliverAppBar(isDark),
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -30),
                  child: _buildHeader(l10n, isDark),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabBarDelegate(
                  TabBar(
                    labelColor: AppColors.primary,
                    unselectedLabelColor: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                    indicatorColor: AppColors.primary,
                    tabs: [
                      Tab(text: l10n.tabOverview),
                      Tab(text: l10n.tabPlays),
                      Tab(text: l10n.rules),
                    ],
                  ),
                  Theme.of(context).scaffoldBackgroundColor,
                ),
              ),
            ],
            body: TabBarView(
              children: [
                _tabScroll(_buildOverviewTab(context, l10n, isDark)),
                _tabScroll(_buildPlaysTab(context, l10n)),
                _tabScroll(_buildRulesTab(context, l10n)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabScroll(List<Widget> children) {
    return PaperBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
        children: children,
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n, bool isDark) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: PaperBackground(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTitleSection(isDark),
              const SizedBox(height: 16),
              _buildStatsRow(l10n, isDark),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildOverviewTab(
    BuildContext context,
    AppLocalizations l10n,
    bool isDark,
  ) {
    final lang = Localizations.localeOf(context).languageCode;
    final description = _game!.localizedDescription(lang);
    return [
      _buildStatsCards(l10n),
      const SizedBox(height: 32),
      _buildLastPlayedSection(l10n, isDark),
      const SizedBox(height: 32),
      Text(l10n.description, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      Text(
        description ?? l10n.noDescription,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 32),
      _buildWishlistButton(context, l10n),
    ];
  }

  List<Widget> _buildPlaysTab(BuildContext context, AppLocalizations l10n) {
    return [
      _buildPlayButtons(context, l10n),
      const SizedBox(height: 32),
      _buildTimerSection(context, l10n),
      const SizedBox(height: 32),
      _buildPlayHistory(context, l10n),
    ];
  }

  List<Widget> _buildRulesTab(BuildContext context, AppLocalizations l10n) {
    final lang = Localizations.localeOf(context).languageCode;
    final rules = _game!.localizedRules(lang);
    if (rules == null) {
      return [
        Text(
          l10n.noRules,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ];
    }
    return [MarkdownView(markdown: rules)];
  }

  Widget _buildSliverAppBar(bool isDark) {
    return SliverAppBar(
      expandedHeight: (_game!.imagePath ?? '').isEmpty ? 170 : 280,
      pinned: true,
      backgroundColor: Colors.transparent,
      leading: _buildCircleButton(
        icon: Icons.arrow_back_ios_new,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => context.popOrGo(),
      ),
      actions: [
        _buildCircleButton(
          icon: Icons.edit,
          tooltip: AppLocalizations.of(context).editGame,
          onPressed: () => context.push('/edit-game/${_game!.id}'),
        ),
        _buildCircleButton(
          icon: Icons.delete,
          tooltip: AppLocalizations.of(context).delete,
          color: AppColors.wine,
          onPressed: _deleteGame,
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Blurred-feel backdrop (dimmed cover) + whole box art
            // contained on top, so square covers are not cropped.
            AdaptiveImage(
              localPath: _game!.imagePath,
              title: _game!.title,
              catalogSlug: _game!.catalogSlug,
            ),
            Container(color: Colors.black.withValues(alpha: 0.35)),
            AdaptiveImage(
              localPath: _game!.imagePath,
              title: _game!.title,
              catalogSlug: _game!.catalogSlug,
              fit: BoxFit.contain,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.7),
                  ],
                  stops: const [0.5, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    VoidCallback? onPressed,
    Color? color,
    String? tooltip,
  }) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(20),
        ),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, color: color ?? Colors.white),
        ),
      ),
    );
  }

  /// Stopwatch for this play session. Kept in a provider so it survives
  /// navigating away and coming back.
  Widget _buildTimerSection(BuildContext context, AppLocalizations l10n) {
    final timer = context.watch<SessionTimerProvider>();
    final game = _game!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.sessionTimer,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            if (game.lastSessionMs != null)
              Text(
                '${l10n.lastSession}: '
                '${SessionTimer.format(Duration(milliseconds: game.lastSessionMs!))}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (timer.hasSessionForOtherGame(game.id)) ...[
          const SizedBox(height: 8),
          Text(
            l10n.sessionOtherGame,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 12),
        SessionTimer(
          isRunning: timer.isRunning && !timer.hasSessionForOtherGame(game.id),
          elapsed: timer.hasSessionForOtherGame(game.id)
              ? Duration.zero
              : timer.elapsed,
          sessionLabel: l10n.sessionTimer.toUpperCase(),
          startLabel: l10n.sessionStart,
          pauseLabel: l10n.sessionPause,
          resetLabel: l10n.sessionReset,
          finishLabel: l10n.sessionFinish,
          onStart: () =>
              context.read<SessionTimerProvider>().start(gameId: game.id),
          onPause: () => context.read<SessionTimerProvider>().pause(),
          onReset: () => context.read<SessionTimerProvider>().reset(),
          onFinish: () => _finishSession(context, l10n),
        ),
      ],
    );
  }

  /// Stops the clock, asks the result (win / loss / don't count)
  /// and, when counted, records a dated play with the duration.
  Future<void> _finishSession(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final timer = context.read<SessionTimerProvider>();
    if (timer.hasSessionForOtherGame(_game!.id)) return;
    final elapsed = timer.elapsed;
    if (elapsed <= Duration.zero) return;
    timer.pause();

    final result = await showDialog<bool?>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.sessionResultTitle),
        content: Text(l10n.sessionResultBody(SessionTimer.format(elapsed))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: Text(l10n.dontCount),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.playLost),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.playWon),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    // null = "Don't count": keep only the last-session duration.
    timer.finish();
    final closeOverlay = showSavingOverlay(context, label: l10n.saving);
    try {
      final updated = _game!.copyWith(
        lastSessionMs: elapsed.inMilliseconds,
        updatedAt: DateTime.now(),
      );
      await context.read<GameProvider>().updateGame(updated);
      if (result != null && context.mounted) {
        await context.read<GameProvider>().recordPlay(
          _game!.id,
          result,
          durationMs: elapsed.inMilliseconds,
        );
      }
      closeOverlay();
      if (!mounted) return;
      context.read<SessionTimerProvider>().reset();
      await _loadGame();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == null
                ? '${l10n.sessionSaved}: ${SessionTimer.format(elapsed)}'
                : result
                ? l10n.recordedWin
                : l10n.recordedLoss,
          ),
        ),
      );
    } catch (_) {
      closeOverlay();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  /// Sends this game to the wishlist with its title, cover, player count and
  /// play time already filled in, so nothing has to be retyped.
  Widget _buildWishlistButton(BuildContext context, AppLocalizations l10n) {
    final wishlist = context.watch<WishlistProvider>();
    final game = _game!;
    final already = wishlist.findByTitle(game.title);

    return SizedBox(
      width: double.infinity,
      child: already == null
          ? AppButton(
              label: l10n.addToWishlist,
              icon: Icons.favorite_border,
              isSecondary: true,
              onPressed: () => _addToWishlist(context, game, wishlist),
            )
          : AppButton(
              label: l10n.alreadyOnWishlist,
              icon: Icons.favorite,
              isSecondary: true,
              onPressed: () => context.go('/wishlist'),
            ),
    );
  }

  Future<void> _addToWishlist(
    BuildContext context,
    Game game,
    WishlistProvider wishlist,
  ) async {
    final item = WishlistItem(
      id: const Uuid().v4(),
      title: game.title,
      imagePath: game.imagePath,
      players: game.players,
      time: game.time,
      category: game.category,
      createdAt: DateTime.now(),
    );

    await context.read<WishlistProvider>().addItem(item);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${game.title} ${AppLocalizations.of(context).addedToWishlist}',
        ),
      ),
    );
  }

  Widget _buildTitleSection(bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            _game!.title,
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.sage.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(9999),
          ),
          child: Text(
            AppLocalizations.of(context)
                .categoryLabel(_game!.category)
                .toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.sageDark,
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(AppLocalizations l10n, bool isDark) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    // Wrap: "3-4 jogadores" + "60-120 min" overflowed a plain Row on
    // narrow phones in pt/es.
    return Wrap(
      spacing: 24,
      runSpacing: 8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.group, color: AppColors.petrol, size: 20),
            const SizedBox(width: 8),
            Text(l10n.playerRangeLabel(_game!.players), style: style),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.timer, color: AppColors.sageDark, size: 20),
            const SizedBox(width: 8),
            Text(l10n.displayPlayTime(_game!.time), style: style),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsCards(AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: StatCard(
            value: '${_game!.totalPlays}',
            label: l10n.totalPlays,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: StatCard(
            value: '${_game!.winRate.toStringAsFixed(0)}%',
            label: l10n.winRate,
          ),
        ),
      ],
    );
  }

  Widget _buildLastPlayedSection(AppLocalizations l10n, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.lastPlayed, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        ThemeContainer(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              DateBox(date: _game!.lastPlayed),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _game!.lastPlayed != null
                          ? l10n.weekdayName(_game!.lastPlayed!)
                          : l10n.neverPlayed,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _game!.lastPlayed != null
                          ? l10n.playedAgo(_game!.lastPlayed!)
                          : l10n.addPlaySession,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Dated play history (newest first) with per-play removal, so a
  /// mistaken win/loss tap can be undone.
  Widget _buildPlayHistory(BuildContext context, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.playHistory,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        if (_history.isEmpty)
          Text(
            l10n.playHistoryEmpty,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          )
        else
          ThemeContainer(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                for (var i = 0; i < _history.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _history[i].won
                          ? Icons.emoji_events
                          : Icons.sentiment_dissatisfied,
                      color: _history[i].won
                          ? AppColors.mustard
                          : AppColors.wine,
                    ),
                    title: Text(_history[i].won ? l10n.playWon : l10n.playLost),
                    subtitle: Text(
                      _history[i].durationMs == null
                          ? '${_formatPlayDate(_history[i].playedAt)} • —'
                          : '${_formatPlayDate(_history[i].playedAt)} • '
                                '${SessionTimer.format(Duration(milliseconds: _history[i].durationMs!))}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: l10n.delete,
                      onPressed: () => _deletePlay(context, l10n, _history[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  static String _formatPlayDate(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  Future<void> _deletePlay(
    BuildContext context,
    AppLocalizations l10n,
    PlayRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.confirmDelete),
        content: Text(l10n.playDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<GameProvider>().deletePlayRecord(_game!.id, record);
      if (!mounted) return;
      await _loadGame();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.playRemoved)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.deleteError)));
    }
  }

  Widget _buildPlayButtons(BuildContext context, AppLocalizations l10n) {
    return ActionButtonsRow(
      buttons: [
        ActionButtonConfig(
          label: l10n.won,
          icon: Icons.emoji_events,
          onPressed: () => _recordPlay(context, true),
        ),
        ActionButtonConfig(
          label: l10n.lost,
          icon: Icons.sentiment_dissatisfied,
          isSecondary: true,
          onPressed: () => _recordPlay(context, false),
        ),
      ],
    );
  }

  void _editGame() => context.push('/edit-game/${_game!.id}');

  Future<void> _deleteGame() async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      name: _game!.title,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<GameProvider>().deleteGame(_game!.id);
      if (!mounted) return;
      context.popOrGo();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).deleteError)),
      );
    }
  }

  Future<void> _recordPlay(BuildContext context, bool won) async {
    final closeOverlay = showSavingOverlay(
      context,
      label: AppLocalizations.of(context).saving,
    );
    try {
      await context.read<GameProvider>().recordPlay(_game!.id, won);
      closeOverlay();
      if (!mounted) return;
      await _loadGame();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            won
                ? AppLocalizations.of(context).recordedWin
                : AppLocalizations.of(context).recordedLoss,
          ),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (_) {
      closeOverlay();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveError)),
      );
    }
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color background;

  const _TabBarDelegate(this.tabBar, this.background);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: background, child: tabBar);
  }

  @override
  bool shouldRebuild(_TabBarDelegate oldDelegate) =>
      tabBar != oldDelegate.tabBar || background != oldDelegate.background;
}
