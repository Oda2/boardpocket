import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/services/platform_check.dart';
import '../../core/theme/app_theme.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/models/models.dart';
import '../../data/services/barcode_lookup_service.dart';
import '../../data/services/ludopedia_service.dart';
import '../../router/safe_pop.dart';
import '../providers/providers.dart';
import '../widgets/catalog_download.dart';
import 'barcode_scanner_screen.dart';

/// Add-game entry point: search the offline catalog first and tap to
/// add, already filled in (players, time, description, rules).
/// Manual registration stays as the fallback for games the catalog
/// does not know yet.
class CatalogSearchScreen extends StatefulWidget {
  /// Injectable for tests; defaults to the bundled asset catalog.
  final CatalogService? catalogService;

  /// Injectable for tests; defaults to Open Products Facts.
  final BarcodeLookupService? barcodeLookup;

  /// Injectable for tests; defaults to the camera scanner screen.
  final BarcodeCameraBuilder? scannerCameraBuilder;

  /// Injectable for tests; defaults to the real Ludopedia API.
  final LudopediaService? ludopediaService;

  /// Injectable for tests; defaults to the token saved in Settings.
  final String? ludopediaToken;

  /// Overrides the platform capability in tests; on web integrations
  /// are disabled and never called.
  final bool? integrationsSupported;

  /// Registering a friend's game: stored outside the collection
  /// ("De amigos"), playable on the score keeper, owner optional.
  final bool friend;

  const CatalogSearchScreen({
    super.key,
    this.catalogService,
    this.barcodeLookup,
    this.scannerCameraBuilder,
    this.ludopediaService,
    this.ludopediaToken,
    this.integrationsSupported,
    this.friend = false,
  });

  @override
  State<CatalogSearchScreen> createState() => _CatalogSearchScreenState();
}

class _CatalogSearchScreenState extends State<CatalogSearchScreen> {
  late final CatalogService _catalog =
      widget.catalogService ?? CatalogService();
  final _searchController = TextEditingController();
  final _ownerController = TextEditingController();
  bool _loading = true;
  bool _adding = false;
  bool _lookingUpBarcode = false;
  bool _selectMany = false;
  final Set<String> _selected = {};
  String _query = '';
  Timer? _ludopediaDebounce;
  bool _ludopediaLoading = false;
  LudopediaSearchResult? _ludopediaResult;
  late final bool _integrationsSupported =
      widget.integrationsSupported ?? supportsIntegrations;

  @override
  void initState() {
    super.initState();
    // Reopening the flow with a warm catalog skips the spinner.
    if (_catalog.isLoaded) {
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    await _catalog.load();
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _ludopediaDebounce?.cancel();
    _searchController.dispose();
    _ownerController.dispose();
    super.dispose();
  }

  bool _alreadyInCollection(CatalogGame entry, List<Game> owned) {
    final normalizedName = normalizeForSearch(entry.name);
    return owned.any(
      (g) =>
          g.catalogSlug == entry.slug ||
          normalizeForSearch(g.title) == normalizedName,
    );
  }

  /// Builds the stored [Game] for a catalog entry.
  ///
  /// P1-15: the catalog carries no category, so store the neutral
  /// '' instead of inventing 'Family' for every game; the user can
  /// set a real category when editing.
  /// P1-16: persist the canonical '${minutes}m' (same form manual
  /// registration writes) instead of the catalog's raw/localized
  /// label ('20-30 min', '1-2 h', '60 minutes'); display code
  /// localizes from the canonical value.
  Game _gameFromCatalog(CatalogGame indexEntry, CatalogGame entry) {
    final now = DateTime.now();
    final min = (entry.minPlayers ?? 1).clamp(1, 99);
    final max = (entry.maxPlayers ?? min).clamp(min, 99);
    final parsedMinutes = entry.playTimeMinutes;
    final minutes = (parsedMinutes == null || parsedMinutes <= 0)
        ? 60
        : parsedMinutes;
    return Game(
      id: const Uuid().v4(),
      title: entry.name,
      // The cover shown in search (index) is the cover stored:
      // the full base entry may carry a different link_capa.
      imagePath: AdaptiveImage.canonicalCoverUrl(
        indexEntry.coverUrl ?? entry.coverUrl,
      ),
      players: min == max ? '$min' : '$min-$max',
      time: '${minutes}m',
      category: '',
      minPlayers: min,
      maxPlayers: max,
      playTime: minutes,
      catalogSlug: entry.slug,
      description: jsonEncode({
        'en': entry.descriptionEn,
        'ptbr': entry.descriptionPt,
      }),
      rulesMarkdown: jsonEncode({'en': entry.rulesEn, 'ptbr': entry.rulesPt}),
      isOwned: !widget.friend,
      ownerName: widget.friend && _ownerController.text.trim().isNotEmpty
          ? _ownerController.text.trim()
          : null,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> _add(CatalogGame indexEntry) async {
    if (_adding) return;
    setState(() => _adding = true);
    final l10n = AppLocalizations.of(context);
    final provider = context.read<GameProvider>();
    final closeOverlay = showSavingOverlay(context, label: l10n.saving);
    var succeeded = false;
    try {
      // P1-13: fullGame and Game construction are inside the try;
      // previously an exception there left the modal overlay stuck
      // on screen and _adding == true forever.
      // Description + rules live in the compressed full base.
      final entry = await _catalog.fullGame(indexEntry.slug) ?? indexEntry;
      await provider.addGame(_gameFromCatalog(indexEntry, entry));
      succeeded = true;
      closeOverlay();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.catalogAdded(entry.name))));
      // P1-14: popOrGo tolerates an empty stack (tab navigation
      // replaces it); a raw context.pop() throws there.
      context.popOrGo();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    } finally {
      closeOverlay();
      if (mounted && !succeeded) setState(() => _adding = false);
    }
  }

  /// Tapping a suggestion asks first: cover, name and meta, with
  /// Add/Cancel. Nothing is written until the user confirms they
  /// own the game. Multi-select keeps its direct flow.
  Future<void> _confirmAdd(CatalogGame entry) async {
    if (_adding) return;
    final l10n = AppLocalizations.of(context);
    final designer = l10n.displayDesigner(entry.designer);
    final meta = [
      if (entry.playerCountLabel != null) entry.playerCountLabel!,
      if (entry.playTimeLabel != null)
        l10n.displayPlayTime(entry.playTimeLabel),
      ?designer,
    ].join(' \u2022 ');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        // P1-14: cover + name + meta + body overflow short screens
        // and enlarged fonts; let the content scroll.
        scrollable: true,
        title: Text(l10n.catalogConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox(
                width: 180,
                height: 180,
                child: AdaptiveImage(
                  networkUrl: entry.coverUrl,
                  title: entry.name,
                  catalogSlug: entry.slug,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              entry.name,
              textAlign: TextAlign.center,
              style: Theme.of(dialogContext).textTheme.titleMedium,
            ),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(meta, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 12),
            Text(l10n.catalogConfirmBody, textAlign: TextAlign.center),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.catalogConfirmAdd),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _add(entry);
  }

  Future<void> _addSelected(List<Game> owned) async {
    if (_adding || _selected.isEmpty) return;
    setState(() => _adding = true);
    final l10n = AppLocalizations.of(context);
    final provider = context.read<GameProvider>();
    final closeOverlay = showSavingOverlay(context, label: l10n.saving);
    var succeeded = false;
    try {
      // P1-17: build every game first, then one batch add with a
      // single collection reload (looping addGame reloaded per item).
      final games = <Game>[];
      for (final slug in _selected) {
        final indexEntry = _catalog.bySlug(slug);
        if (indexEntry == null || _alreadyInCollection(indexEntry, owned)) {
          continue;
        }
        final entry = await _catalog.fullGame(slug) ?? indexEntry;
        games.add(_gameFromCatalog(indexEntry, entry));
      }
      await provider.addGames(games);
      succeeded = true;
      closeOverlay();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.catalogAddedMany(games.length))),
      );
      context.popOrGo();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    } finally {
      closeOverlay();
      if (mounted && !succeeded) setState(() => _adding = false);
    }
  }

  /// Token from Settings; empty when the integration is off (or in
  /// tests that do not provide a SettingsProvider). Without a
  /// token the screen behaves exactly as before.
  String _ludopediaToken() {
    if (widget.ludopediaToken != null) return widget.ludopediaToken!.trim();
    try {
      return context.read<SettingsProvider>().ludopediaToken;
    } catch (_) {
      return '';
    }
  }

  bool get _ludopediaActive =>
      _integrationsSupported &&
      _ludopediaToken().isNotEmpty &&
      _query.trim().length >= 2;

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _ludopediaDebounce?.cancel();
    if (!_ludopediaActive) {
      setState(() {
        _ludopediaResult = null;
        _ludopediaLoading = false;
      });
      return;
    }
    _ludopediaDebounce = Timer(
      const Duration(milliseconds: 600),
      _searchLudopedia,
    );
  }

  Future<void> _searchLudopedia() async {
    final query = _query.trim();
    final token = _ludopediaToken();
    if (!_integrationsSupported || token.isEmpty || query.length < 2) return;
    setState(() {
      _ludopediaLoading = true;
    });
    final service = widget.ludopediaService ?? LudopediaService();
    final result = await service.search(token, query);
    if (!mounted || _query.trim() != query) return;
    setState(() {
      _ludopediaLoading = false;
      _ludopediaResult = result;
    });
  }

  String _ludopediaError(AppLocalizations l10n, LudopediaStatus status) =>
      switch (status) {
        LudopediaStatus.unauthorized => l10n.ludopediaUnauthorized,
        LudopediaStatus.forbidden => l10n.ludopediaForbidden,
        LudopediaStatus.badResponse => l10n.ludopediaBadResponse,
        _ => l10n.ludopediaNetworkError,
      };

  Future<void> _confirmAddLudopedia(LudopediaGame entry) async {
    if (_adding) return;
    final l10n = AppLocalizations.of(context);
    final meta = [
      if (entry.originalName != null &&
          entry.originalName!.toLowerCase() != entry.name.toLowerCase())
        entry.originalName!,
      if (entry.year != null) '${entry.year}',
      ?entry.designer,
      ?entry.link,
    ].join(' \u2022 ');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(l10n.catalogConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox(
                width: 180,
                height: 180,
                child: AdaptiveImage(
                  networkUrl: entry.thumbUrl,
                  title: entry.name,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              entry.name,
              textAlign: TextAlign.center,
              style: Theme.of(dialogContext).textTheme.titleMedium,
            ),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(meta, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 12),
            Text(l10n.catalogConfirmBody, textAlign: TextAlign.center),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.catalogConfirmAdd),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _addLudopedia(entry);
  }

  Future<void> _addLudopedia(LudopediaGame summary) async {
    if (_adding) return;
    setState(() => _adding = true);
    final l10n = AppLocalizations.of(context);
    final provider = context.read<GameProvider>();
    final closeOverlay = showSavingOverlay(context, label: l10n.saving);
    var succeeded = false;
    try {
      // Detail fills players/time/description when the API provides
      // them; a transport failure still adds from the summary, but
      // a rejected token is reported instead of silently adding.
      var entry = summary;
      final service = widget.ludopediaService ?? LudopediaService();
      final detail = await service.detail(_ludopediaToken(), summary.id);
      if (detail.isOk) {
        entry = summary.mergedWith(detail.game!);
      } else if (detail.status == LudopediaStatus.unauthorized ||
          detail.status == LudopediaStatus.forbidden) {
        closeOverlay();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_ludopediaError(l10n, detail.status))),
        );
        return;
      }
      final now = DateTime.now();
      final min = (entry.minPlayers ?? 1).clamp(1, 99);
      final max = (entry.maxPlayers ?? 4).clamp(min, 99);
      final minutes =
          (entry.playTimeMinutes == null || entry.playTimeMinutes! <= 0)
          ? 60
          : entry.playTimeMinutes!;
      await provider.addGame(
        Game(
          id: const Uuid().v4(),
          title: entry.name,
          imagePath: AdaptiveImage.canonicalCoverUrl(entry.thumbUrl),
          players: min == max ? '$min' : '$min-$max',
          time: '${minutes}m',
          category: entry.category ?? '',
          ludopediaId: entry.id,
          minPlayers: min,
          maxPlayers: max,
          playTime: minutes,
          description: entry.description == null
              ? null
              : jsonEncode({'ptbr': entry.description, 'en': ''}),
          isOwned: !widget.friend,
          ownerName: widget.friend && _ownerController.text.trim().isNotEmpty
              ? _ownerController.text.trim()
              : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
      succeeded = true;
      closeOverlay();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.catalogAdded(entry.name))));
      context.popOrGo();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    } finally {
      closeOverlay();
      if (mounted && !succeeded) setState(() => _adding = false);
    }
  }

  /// Barcode entry point: scan (or type) the box code, resolve it to
  /// a product name online, then pre-fill the catalog search with
  /// that name. A miss/error still searches with the raw code and
  /// offers manual registration — the catalog has no EAN field, so
  /// the name is the bridge.
  Future<void> _scanBarcode() async {
    if (_lookingUpBarcode) return;
    final l10n = AppLocalizations.of(context);
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            BarcodeScannerScreen(cameraBuilder: widget.scannerCameraBuilder),
      ),
    );
    if (code == null || !mounted) return;
    setState(() => _lookingUpBarcode = true);
    final lookup = widget.barcodeLookup ?? BarcodeLookupService();
    final result = await lookup.lookup(code);
    if (!mounted) return;
    setState(() => _lookingUpBarcode = false);
    final messenger = ScaffoldMessenger.of(context);
    if (result.isFound) {
      _searchController.text = result.name!;
      _onQueryChanged(result.name!);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.barcodeFound(result.name!))),
      );
    } else {
      _searchController.text = code;
      _onQueryChanged(code);
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.barcodeNotFound(code)),
          action: SnackBarAction(
            label: l10n.barcodeRegisterManually,
            onPressed: () => context.push(
              widget.friend ? '/add-game/manual?friend=1' : '/add-game/manual',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // P1-14: with the keyboard open the fixed header/subtitle/search
    // plus the stacked bottom buttons exceed the remaining height
    // and the Column overflows. Hide the subtitle and the bottom
    // actions while typing; search + results stay usable.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final owned = context.watch<GameProvider>().games;
    final results = _loading
        ? const <CatalogGame>[]
        : _catalog.search(_query, limit: 30);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(
                title: widget.friend ? l10n.friendsAddGame : l10n.catalogTitle,
              ),
              if (widget.friend)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: TextField(
                    key: const ValueKey('friend-owner-field'),
                    controller: _ownerController,
                    decoration: InputDecoration(
                      labelText: l10n.friendsOwner,
                      hintText: l10n.friendsOwnerHint,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              if (!keyboardOpen)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Text(
                    l10n.catalogSubtitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              // Keys are load-bearing here: hiding the subtitle and
              // bottom actions when the keyboard opens (Android
              // view inset) shifts the Column children, and an
              // unkeyed search field is recreated without focus,
              // closing the keyboard the moment it opens. The key
              // keeps the TextField (and the results scroll state)
              // alive across that rebuild.
              if (!keyboardOpen)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: CatalogInviteBanner(
                    onDownloaded: () async {
                      _catalog.refresh();
                      await _catalog.load();
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              AppSearchBar(
                key: const ValueKey('catalog-search-bar'),
                hint: l10n.catalogSearchHint,
                controller: _searchController,
                onChanged: _onQueryChanged,
                actionKey: const ValueKey('scan-barcode-button'),
                actionIcon: Icons.qr_code_scanner,
                actionTooltip: l10n.scanBarcode,
                onActionTap: _lookingUpBarcode ? null : _scanBarcode,
              ),
              if (_lookingUpBarcode)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text(l10n.barcodeSearching),
                    ],
                  ),
                ),
              Expanded(
                key: const ValueKey('catalog-results'),
                child: _buildResults(l10n, results, owned),
              ),
              if (!keyboardOpen)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_selectMany && _selected.isNotEmpty) ...[
                        AppButton(
                          label: l10n.catalogAddSelected(_selected.length),
                          icon: Icons.playlist_add_check,
                          onPressed: _adding ? null : () => _addSelected(owned),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Stacked full-width: side by side, the long
                      // "Não achou? Cadastre manualmente" label truncated
                      // on phones.
                      AppButton(
                        label: l10n.catalogSelectMany,
                        icon: Icons.checklist,
                        isSecondary: !_selectMany,
                        onPressed: () => setState(() {
                          _selectMany = !_selectMany;
                          if (!_selectMany) _selected.clear();
                        }),
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        label: l10n.catalogManual,
                        icon: Icons.edit_outlined,
                        isSecondary: true,
                        onPressed: () => context.push(
                          widget.friend
                              ? '/add-game/manual?friend=1'
                              : '/add-game/manual',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults(
    AppLocalizations l10n,
    List<CatalogGame> results,
    List<Game> owned,
  ) {
    if (_loading) return const Center(child: AppLoading());
    final showLudopedia = _ludopediaActive;
    if (results.isEmpty && !showLudopedia) {
      return EmptyState(
        illustration: const OwlIllustration(size: 120),
        icon: Icons.search_off_rounded,
        title: _query.trim().isEmpty
            ? l10n.catalogLoadError
            : l10n.catalogNoResults,
        subtitle: l10n.catalogNoResultsDesc,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      children: [
        Text(
          l10n.catalogBrowseHint,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        if (results.isEmpty)
          Text(l10n.catalogNoResults)
        else
          for (final entry in results) ...[
            Builder(
              builder: (context) {
                final already = _alreadyInCollection(entry, owned);
                return _CatalogTile(
                  entry: entry,
                  alreadyAdded: already,
                  alreadyLabel: l10n.catalogAlreadyAdded,
                  selected: _selectMany && _selected.contains(entry.slug),
                  selectMode: _selectMany,
                  onTap: already || _adding
                      ? null
                      : _selectMany
                      ? () => setState(() {
                          _selected.contains(entry.slug)
                              ? _selected.remove(entry.slug)
                              : _selected.add(entry.slug);
                        })
                      : () => _confirmAdd(entry),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
        if (showLudopedia) ..._buildLudopediaSection(l10n, owned),
      ],
    );
  }

  List<Widget> _buildLudopediaSection(AppLocalizations l10n, List<Game> owned) {
    final result = _ludopediaResult;
    return [
      const SizedBox(height: 12),
      Text(
        l10n.ludopediaResults,
        key: const ValueKey('ludopedia-results-header'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 12),
      if (_ludopediaLoading || result == null)
        Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(l10n.ludopediaSearching),
          ],
        )
      else if (!result.isOk)
        Text(
          _ludopediaError(l10n, result.status),
          key: const ValueKey('ludopedia-error'),
        )
      else if (result.games.isEmpty)
        Text(l10n.ludopediaNoResults)
      else
        for (final entry in result.games) ...[
          _LudopediaTile(
            entry: entry,
            alreadyAdded: owned.any(
              (g) =>
                  normalizeForSearch(g.title) == normalizeForSearch(entry.name),
            ),
            alreadyLabel: l10n.catalogAlreadyAdded,
            onTap: _adding ? null : () => _confirmAddLudopedia(entry),
          ),
          const SizedBox(height: 12),
        ],
    ];
  }
}

class _CatalogTile extends StatelessWidget {
  final CatalogGame entry;
  final bool alreadyAdded;
  final String alreadyLabel;
  final bool selected;
  final bool selectMode;
  final VoidCallback? onTap;

  const _CatalogTile({
    required this.entry,
    required this.alreadyAdded,
    required this.alreadyLabel,
    this.selected = false,
    this.selectMode = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final designer = l10n.displayDesigner(entry.designer);
    final meta = [
      if (entry.playerCountLabel != null) entry.playerCountLabel!,
      if (entry.playTimeLabel != null)
        l10n.displayPlayTime(entry.playTimeLabel),
      ?designer,
    ].join(' • ');
    return Semantics(
      button: onTap != null,
      label: entry.name,
      // P1-31: surface/border on the Material/Ink layer so the
      // InkWell ripple paints above the tile instead of underneath
      // an opaque Container.
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      width: 72,
                      height: 52,
                      // Contain, not cover: the 64px portrait micro
                      // cropped into 72x52 looked like a different,
                      // strange cover vs the whole art in collection.
                      child: AdaptiveImage(
                        networkUrl: entry.coverUrl,
                        title: entry.name,
                        catalogSlug: entry.slug,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontFamily:
                                theme.textTheme.headlineSmall?.fontFamily,
                            fontSize: 17,
                          ),
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        if (alreadyAdded) ...[
                          const SizedBox(height: 4),
                          Text(
                            alreadyLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    alreadyAdded
                        ? Icons.check_circle
                        : selectMode
                        ? (selected
                              ? Icons.check_box
                              : Icons.check_box_outline_blank)
                        : Icons.add_circle_outline,
                    color: alreadyAdded || selected
                        ? theme.colorScheme.secondary
                        : AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LudopediaTile extends StatelessWidget {
  final LudopediaGame entry;
  final bool alreadyAdded;
  final String alreadyLabel;
  final VoidCallback? onTap;

  const _LudopediaTile({
    required this.entry,
    required this.alreadyAdded,
    required this.alreadyLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = [
      if (entry.originalName != null &&
          entry.originalName!.toLowerCase() != entry.name.toLowerCase())
        entry.originalName!,
      ?entry.link,
    ].join(' \u2022 ');
    return Semantics(
      button: onTap != null && !alreadyAdded,
      label: entry.name,
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alreadyAdded ? null : onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      width: 72,
                      height: 52,
                      child: AdaptiveImage(
                        networkUrl: entry.thumbUrl,
                        title: entry.name,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontFamily:
                                theme.textTheme.headlineSmall?.fontFamily,
                            fontSize: 17,
                          ),
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        if (alreadyAdded) ...[
                          const SizedBox(height: 4),
                          Text(
                            alreadyLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    alreadyAdded
                        ? Icons.check_circle
                        : Icons.add_circle_outline,
                    color: alreadyAdded
                        ? theme.colorScheme.secondary
                        : AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
