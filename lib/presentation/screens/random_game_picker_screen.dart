import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../providers/providers.dart';

class RandomGamePickerScreen extends StatefulWidget {
  const RandomGamePickerScreen({super.key});

  @override
  State<RandomGamePickerScreen> createState() => _RandomGamePickerScreenState();
}

class _RandomGamePickerScreenState extends State<RandomGamePickerScreen> {
  Game? _selectedGame;
  bool _isAnimating = false;
  int _pickGeneration = 0;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GameProvider>().loadGames();
    });
  }

  void _pickRandomGame(List<Game> games) {
    if (games.isEmpty || _isAnimating) return;
    setState(() {
      _isAnimating = true;
      _selectedGame = null;
    });

    final generation = ++_pickGeneration;
    int iterations = 0;
    const maxIterations = 20;

    Future.doWhile(() async {
      await Future.delayed(Duration(milliseconds: 50 + (iterations * 20)));
      if (!mounted || generation != _pickGeneration) return false;
      setState(() => _selectedGame = games[_random.nextInt(games.length)]);
      iterations++;
      return iterations < maxIterations;
    }).then((_) {
      if (!mounted || generation != _pickGeneration) return;
      setState(() => _isAnimating = false);
    });
  }

  @override
  void dispose() {
    _pickGeneration++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gameProvider = context.watch<GameProvider>();
    final games = gameProvider.games;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(title: l10n.randomGamePicker),
              Expanded(
                child: gameProvider.isLoading
                    ? const Center(child: AppLoading())
                    : games.isEmpty
                    ? EmptyState(
                        icon: Icons.casino_outlined,
                        title: l10n.noGamesToPick,
                        subtitle: l10n.addGamesToUsePicker,
                        action: AppButton(
                          label: l10n.addGame,
                          onPressed: () => context.push('/add-game'),
                        ),
                      )
                    : _buildContent(l10n, isDark, games),
              ),
              if (!gameProvider.isLoading && games.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: AppButton(
                    label: _isAnimating
                        ? l10n.drawing
                        : (_selectedGame == null
                              ? l10n.pickRandomGame
                              : l10n.pickAgain),
                    icon: Icons.casino,
                    onPressed: _isAnimating
                        ? null
                        : () => _pickRandomGame(games),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n, bool isDark, List<Game> games) {
    if (_selectedGame == null) return _buildInitialState(l10n, isDark, games);
    return _buildSelectedGame(l10n, isDark);
  }

  Widget _buildInitialState(
    AppLocalizations l10n,
    bool isDark,
    List<Game> games,
  ) {
    // P1-27: scrollable with min-height centering; the fixed 200px
    // circle + texts overflowed short screens / large text scales.
    return LayoutBuilder(
      builder: (context, constraints) {
        final circleSize = (constraints.maxWidth - 96).clamp(120.0, 200.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight > 32
                  ? constraints.maxHeight - 32
                  : 0,
              minWidth: constraints.maxWidth > 48
                  ? constraints.maxWidth - 48
                  : 0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PulsingCircle(
                  size: circleSize,
                  color: AppColors.primary,
                  child: Icon(
                    Icons.casino,
                    size: circleSize * 0.4,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  l10n.tapToPickGame,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.gamesAvailableCount(games.length),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSelectedGame(AppLocalizations l10n, bool isDark) {
    // P1-27: the card was fixed at 300x400, wider than a 320dp screen
    // minus padding (272dp) — clamp it to the available width and
    // keep its aspect ratio.
    final availableWidth = MediaQuery.sizeOf(context).width - 48;
    final cardWidth = availableWidth.clamp(200.0, 300.0);
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          AnimatedResultCard(
            title: _selectedGame!.title,
            subtitle:
                '${l10n.playerRangeLabel(_selectedGame!.players)} • ${_selectedGame!.time}',
            imagePath: _selectedGame!.imagePath,
            isAnimating: _isAnimating,
            width: cardWidth,
            height: cardWidth * 4 / 3,
            // Result used to be a dead end; tapping opens the game.
            onTap: _isAnimating
                ? null
                : () => context.push('/game-detail/${_selectedGame!.id}'),
          ),
          if (!_isAnimating) ...[
            const SizedBox(height: 12),
            Text(
              l10n.tapCardToViewDetails,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 32),
          // Wrap, not Row: long category/player labels overflowed
          // narrow screens instead of flowing to a second line.
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 24,
            runSpacing: 12,
            children: [
              _buildGameStat(Icons.people, _selectedGame!.players),
              _buildGameStat(Icons.timer, _selectedGame!.time),
              _buildGameStat(
                Icons.category,
                l10n.categoryLabel(_selectedGame!.category),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildGameStat(IconData icon, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.primary),
        const SizedBox(height: 4),
        Text(
          value,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
