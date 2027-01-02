import 'package:package_info_plus/package_info_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/theme/app_theme.dart';
import '../../core/i18n/i18n.dart';
import '../../core/services/platform_check.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/player.dart';
import '../../data/services/services.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';
import 'onboarding_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.backupService,
    this.snapshotStore,
    this.overlayStore,
    this.catalogUpdateServiceFactory,
    this.ludopediaService,
    this.integrationsSupported,
  });

  /// Injectable services for tests; production builds use the real
  /// backup/catalog implementations.
  final BackupService? backupService;
  final CatalogSnapshotStore? snapshotStore;
  final CatalogOverlayStore? overlayStore;
  final CatalogUpdateService Function()? catalogUpdateServiceFactory;
  final LudopediaService? ludopediaService;

  /// Overrides the platform capability in tests (integrations are
  /// disabled on the web build).
  final bool? integrationsSupported;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final BackupService _backupService =
      widget.backupService ?? BackupService();
  late final CatalogSnapshotStore _snapshotStore =
      widget.snapshotStore ?? FileCatalogSnapshotStore();
  late final CatalogOverlayStore _overlayStore =
      widget.overlayStore ?? SharedPrefsOverlayStore();
  late final LudopediaService _defaultLudopediaService = LudopediaService();
  LudopediaService get _ludopediaService =>
      widget.ludopediaService ?? _defaultLudopediaService;
  bool get _integrationsSupported =>
      widget.integrationsSupported ?? supportsIntegrations;
  bool _isExporting = false;
  bool _isImporting = false;
  bool _catalogBusy = false;
  int _catalogVersion = 0;
  CatalogSnapshotMeta? _baseMeta;
  bool _catalogOutdated = false;

  /// Read from the built app, so it follows pubspec.yaml automatically.
  /// Was hardcoded to '1.0.0' while pubspec said 0.1.4+11.
  String _version = '...';
  String _buildNumber = '';

  @override
  void initState() {
    _loadAppVersion();
    _loadCatalogState();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final l10n = AppLocalizations.of(context);
    // Profile photo follows the person marked as "eu": changing
    // the owner person or their avatar updates it live.
    Player? owner;
    try {
      owner = context.watch<PlayerProvider>().owner;
    } catch (_) {
      owner = null;
    }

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
                        avatar: owner != null
                            ? PersonAvatar(
                                key: const ValueKey('settings-profile-avatar'),
                                name: owner.name,
                                avatar: owner.avatar,
                                radius: 32,
                              )
                            : ProfileAvatar(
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
                      _buildPeopleSection(context, l10n),
                      const SizedBox(height: 32),
                      _buildAppearanceSection(context, settingsProvider, l10n),
                      const SizedBox(height: 32),
                      _buildCatalogSection(l10n),
                      const SizedBox(height: 32),
                      _buildIntegrationsSection(
                        context,
                        settingsProvider,
                        l10n,
                      ),
                      const SizedBox(height: 32),
                      _buildBackupSection(l10n),
                      const SizedBox(height: 32),
                      _buildHelpSection(l10n),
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
        const SettingsDivider(),
        SettingsListTile(
          key: const ValueKey('settings-statistics'),
          icon: Icons.insights_rounded,
          iconColor: Theme.of(context).colorScheme.secondary,
          title: l10n.statsTitle,
          subtitle: l10n.statsDesc,
          onTap: () => context.push('/statistics'),
        ),
      ],
    );
  }

  Widget _buildPeopleSection(BuildContext context, AppLocalizations l10n) {
    return SettingsSection(
      title: l10n.people,
      children: [
        SettingsListTile(
          icon: Icons.people_outline,
          iconColor: Theme.of(context).colorScheme.secondary,
          title: l10n.managePeople,
          subtitle: l10n.peopleDesc,
          onTap: () => context.push('/people'),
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

  Future<void> _loadCatalogState() async {
    final overlay = await _overlayStore.load();
    final meta = await _snapshotStore.meta();
    if (!mounted) return;
    setState(() {
      _baseMeta = meta;
      final snapshotVersion = meta?.version ?? 0;
      _catalogVersion = snapshotVersion > overlay.version
          ? snapshotVersion
          : overlay.version;
    });
  }

  /// Manual catalog base + updates: nothing is downloaded in
  /// background. Check fetches only the manifest; the user confirms
  /// before the base or any migration downloads. The downloaded
  /// base can be deleted here, returning to index-only.
  Widget _buildCatalogSection(AppLocalizations l10n) {
    final state = catalogBaseState(
      _baseMeta,
      manifestCatalogVersion: _catalogOutdated ? _catalogVersion + 1 : null,
      overlayVersion: _catalogVersion,
    );
    final stateText = switch (state) {
      CatalogBaseState.notDownloaded => l10n.catalogStateMissing,
      CatalogBaseState.ready => l10n.catalogStateReady(
        version: _baseMeta!.version,
        size: formatCatalogSize(context, _baseMeta!.bytes),
      ),
      CatalogBaseState.outdated =>
        '${l10n.catalogStateReady(version: _baseMeta!.version, size: formatCatalogSize(context, _baseMeta!.bytes))} ${l10n.catalogStateOutdated}',
    };
    return SettingsSection(
      title: l10n.catalog,
      children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.catalogDesc.replaceAll('{version}', '$_catalogVersion'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                stateText,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              SettingsActionButtons(
                buttons: [
                  SettingsActionButton(
                    label: _baseMeta == null
                        ? l10n.catalogBaseDownload
                        : l10n.catalogCheck,
                    isLoading: _catalogBusy,
                    onPressed: _checkCatalog,
                  ),
                  if (_baseMeta != null)
                    SettingsActionButton(
                      label: l10n.catalogBaseDelete,
                      isSecondary: true,
                      onPressed: _catalogBusy ? null : _deleteBase,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _deleteBase() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.catalogBaseDelete),
        content: Text(l10n.catalogBaseDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.catalogBaseDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _snapshotStore.delete();
    await _loadCatalogState();
    if (mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.catalogBaseDeleted)));
    }
  }

  Future<void> _checkCatalog() async {
    if (_catalogBusy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _catalogBusy = true);
    try {
      final service =
          widget.catalogUpdateServiceFactory?.call() ??
          CatalogUpdateService(
            appVersion: _version,
            onRenames: DatabaseHelper.testInstance.renameCatalogSlugs,
          );
      final manifest = await service.fetchManifest();
      if (!mounted) return;
      final snapshot = manifest.snapshot;
      final needsBase =
          snapshot != null &&
          (_baseMeta == null || snapshot.version > _baseMeta!.version);
      setState(
        () => _catalogOutdated = manifest.catalogVersion > _catalogVersion,
      );
      if (needsBase) {
        // Exact declared size from the manifest, then the shared
        // download card (progress + cancel + honest failure).
        final downloaded = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.catalogBaseTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.catalogBaseBody(
                      size: formatCatalogSize(context, snapshot.totalBytes),
                      games: '${snapshot.games}',
                    ),
                  ),
                  const SizedBox(height: 16),
                  CatalogBaseDownloadCard(
                    appVersion: _version,
                    onRenames: DatabaseHelper.testInstance.renameCatalogSlugs,
                    onLater: () => Navigator.pop(dialogContext, false),
                    onDone: (_) => Navigator.pop(dialogContext, true),
                  ),
                ],
              ),
            ),
          ),
        );
        await _loadCatalogState();
        if (downloaded == true && mounted) {
          setState(() => _catalogOutdated = false);
          messenger.showSnackBar(SnackBar(content: Text(l10n.catalogBaseDone)));
        }
        return;
      }
      if (_baseMeta == null && snapshot == null) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.catalogBaseUnavailable)),
        );
        return;
      }
      final overlay = await _overlayStore.load();
      final plan = service.planFromManifest(manifest, overlay.version);
      if (!mounted) return;
      if (plan.isUpToDate) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.catalogUpToDate)));
        return;
      }
      if (plan.migrations.isEmpty && plan.blockedByAppVersion != null) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.catalogNeedsApp)));
        return;
      }
      final kb = (plan.downloadBytes / 1024).ceil();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.catalog),
          content: Text(
            l10n.catalogAvailable
                .replaceAll('{version}', '${plan.toVersion}')
                .replaceAll('{added}', '${plan.added}')
                .replaceAll('{updated}', '${plan.updated}')
                .replaceAll('{deleted}', '${plan.deleted}')
                .replaceAll('{kb}', '$kb'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.catalogNotNow),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.catalogUpdateNow),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final updated = await service.applyUpdate(plan);
      if (!mounted) return;
      setState(() {
        _catalogVersion = updated.version;
        _catalogOutdated = false;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            l10n.catalogUpdated.replaceAll('{version}', '${updated.version}'),
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.catalogUpdateFailed)));
    } finally {
      if (mounted) setState(() => _catalogBusy = false);
    }
  }

  /// Optional integrations (currently Ludopedia). Settings shows a
  /// single entry; the options (connect/token, sync games, share
  /// plays) live on the Ludopedia page itself (Renato, 1 Jan 2027).
  /// The API rejects browser CORS preflights, so it is shown
  /// disabled on the web build.
  Widget _buildIntegrationsSection(
    BuildContext context,
    SettingsProvider settingsProvider,
    AppLocalizations l10n,
  ) {
    final supported = _integrationsSupported;
    final hasToken = settingsProvider.hasLudopediaToken;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return SettingsSection(
      title: l10n.integrations,
      children: [
        SettingsListTile(
          key: const ValueKey('ludopedia-entry-tile'),
          icon: Icons.menu_book_outlined,
          iconColor: supported
              ? Theme.of(context).colorScheme.secondary
              : muted,
          title: l10n.ludopediaTitle,
          subtitle: !supported
              ? l10n.integrationUnavailableWeb
              : hasToken
              ? l10n.ludopediaConnected
              : l10n.ludopediaNotConnected,
          trailing: supported ? null : Icon(Icons.block_outlined, color: muted),
          onTap: supported
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LudopediaSettingsScreen(
                      ludopediaService: _ludopediaService,
                      integrationsSupported: supported,
                    ),
                  ),
                )
              : null,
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

  /// Help: re-open the welcome tutorial (including the base
  /// download card) any time.
  Widget _buildHelpSection(AppLocalizations l10n) {
    return SettingsSection(
      title: l10n.settingsHelp,
      children: [
        SettingsListTile(
          icon: Icons.help_outline,
          iconColor: AppColors.petrol,
          title: l10n.settingsHelpDesc,
          subtitle: l10n.catalogBaseTitle,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const OnboardingScreen(markDone: false),
            ),
          ),
        ),
      ],
    );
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
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isExporting = true);
    try {
      await _backupService.shareBackup();
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.backupExported)));
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.errorExporting)));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    if (_isImporting || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Captured before the async gap (also P2-03: settings reload
    // picks up a restored display name after import).
    setState(() => _isImporting = true);
    try {
      final gameProvider = context.read<GameProvider>();
      final wishlistProvider = context.read<WishlistProvider>();
      final playerProvider = context.read<PlayerProvider>();
      final settingsProvider = context.read<SettingsProvider>();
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
            gameProvider.loadGames(),
            wishlistProvider.loadItems(),
            playerProvider.loadPlayers(),
            settingsProvider.loadSettings(),
          ]);
          if (mounted) {
            messenger.showSnackBar(
              SnackBar(content: Text(l10n.backupImported)),
            );
          }
        case BackupImportResult.cancelled:
          messenger.showSnackBar(SnackBar(content: Text(l10n.importCancelled)));
        case BackupImportResult.invalid:
          messenger.showSnackBar(SnackBar(content: Text(l10n.invalidBackup)));
        case BackupImportResult.failed:
          messenger.showSnackBar(SnackBar(content: Text(l10n.errorImporting)));
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.errorImporting)));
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
    showDialog<void>(
      context: context,
      builder: (_) =>
          _EditNameDialog(settingsProvider: settingsProvider, l10n: l10n),
    );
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
            for (final (index, mode) in ThemeMode.values.indexed)
              SelectionTile(
                index: index,
                rounded: true,
                selected: settingsProvider.themeMode == mode,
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
            SelectionTile(
              index: 0,
              rounded: true,
              selected: settingsProvider.language == 'en',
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
            SelectionTile(
              index: 1,
              rounded: true,
              selected: settingsProvider.language == 'pt',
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
            SelectionTile(
              index: 2,
              rounded: true,
              selected: settingsProvider.language == 'es',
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

/// P2-04: owns its [TextEditingController] and disposes it in
/// [State.dispose] (the previous inline controller was never
/// disposed; disposing right after showDialog returns is too early,
/// the exit animation still builds the field). Saving awaits the
/// write and only closes on success; a failure keeps the dialog
/// open with the typed name and an inline error.
class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.settingsProvider, required this.l10n});

  final SettingsProvider settingsProvider;
  final AppLocalizations l10n;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.settingsProvider.userName,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(String name) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.settingsProvider.setUserName(name);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = widget.l10n.saveError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(l10n.editUserName),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_saving,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.userName,
              hintText: l10n.userNameHint,
            ),
            onSubmitted: (_) => _save(_controller.text),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        if (widget.settingsProvider.userName.isNotEmpty)
          TextButton(
            onPressed: _saving ? null : () => _save(''),
            child: Text(l10n.clear),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _saving ? null : () => _save(_controller.text),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.save),
        ),
      ],
    );
  }
}

/// Token entry for the Ludopedia integration. The field starts
/// empty even when a token is saved (masked by never echoing it
/// back); saving an empty field keeps the current token, and
/// removing is an explicit separate action.
class _LudopediaTokenDialog extends StatefulWidget {
  const _LudopediaTokenDialog({
    required this.settingsProvider,
    required this.l10n,
    required this.ludopediaService,
  });

  final SettingsProvider settingsProvider;
  final AppLocalizations l10n;
  final LudopediaService ludopediaService;

  @override
  State<_LudopediaTokenDialog> createState() => _LudopediaTokenDialogState();
}

class _LudopediaTokenDialogState extends State<_LudopediaTokenDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(String value) async {
    if (_saving) return;
    final l10n = widget.l10n;
    final token = value.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (token.isNotEmpty) {
        // Validate while saving: /me also gives the account name used
        // to fill a still-empty app display name.
        final me = await widget.ludopediaService.me(token);
        if (!mounted) return;
        if (me.status == LudopediaStatus.unauthorized ||
            me.status == LudopediaStatus.forbidden) {
          setState(() {
            _saving = false;
            _error = me.status == LudopediaStatus.unauthorized
                ? l10n.ludopediaUnauthorized
                : l10n.ludopediaForbidden;
          });
          return;
        }
        await widget.settingsProvider.setLudopediaToken(token);
        if (me.isOk &&
            widget.settingsProvider.userName.trim().isEmpty &&
            me.user!.name.trim().isNotEmpty) {
          await widget.settingsProvider.setUserName(me.user!.name.trim());
        }
      } else {
        await widget.settingsProvider.setLudopediaToken('');
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = l10n.saveError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final hasToken = widget.settingsProvider.hasLudopediaToken;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.ludopediaTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.ludopediaTokenHelp),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('ludopedia-token-field'),
            controller: _controller,
            enabled: !_saving,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: hasToken ? '••••••••' : l10n.ludopediaTokenHint,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              key: const ValueKey('ludopedia-token-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        if (hasToken)
          TextButton(
            key: const ValueKey('ludopedia-token-clear'),
            onPressed: _saving ? null : () => _save(''),
            child: Text(l10n.ludopediaClearToken),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('ludopedia-token-save'),
          onPressed: _saving
              ? null
              : () {
                  final value = _controller.text.trim();
                  // Empty field with a saved token = keep it.
                  if (value.isEmpty && hasToken) {
                    Navigator.of(context).pop();
                  } else {
                    _save(value);
                  }
                },
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.save),
        ),
      ],
    );
  }
}

/// Ludopedia integration page: connect/token, sync games and share
/// plays — moved out of Settings, which keeps a single entry tile.
class LudopediaSettingsScreen extends StatefulWidget {
  const LudopediaSettingsScreen({
    super.key,
    this.ludopediaService,
    this.integrationsSupported,
  });

  final LudopediaService? ludopediaService;
  final bool? integrationsSupported;

  @override
  State<LudopediaSettingsScreen> createState() =>
      _LudopediaSettingsScreenState();
}

class _LudopediaSettingsScreenState extends State<LudopediaSettingsScreen> {
  late final LudopediaService _defaultLudopediaService = LudopediaService();
  LudopediaService get _ludopediaService =>
      widget.ludopediaService ?? _defaultLudopediaService;
  bool get _integrationsSupported =>
      widget.integrationsSupported ?? supportsIntegrations;
  bool _isSyncingLudopedia = false;
  int _syncDone = 0;
  int _syncTotal = 0;

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final l10n = AppLocalizations.of(context);
    final supported = _integrationsSupported;
    final hasToken = settingsProvider.hasLudopediaToken;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(
                title: l10n.ludopediaTitle,
                subtitle: l10n.integrations,
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SettingsSection(
                        title: l10n.ludopediaTitle,
                        children: [
                          SettingsListTile(
                            key: const ValueKey('ludopedia-settings-tile'),
                            icon: Icons.menu_book_outlined,
                            iconColor: supported
                                ? Theme.of(context).colorScheme.secondary
                                : muted,
                            title: l10n.ludopediaTitle,
                            subtitle: !supported
                                ? l10n.integrationUnavailableWeb
                                : hasToken
                                ? l10n.ludopediaConnected
                                : l10n.ludopediaNotConnected,
                            trailing: supported
                                ? null
                                : Icon(Icons.block_outlined, color: muted),
                            onTap: supported
                                ? () => showDialog<void>(
                                    context: context,
                                    builder: (_) => _LudopediaTokenDialog(
                                      settingsProvider: settingsProvider,
                                      l10n: l10n,
                                      ludopediaService: _ludopediaService,
                                    ),
                                  )
                                : null,
                          ),
                          const SettingsDivider(),
                          SettingsListTile(
                            key: const ValueKey('ludopedia-sync-tile'),
                            icon: Icons.sync_rounded,
                            iconColor: supported && hasToken
                                ? AppColors.petrol
                                : muted,
                            title: l10n.ludopediaSyncTitle,
                            subtitle: !supported
                                ? l10n.integrationUnavailableWeb
                                : _isSyncingLudopedia
                                ? (_syncTotal > 0
                                      ? l10n.ludopediaSyncProgress(
                                          done: _syncDone,
                                          total: _syncTotal,
                                        )
                                      : l10n.ludopediaSyncing)
                                : hasToken
                                ? l10n.ludopediaSyncDesc
                                : l10n.ludopediaSyncNeedsToken,
                            trailing: _isSyncingLudopedia
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : !supported || !hasToken
                                ? Icon(Icons.block_outlined, color: muted)
                                : null,
                            onTap: supported && hasToken && !_isSyncingLudopedia
                                ? () => _syncLudopedia(
                                    context,
                                    settingsProvider,
                                    l10n,
                                  )
                                : null,
                          ),
                          const SettingsDivider(),
                          SettingsListTile(
                            key: const ValueKey('ludopedia-play-sync-tile'),
                            icon: Icons.cloud_upload_outlined,
                            iconColor:
                                supported &&
                                    hasToken &&
                                    settingsProvider.ludopediaPlaySyncEnabled
                                ? AppColors.petrol
                                : muted,
                            title: l10n.ludopediaPlaySyncTitle,
                            subtitle: !supported
                                ? l10n.integrationUnavailableWeb
                                : !hasToken
                                ? l10n.ludopediaPlaySyncNeedsToken
                                : l10n.ludopediaPlaySyncDesc,
                            trailing: supported && hasToken
                                ? Switch(
                                    key: const ValueKey(
                                      'ludopedia-play-sync-switch',
                                    ),
                                    value: settingsProvider
                                        .ludopediaPlaySyncEnabled,
                                    activeThumbColor: AppColors.primary,
                                    onChanged: (value) => _setLudopediaPlaySync(
                                      settingsProvider,
                                      value,
                                      l10n,
                                    ),
                                  )
                                : Icon(Icons.block_outlined, color: muted),
                            onTap: supported && hasToken
                                ? () => _setLudopediaPlaySync(
                                    settingsProvider,
                                    !settingsProvider.ludopediaPlaySyncEnabled,
                                    l10n,
                                  )
                                : null,
                          ),
                        ],
                      ),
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

  Future<void> _setLudopediaPlaySync(
    SettingsProvider settingsProvider,
    bool value,
    AppLocalizations l10n,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await settingsProvider.setLudopediaPlaySyncEnabled(value);
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  Future<void> _syncLudopedia(
    BuildContext context,
    SettingsProvider settingsProvider,
    AppLocalizations l10n,
  ) async {
    if (_isSyncingLudopedia) return;
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<GameProvider>();
    setState(() {
      _isSyncingLudopedia = true;
      _syncDone = 0;
      _syncTotal = provider.allGames.length;
    });
    try {
      final result = await provider.syncWithLudopedia(
        service: _ludopediaService,
        token: settingsProvider.ludopediaToken,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _syncDone = done;
            _syncTotal = total;
          });
        },
      );
      if (!mounted) return;
      final message = switch (result.status) {
        LudopediaStatus.unauthorized => l10n.ludopediaUnauthorized,
        LudopediaStatus.forbidden => l10n.ludopediaForbidden,
        LudopediaStatus.networkError => l10n.ludopediaNetworkError,
        LudopediaStatus.badResponse => l10n.ludopediaBadResponse,
        LudopediaStatus.ok => l10n.ludopediaSyncDone(
          updated: result.updated,
          notFound: result.notFound,
          failed: result.failed,
        ),
      };
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
      }
    } finally {
      if (mounted) setState(() => _isSyncingLudopedia = false);
    }
  }
}
