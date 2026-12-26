import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../widgets/widgets.dart';

class RandomizerScreen extends StatelessWidget {
  const RandomizerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final theme = Theme.of(context);

    return Scaffold(
      bottomNavigationBar: const BottomTabBar(activeRoute: '/randomizer'),
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Tab-root screen: simple header matching the tab label,
              // no back button or dead settings action.
              AppHeader(subtitle: 'BoardPocket', title: l10n.randomizer),
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.chooseYourFate,
                          style: theme.textTheme.displayMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.whoStarts,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const MeeplesBanner(),
                        const SizedBox(height: 24),
                        OptionCard(
                          icon: Icons.casino,
                          title: l10n.randomGamePicker,
                          description: l10n.randomGamePickerDesc,
                          onTap: () => context.push('/randomizer-game'),
                          isPrimary: true,
                        ),
                        const SizedBox(height: 16),
                        OptionCard(
                          icon: Icons.touch_app,
                          title: l10n.fingerPicker,
                          description: l10n.fingerPickerDesc,
                          onTap: () => context.push('/randomizer-finger'),
                        ),
                        const SizedBox(height: 16),
                        OptionCard(
                          icon: Icons.format_list_bulleted,
                          title: l10n.nameDraw,
                          description: l10n.nameDrawDesc,
                          onTap: () => context.push('/randomizer-name'),
                        ),
                        const SizedBox(height: 16),
                        OptionCard(
                          icon: Icons.casino,
                          title: l10n.challenge,
                          description: l10n.challengesDesc,
                          onTap: () => context.push('/randomizer-challenge'),
                        ),
                        const SizedBox(height: 16),
                        OptionCard(
                          icon: Icons.scoreboard,
                          title: l10n.scoreKeeper,
                          description: l10n.scoreKeeperDesc,
                          onTap: () => context.push('/randomizer-score'),
                        ),
                        const SizedBox(height: 16),
                        OptionCard(
                          icon: Icons.people_outline,
                          title: l10n.people,
                          description: l10n.peopleDesc,
                          onTap: () => context.push('/people'),
                        ),
                        const SizedBox(height: 16),
                        OptionCard(
                          icon: Icons.casino_outlined,
                          title: l10n.diceRoller,
                          description: l10n.diceRollerDesc,
                          onTap: () => context.push('/randomizer-dice'),
                        ),
                      ],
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
