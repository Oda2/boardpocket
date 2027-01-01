import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/i18n.dart';
import '../../core/services/platform_check.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/database/database_helper.dart';
import '../../data/services/onboarding_service.dart';
import '../providers/providers.dart';
import '../widgets/catalog_download.dart';

/// First-open tutorial: three cards about the app, then the
/// full-base download card (with an optional name field). Shown
/// once; skippable at every step; the download never blocks entry —
/// "Later" and "Download now" have the same weight, and finishing
/// or skipping marks it done forever. Re-openable from
/// Settings → Help.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.service,
    this.downloadService,
    this.markDone = true,
    this.integrationsSupported,
  });

  /// Injectable for tests.
  final OnboardingService? service;
  final CatalogBaseDownloadService? downloadService;

  /// Overrides the platform capability in tests (integrations are
  /// hidden on web and shown on native/desktop builds).
  final bool? integrationsSupported;

  /// False when re-opened from Help (flag already set; harmless
  /// either way, but keeps the intent explicit).
  final bool markDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  int _page = 0;
  bool _finishing = false;
  bool _downloaded = false;

  late final bool _integrationsSupported =
      widget.integrationsSupported ?? supportsIntegrations;
  int get _tutorialPages => _integrationsSupported ? 4 : 3;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      try {
        await context.read<SettingsProvider>().setUserName(name);
      } catch (_) {
        // Name is optional decoration; never block entry on it.
      }
    }
    if (widget.markDone) {
      await (widget.service ?? OnboardingService()).markOnboardingDone();
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _next() {
    if (_page < _tutorialPages) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cards = <(IconData, String, String)>[
      (Icons.collections_bookmark_outlined, l10n.onbTitle1, l10n.onbBody1),
      (Icons.scoreboard_outlined, l10n.onbTitle2, l10n.onbBody2),
      (Icons.emoji_events_outlined, l10n.onbTitle3, l10n.onbBody3),
      if (_integrationsSupported)
        (Icons.menu_book_outlined, l10n.onbTitle4, l10n.onbBody4),
    ];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finish,
                  child: Text(l10n.onbSkip),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (page) => setState(() => _page = page),
                  children: [
                    for (final (icon, title, body) in cards)
                      _TutorialCard(icon: icon, title: title, body: body),
                    SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CatalogBaseDownloadCard(
                            service: widget.downloadService,
                            onRenames:
                                DatabaseHelper.testInstance.renameCatalogSlugs,
                            onLater: _finish,
                            onDone: (_) => setState(() => _downloaded = true),
                          ),
                          const SizedBox(height: 24),
                          TextField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: l10n.onbNameLabel,
                              hintText: l10n.userNameHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i <= _tutorialPages; i++)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _page
                            ? theme.colorScheme.primary
                            : theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (_page < _tutorialPages)
                FilledButton(onPressed: _next, child: Text(l10n.onbNext))
              else
                FilledButton.tonal(
                  onPressed: _finish,
                  child: Text(
                    _downloaded ? l10n.onbEnter : l10n.catalogBaseLater,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 88, color: theme.colorScheme.primary),
        const SizedBox(height: 32),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// One-time notice for people updating from a version that bundled
/// the base: explains the change and offers the same download card.
/// Dismissing (Later, barrier, back) marks it seen; it never
/// repeats and never blocks the app.
Future<void> showCatalogUpgradeNotice(
  BuildContext context, {
  OnboardingService? service,
  CatalogBaseDownloadService? downloadService,
}) async {
  final l10n = AppLocalizations.of(context);
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.upgradeNoticeTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.upgradeNoticeBody(
                formatCatalogSize(context, catalogApproxBaseBytes),
              ),
            ),
            const SizedBox(height: 20),
            CatalogBaseDownloadCard(
              service: downloadService,
              onRenames: DatabaseHelper.testInstance.renameCatalogSlugs,
              onLater: () => Navigator.of(dialogContext).pop(),
              onDone: (_) {},
            ),
          ],
        ),
      ),
    ),
  );
  await (service ?? OnboardingService()).markNoticeDone();
}
