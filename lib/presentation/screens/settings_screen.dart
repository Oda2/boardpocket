import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/theme/app_theme.dart';
import '../../core/i18n/i18n.dart';
import '../../data/services/services.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final BackupService _backupService = BackupService();
  bool _isExporting = false;
  bool _isImporting = false;

  /// Read from the built app, so it follows pubspec.yaml automatically.
  /// Was hardcoded to '1.0.0' while pubspec said 0.1.4+11.
  String _version = '...';
  String _buildNumber = '';

  @override
  void initState() {
    _loadAppVersion();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: const BottomTabBar(activeRoute: '/settings'),
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Tab root: no back button, consistent with Collection,
              // Wishlist and Randomizer headers.
              AppHeader(subtitle: 'BoardPocket', title: l10n.settings),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The name is the one the user typed (Settings);
                      // empty falls back to the localized generic
                      // name — never the device name.
                      UserCard(
                        name: settingsProvider.userName.isEmpty
                            ? l10n.defaultUserName
                            : settingsProvider.userName,
                        subtitle: l10n.boardGamesCollector,
                        avatar: ProfileAvatar(
                          name: settingsProvider.userName.isEmpty
                              ? l10n.defaultUserName
                              : settingsProvider.userName,
                          size: 64,
                        ),
                        onTap: () => _showEditNameDialog(
                          context,
                          settingsProvider,
                          l10n,
                        ),
                      ),
                      const SizedBox(height: 32),
                      _buildRankingSection(context, l10n),
                      const SizedBox(height: 32),
                      _buildAppearanceSection(context, settingsProvider, l10n),
                      const SizedBox(height: 32),
                      _buildBackupSection(l10n),
                      const SizedBox(height: 32),
                      _buildAboutSection(l10n),
                      const SizedBox(height: 32),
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

  /// Ranking left the bottom bar (4 tabs in the mockup); its entry
  /// point is here at the top of Ajustes, with the trophy icon.
  Widget _buildRankingSection(BuildContext context, AppLocalizations l10n) {
    return SettingsSection(
      title: l10n.ranking,
      children: [
        SettingsListTile(
          icon: Icons.emoji_events_rounded,
          iconColor: Theme.of(context).colorScheme.tertiary,
          title: l10n.gamesRanking,
          subtitle: l10n.rankingDesc,
          onTap: () => context.push('/ranking'),
        ),
      ],
    );
  }

  Widget _buildAppearanceSection(
    BuildContext context,
    SettingsProvider settingsProvider,
    AppLocalizations l10n,
  ) {
    return SettingsSection(
      title: l10n.appearance,
      children: [
        SettingsListTile(
          icon: Icons.brightness_6_outlined,
          iconColor: AppColors.petrol,
          title: l10n.theme,
          subtitle: _themeModeLabel(settingsProvider.themeMode, l10n),
          onTap: () => _showThemeDialog(context, settingsProvider, l10n),
        ),
        const SettingsDivider(),
        SettingsListTile(
          icon: Icons.language,
          iconColor: Theme.of(context).colorScheme.secondary,
          title: l10n.language,
          subtitle: l10n.getLanguageDisplayName(settingsProvider.language),
          onTap: () => _showLanguageDialog(context, settingsProvider, l10n),
        ),
      ],
    );
  }

  Widget _buildBackupSection(AppLocalizations l10n) {
    return SettingsSection(
      title: l10n.dataBackup,
      children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.exportImportDesc,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              SettingsActionButtons(
                buttons: [
                  SettingsActionButton(
                    label: l10n.exportJson,
                    isLoading: _isExporting,
                    onPressed: () => _exportBackup(context),
                  ),
                  SettingsActionButton(
                    label: l10n.importJson,
                    isSecondary: true,
                    isLoading: _isImporting,
                    onPressed: () => _importBackup(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Reads the version from the built app so it follows pubspec.yaml, instead
  /// of a hardcoded string that drifts out of sync.
  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _version = info.version;
        _buildNumber = info.buildNumber;
      });
    } catch (_) {
      // Leave the placeholder: Settings must never break on desktop or web.
    }
  }

  Widget _buildAboutSection(AppLocalizations l10n) {
    return SettingsSection(
      title: l10n.about,
      children: [
        SettingsListTile(
          icon: Icons.info_outline,
          iconColor: AppColors.primary,
          title: l10n.version,
          trailing: Text(
            _version,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          onTap: _buildNumber.isEmpty
              ? null
              : () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${l10n.buildNumber}: $_buildNumber')),
                ),
        ),
        const SettingsDivider(),
        SettingsListTile(
          icon: Icons.privacy_tip_outlined,
          iconColor: AppColors.primary,
          title: l10n.privacyPolicy,
          onTap: () => context.push('/privacy-policy'),
        ),
      ],
    );
  }

  // P1-25 was already resolved by P0-03 (mounted checks in finally,
  // no raw $e in messages, import confirmation + awaited reload);
  // the re-entry guards below close the remaining double-tap hole.
  Future<void> _exportBackup(BuildContext context) async {
    if (_isExporting || !mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isExporting = true);
    try {
      await _backupService.shareBackup();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.backupExported)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.errorExporting)));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    if (_isImporting || !mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isImporting = true);
    try {
      // P0-03: summary + explicit confirmation before replacing data.
      final result = await _backupService.importFromFile(
        confirm: (summary) async {
          if (!mounted) return false;
          final approved = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(l10n.importConfirmTitle),
              content: Text(
                l10n.importConfirmBody(
                  games: summary.games,
                  plays: summary.playRecords,
                  wishlist: summary.wishlist,
                  players: summary.players,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(l10n.importJson),
                ),
              ],
            ),
          );
          return approved ?? false;
        },
      );
      if (!mounted) return;
      switch (result) {
        case BackupImportResult.imported:
          await Future.wait([
            context.read<GameProvider>().loadGames(),
            context.read<WishlistProvider>().loadItems(),
            context.read<PlayerProvider>().loadPlayers(),
          ]);
          if (mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l10n.backupImported)));
          }
        case BackupImportResult.cancelled:
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.importCancelled)));
        case BackupImportResult.invalid:
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.invalidBackup)));
        case BackupImportResult.failed:
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.errorImporting)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.errorImporting)));
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  String _themeModeLabel(ThemeMode mode, AppLocalizations l10n) =>
      switch (mode) {
        ThemeMode.system => l10n.themeSystem,
        ThemeMode.light => l10n.themeLight,
        ThemeMode.dark => l10n.themeDark,
      };

  void _showEditNameDialog(
    BuildContext context,
    SettingsProvider settingsProvider,
    AppLocalizations l10n,
  ) {
    final controller = TextEditingController(text: settingsProvider.userName);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.editUserName),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.userName,
            hintText: l10n.userNameHint,
          ),
          onSubmitted: (_) => _saveUserName(
            context,
            dialogContext,
            settingsProvider,
            l10n,
            controller.text,
          ),
        ),
        actions: [
          if (settingsProvider.userName.isNotEmpty)
            TextButton(
              onPressed: () => _saveUserName(
                context,
                dialogContext,
                settingsProvider,
                l10n,
                '',
              ),
              child: Text(l10n.clear),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => _saveUserName(
              context,
              dialogContext,
              settingsProvider,
              l10n,
              controller.text,
            ),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  Future<void> _saveUserName(
    BuildContext context,
    BuildContext dialogContext,
    SettingsProvider settingsProvider,
    AppLocalizations l10n,
    String name,
  ) async {
    Navigator.of(dialogContext).pop();
    try {
      await settingsProvider.setUserName(name);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  void _showThemeDialog(
    BuildContext context,
    SettingsProvider settingsProvider,
    AppLocalizations l10n,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.selectTheme),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in ThemeMode.values)
              ListTile(
                title: Text(_themeModeLabel(mode, l10n)),
                trailing: settingsProvider.themeMode == mode
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () async {
                  Navigator.of(dialogContext).pop();
                  try {
                    await settingsProvider.setThemeMode(mode);
                  } catch (_) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(l10n.saveError)));
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showLanguageDialog(
    BuildContext context,
    SettingsProvider settingsProvider,
    AppLocalizations l10n,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.selectLanguage),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(l10n.englishUs),
              trailing: settingsProvider.language == 'en'
                  ? const Icon(Icons.check, color: AppColors.primary)
                  : null,
              onTap: () async {
                Navigator.of(context).pop();
                try {
                  await settingsProvider.setLanguage('en');
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(l10n.saveError)));
                }
              },
            ),
            ListTile(
              title: Text(l10n.portuguese),
              trailing: settingsProvider.language == 'pt'
                  ? const Icon(Icons.check, color: AppColors.primary)
                  : null,
              onTap: () async {
                Navigator.of(context).pop();
                try {
                  await settingsProvider.setLanguage('pt');
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(l10n.saveError)));
                }
              },
            ),
            ListTile(
              title: Text(l10n.spanish),
              trailing: settingsProvider.language == 'es'
                  ? const Icon(Icons.check, color: AppColors.primary)
                  : null,
              onTap: () async {
                Navigator.of(context).pop();
                try {
                  await settingsProvider.setLanguage('es');
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(l10n.saveError)));
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
