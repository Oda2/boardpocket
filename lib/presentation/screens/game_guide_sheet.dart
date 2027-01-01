import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/models/models.dart';
import '../../data/services/services.dart';
import '../providers/game_provider.dart';
import '../widgets/catalog_download.dart';

/// Opens the consolidated Rules / Tutorial / AI guide for a game.
Future<void> showGameGuideSheet(
  BuildContext context, {
  required Game game,
  required TutorialVideoService tutorialService,
  required AiHandoffService aiService,
  required ValueChanged<Game> onGameUpdated,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.9,
      child: _GameGuideSheet(
        game: game,
        tutorialService: tutorialService,
        aiService: aiService,
        onGameUpdated: onGameUpdated,
      ),
    ),
  );
}

class _GameGuideSheet extends StatefulWidget {
  final Game game;
  final TutorialVideoService tutorialService;
  final AiHandoffService aiService;
  final ValueChanged<Game> onGameUpdated;

  const _GameGuideSheet({
    required this.game,
    required this.tutorialService,
    required this.aiService,
    required this.onGameUpdated,
  });

  @override
  State<_GameGuideSheet> createState() => _GameGuideSheetState();
}

class _GameGuideSheetState extends State<_GameGuideSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  Game? _game;
  List<TutorialVideo> _tutorialVideos = const [];
  bool _tutorialLoading = false;
  bool _tutorialFailed = false;
  String? _tutorialQueryKey;
  String? _lastLanguageCode;

  List<AiAssistant> _aiInstalled = const [];
  bool _aiChecking = false;
  bool _aiChecked = false;

  TutorialVideoService get _tutorialService => widget.tutorialService;
  AiHandoffService get _aiService => widget.aiService;

  @override
  void initState() {
    super.initState();
    _game = widget.game;
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_handleTabChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final languageCode = Localizations.localeOf(context).languageCode;
    if (_lastLanguageCode != null &&
        _lastLanguageCode != languageCode &&
        _tabController.index == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureTutorialsLoaded();
      });
    }
    _lastLanguageCode = languageCode;
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (_tabController.index == 1) _ensureTutorialsLoaded();
    if (_tabController.index == 2) _ensureAiAppsChecked();
  }

  Widget _tabScroll(List<Widget> children) {
    return PaperBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        children: children,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Material(
      color: theme.scaffoldBackgroundColor,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.gameGuideTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        _game?.title ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey('game-guide-close'),
                  tooltip: l10n.cancel,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          TabBar(
            key: const ValueKey('game-guide-tabs'),
            controller: _tabController,
            tabs: [
              Tab(text: l10n.rules),
              Tab(text: l10n.tabTutorial),
              Tab(text: l10n.tabAi),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _tabScroll(_buildRulesTab(context, l10n)),
                _tabScroll(_buildTutorialTab(context, l10n)),
                _tabScroll(_buildAiTab(context, l10n)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildRulesTab(BuildContext context, AppLocalizations l10n) {
    final lang = Localizations.localeOf(context).languageCode;
    final rules = _game!.localizedRules(lang);
    if (rules == null) {
      return [
        // Added from the index before the full base was downloaded:
        // contextual invite instead of a dead end. After download,
        // description/rules are filled from the base in place.
        if (_game!.catalogSlug != null)
          CatalogInviteBanner(onDownloaded: _fillFromCatalogBase),
        Text(
          l10n.noRules,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ];
    }
    return [MarkdownView(markdown: rules)];
  }

  Future<void> _fillFromCatalogBase() async {
    final slug = _game?.catalogSlug;
    if (slug == null) return;
    try {
      final entry = await CatalogService().fullGame(slug);
      if (!mounted || entry == null || _game == null) return;
      if (entry.rulesEn.isEmpty && entry.rulesPt.isEmpty) return;
      final updated = _game!.copyWith(
        description: jsonEncode({
          'en': entry.descriptionEn,
          'ptbr': entry.descriptionPt,
        }),
        rulesMarkdown: jsonEncode({'en': entry.rulesEn, 'ptbr': entry.rulesPt}),
        updatedAt: DateTime.now(),
      );
      await context.read<GameProvider>().updateGame(updated);
      if (!mounted) return;
      setState(() => _game = updated);
      widget.onGameUpdated(updated);
    } catch (_) {
      // Invite already explained the state; filling is best effort.
    }
  }

  String _tutorialQueryKeyFor(String languageCode) =>
      '${_game!.title}\u0000$languageCode';

  void _ensureTutorialsLoaded({bool force = false}) {
    if (!mounted || _game == null || _tutorialLoading) return;
    final languageCode = Localizations.localeOf(context).languageCode;
    final key = _tutorialQueryKeyFor(languageCode);
    if (!force && key == _tutorialQueryKey) return;
    _loadTutorials(languageCode, key);
  }

  Future<void> _loadTutorials(String languageCode, String key) async {
    setState(() {
      _tutorialQueryKey = key;
      _tutorialLoading = true;
      _tutorialFailed = false;
    });

    try {
      final videos = await _tutorialService.searchVideos(
        _game!.title,
        languageCode,
      );
      if (!mounted || _tutorialQueryKey != key) return;
      setState(() {
        _tutorialVideos = videos;
        _tutorialLoading = false;
        _tutorialFailed = videos.isEmpty;
      });
    } catch (_) {
      if (!mounted || _tutorialQueryKey != key) return;
      setState(() {
        _tutorialVideos = const [];
        _tutorialLoading = false;
        _tutorialFailed = true;
      });
    }
  }

  List<Widget> _buildTutorialTab(BuildContext context, AppLocalizations l10n) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final queryKey = _tutorialQueryKeyFor(languageCode);
    final showLoading = _tutorialLoading || _tutorialQueryKey != queryKey;

    return [
      _buildTutorialHeader(context, l10n),
      const SizedBox(height: 16),
      if (showLoading)
        _buildTutorialLoading(context, l10n)
      else if (_tutorialFailed || _tutorialVideos.isEmpty)
        _buildTutorialUnavailable(context, l10n)
      else
        for (final video in _tutorialVideos) ...[
          _buildTutorialVideoCard(context, l10n, video),
          const SizedBox(height: 12),
        ],
      const SizedBox(height: 8),
      AppButton(
        label: l10n.tutorialSearchYoutube,
        icon: Icons.smart_display_outlined,
        onPressed: () => _openTutorials(context, l10n),
      ),
    ];
  }

  Widget _buildTutorialHeader(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_circle_outline,
              size: 28,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tutorialYoutubeTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.tutorialDesc(_game!.title),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialLoading(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      child: Column(
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.tutorialLoading,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialUnavailable(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            size: 32,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          Text(
            l10n.tutorialUnavailable,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _ensureTutorialsLoaded(force: true),
            icon: const Icon(Icons.refresh),
            label: Text(l10n.retry),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialVideoCard(
    BuildContext context,
    AppLocalizations l10n,
    TutorialVideo video,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openTutorialVideo(context, l10n, video),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 120,
                  height: 68,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AdaptiveImage(
                        networkUrl: video.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorWidget: Container(
                          color: AppColors.primary.withValues(alpha: 0.10),
                          child: const Icon(
                            Icons.smart_display_outlined,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                      if (video.duration.isNotEmpty)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              video.duration,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (video.channel.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        video.channel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.open_in_new_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openTutorials(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final languageCode = Localizations.localeOf(context).languageCode;
    final messenger = ScaffoldMessenger.of(context);
    final title = _game!.title;
    final opened = await TutorialSearch.open(title, languageCode);
    if (!opened && mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.couldNotOpenLink)));
    }
  }

  Future<void> _openTutorialVideo(
    BuildContext context,
    AppLocalizations l10n,
    TutorialVideo video,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await TutorialSearch.openVideo(video.id);
    if (!opened && mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.couldNotOpenLink)));
    }
  }

  Future<void> _ensureAiAppsChecked() async {
    if (!mounted ||
        _game == null ||
        _aiService.isWeb ||
        _aiChecking ||
        _aiChecked) {
      return;
    }
    setState(() => _aiChecking = true);
    final apps = await _aiService.installedApps();
    if (!mounted) return;
    setState(() {
      _aiInstalled = apps;
      _aiChecking = false;
      _aiChecked = true;
    });
  }

  List<Widget> _buildAiTab(BuildContext context, AppLocalizations l10n) {
    final prompt = l10n.aiPrompt(_game!.title);
    final isWeb = _aiService.isWeb;
    if (!isWeb && !_aiChecked && !_aiChecking) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureAiAppsChecked();
      });
    }
    final checking = !isWeb && (_aiChecking || !_aiChecked);
    final showInstalled = !isWeb && !checking && _aiInstalled.isNotEmpty;
    final showNoApps = !isWeb && !checking && _aiInstalled.isEmpty;
    final showWebsites = isWeb || showNoApps;

    return [
      _buildAiHeader(context, l10n),
      const SizedBox(height: 16),
      _buildAiPromptCard(context, l10n, prompt),
      const SizedBox(height: 16),
      AppButton(
        label: l10n.aiCopyPrompt,
        icon: Icons.copy_rounded,
        isSecondary: true,
        onPressed: () => _copyAiPrompt(context, l10n, prompt),
      ),
      const SizedBox(height: 24),
      if (checking) _buildAiChecking(context, l10n),
      if (showInstalled) ...[
        _buildAiSectionTitle(context, l10n.aiInstalledApps),
        const SizedBox(height: 12),
        for (final app in _aiInstalled) ...[
          _buildAiAssistantTile(
            context,
            app: app,
            optionLabel: _aiOptionLabel(app, l10n),
            onTap: () => _openAiApp(context, l10n, app, prompt),
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (showNoApps) ...[
        _buildAiNoAppsCard(context, l10n),
        const SizedBox(height: 20),
      ],
      if (showWebsites) ...[
        _buildAiSectionTitle(context, l10n.aiOpenWebsites),
        const SizedBox(height: 12),
        for (final app in AiAssistant.values) ...[
          _buildAiAssistantTile(
            context,
            app: app,
            optionLabel: _aiOptionLabel(app, l10n),
            onTap: () => _openAiWebsite(context, l10n, app, prompt),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }

  Widget _buildAiHeader(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              size: 28,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.aiTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.aiDesc(_game!.title),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiPromptCard(
    BuildContext context,
    AppLocalizations l10n,
    String prompt,
  ) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.aiPromptLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.55,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(prompt, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  Widget _buildAiChecking(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.aiCheckingApps,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiNoAppsCard(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.aiNoApps,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    );
  }

  String _aiOptionLabel(AiAssistant app, AppLocalizations l10n) =>
      app.canPrefill ? l10n.aiOptionPrefill : l10n.aiOptionCopy;

  IconData _aiIcon(AiAssistant app) => switch (app) {
    AiAssistant.gemini => Icons.auto_awesome_rounded,
    AiAssistant.chatgpt => Icons.chat_bubble_outline_rounded,
    AiAssistant.claude => Icons.psychology_outlined,
    AiAssistant.deepseek => Icons.travel_explore_rounded,
  };

  Widget _buildAiAssistantTile(
    BuildContext context, {
    required AiAssistant app,
    required String optionLabel,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('ai-option-${app.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(_aiIcon(app), color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      optionLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.open_in_new_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copyAiPrompt(
    BuildContext context,
    AppLocalizations l10n,
    String prompt,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = await _aiService.copyPrompt(prompt);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text(copied ? l10n.aiPromptCopied : l10n.aiCopyFailed)),
    );
  }

  Future<void> _openAiApp(
    BuildContext context,
    AppLocalizations l10n,
    AiAssistant app,
    String prompt,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await _aiService.openApp(app, prompt);
    if (!mounted) return;
    _showAiOpenResult(messenger, l10n, result);
  }

  Future<void> _openAiWebsite(
    BuildContext context,
    AppLocalizations l10n,
    AiAssistant app,
    String prompt,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await _aiService.openWebsite(app, prompt);
    if (!mounted) return;
    _showAiOpenResult(messenger, l10n, result);
  }

  void _showAiOpenResult(
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
    AiOpenResult result,
  ) {
    String message;
    if (!result.opened) {
      message = l10n.couldNotOpenLink;
    } else if (result.needsPaste && !result.copied) {
      message = l10n.aiCopyFailed;
    } else if (result.needsPaste) {
      message = l10n.aiPromptCopiedPaste;
    } else {
      message = l10n.aiPromptCopied;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
