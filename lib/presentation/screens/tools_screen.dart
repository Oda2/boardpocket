import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../widgets/widgets.dart';

/// Tools hub: score keeper and wishlist live here instead of inside
/// the Randomizer, which is reserved for draw/roll features.
class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      bottomNavigationBar: const BottomTabBar(activeRoute: '/tools'),
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeader(subtitle: 'BoardPocket', title: l10n.tools),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.toolsSubtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      OptionCard(
                        icon: Icons.scoreboard,
                        title: l10n.scoreKeeper,
                        description: l10n.scoreKeeperDesc,
                        onTap: () => context.push('/randomizer-score'),
                        isPrimary: true,
                      ),
                      const SizedBox(height: 16),
                      OptionCard(
                        icon: Icons.favorite_border_rounded,
                        title: l10n.wishlist,
                        description: l10n.wishlistDesc,
                        onTap: () => context.push('/wishlist'),
                      ),
                    ],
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
