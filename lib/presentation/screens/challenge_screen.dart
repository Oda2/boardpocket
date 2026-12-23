import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';

class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key});

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  Challenge? _currentChallenge;
  final Random _random = Random();

  void _shuffleChallenge() {
    setState(() {
      if (defaultChallenges.length < 2) {
        _currentChallenge = defaultChallenges.firstOrNull;
        return;
      }
      // Never repeat the challenge already on screen.
      Challenge next;
      do {
        next = defaultChallenges[_random.nextInt(defaultChallenges.length)];
      } while (next.id == _currentChallenge?.id);
      _currentChallenge = next;
    });
  }

  @override
  void initState() {
    super.initState();
    _shuffleChallenge();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(title: l10n.challenge),
              Expanded(
                // P1-27: scrollable + min-height centering, so short
                // screens / large text scale scroll instead of
                // overflowing the fixed centered Column.
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 16,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight > 32
                              ? constraints.maxHeight - 32
                              : 0,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildBadge(l10n),
                            const SizedBox(height: 32),
                            _buildChallengeCard(l10n, isDark),
                            const SizedBox(height: 32),
                            AppButton(
                              label: l10n.newChallenge,
                              icon: Icons.shuffle,
                              onPressed: _shuffleChallenge,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(AppLocalizations l10n) {
    final (background, foreground) = _getBadgeColors(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getBadgeIcon(), color: foreground, size: 16),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              _getBadgeLabel(l10n),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: foreground, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChallengeCard(AppLocalizations l10n, bool isDark) {
    return ThemeContainer(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(_getChallengeIcon(), size: 64, color: AppColors.primary),
          const SizedBox(height: 24),
          Text(
            _currentChallenge == null
                ? ''
                : l10n.challengeTitle(_currentChallenge!),
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            _currentChallenge == null
                ? ''
                : l10n.challengeDescription(_currentChallenge!),
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Difficulty badge as a container/on-container token pair (P1-33):
  /// the fixed sage/mustard/wine inks as text on a 20% tint of
  /// themselves fell under 4.5:1 in one brightness or the other.
  (Color, Color) _getBadgeColors(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (_currentChallenge?.difficulty) {
      case 'easy':
        return (scheme.secondaryContainer, scheme.onSecondaryContainer);
      case 'medium':
        return (scheme.tertiaryContainer, scheme.onTertiaryContainer);
      case 'hard':
        return (scheme.errorContainer, scheme.onErrorContainer);
      default:
        return (scheme.primaryContainer, scheme.onPrimaryContainer);
    }
  }

  IconData _getBadgeIcon() {
    switch (_currentChallenge?.difficulty) {
      case 'easy':
        return Icons.sentiment_satisfied;
      case 'medium':
        return Icons.sentiment_neutral;
      case 'hard':
        return Icons.sentiment_very_dissatisfied;
      case 'casino':
        return Icons.casino;
      case 'sentiment_neutral':
        return Icons.sentiment_neutral;
      case 'emoji_events':
        return Icons.emoji_events;
      case 'style':
        return Icons.style;
      case 'forum':
        return Icons.forum;
      case 'graphic_eq':
        return Icons.graphic_eq;
      case 'double_arrow':
        return Icons.double_arrow;
      case 'emoji_emotions':
        return Icons.emoji_emotions;
      case 'directions_car':
        return Icons.directions_car;
      case 'back_hand':
        return Icons.back_hand;
      case 'shopping_bag':
        return Icons.shopping_bag;
      case 'bolt':
        return Icons.bolt;
      case 'smart_toy':
        return Icons.smart_toy;
      case 'photo_camera':
        return Icons.photo_camera;
      case 'volunteer_activism':
        return Icons.volunteer_activism;
      case 'campaign':
        return Icons.campaign;
      case 'whatshot':
        return Icons.whatshot;
      case 'timer':
        return Icons.timer;
      default:
        return Icons.star;
    }
  }

  String _getBadgeLabel(AppLocalizations l10n) {
    final challenge = _currentChallenge;
    if (challenge == null) return l10n.challenge;
    return '${l10n.challengeCategory(challenge)} - '
        '${l10n.challengeDifficulty(challenge)}';
  }

  IconData _getChallengeIcon() {
    final iconName = _currentChallenge?.iconName ?? '';
    switch (iconName) {
      case 'restaurant':
        return Icons.restaurant;
      case 'cake':
        return Icons.cake;
      case 'flight':
        return Icons.flight;
      case 'battery_alert':
        return Icons.battery_alert;
      case 'height':
        return Icons.height;
      case 'sort_by_alpha':
        return Icons.sort_by_alpha;
      case 'pets':
        return Icons.pets;
      case 'checkroom':
        return Icons.checkroom;
      case 'music_note':
        return Icons.music_note;
      case 'theater_comedy':
        return Icons.theater_comedy;
      case 'wb_sunny':
        return Icons.wb_sunny;
      case 'local_cafe':
        return Icons.local_cafe;
      case 'pan_tool':
        return Icons.pan_tool;
      case 'beach_access':
        return Icons.beach_access;
      case 'abc':
        return Icons.abc;
      case 'history':
        return Icons.history;
      case 'toll':
        return Icons.toll;
      case 'psychology':
        return Icons.psychology;
      case 'currency_bitcoin':
        return Icons.currency_bitcoin;
      case 'help_outline':
        return Icons.help_outline;
      case 'visibility_off':
        return Icons.visibility_off;
      case 'waves':
        return Icons.waves;
      case 'brush':
        return Icons.brush;
      case 'lightbulb':
        return Icons.lightbulb;
      case 'auto_stories':
        return Icons.auto_stories;
      case 'shuffle':
        return Icons.shuffle;
      case 'casino':
        return Icons.casino;
      case 'sentiment_neutral':
        return Icons.sentiment_neutral;
      case 'emoji_events':
        return Icons.emoji_events;
      case 'style':
        return Icons.style;
      case 'forum':
        return Icons.forum;
      case 'graphic_eq':
        return Icons.graphic_eq;
      case 'double_arrow':
        return Icons.double_arrow;
      case 'emoji_emotions':
        return Icons.emoji_emotions;
      case 'directions_car':
        return Icons.directions_car;
      case 'back_hand':
        return Icons.back_hand;
      case 'shopping_bag':
        return Icons.shopping_bag;
      case 'bolt':
        return Icons.bolt;
      case 'smart_toy':
        return Icons.smart_toy;
      case 'photo_camera':
        return Icons.photo_camera;
      case 'volunteer_activism':
        return Icons.volunteer_activism;
      case 'campaign':
        return Icons.campaign;
      case 'whatshot':
        return Icons.whatshot;
      case 'timer':
        return Icons.timer;
      default:
        return Icons.star;
    }
  }
}
