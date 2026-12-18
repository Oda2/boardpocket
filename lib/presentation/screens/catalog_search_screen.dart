import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/models/models.dart';
import '../providers/providers.dart';

/// Add-game entry point: search the offline catalog first and tap to
/// add, already filled in (players, time, description, rules).
/// Manual registration stays as the fallback for games the catalog
/// does not know yet.
class CatalogSearchScreen extends StatefulWidget {
  /// Injectable for tests; defaults to the bundled asset catalog.
  final CatalogService? catalogService;

  const CatalogSearchScreen({super.key, this.catalogService});

  @override
  State<CatalogSearchScreen> createState() => _CatalogSearchScreenState();
}

class _CatalogSearchScreenState extends State<CatalogSearchScreen> {
  late final CatalogService _catalog =
      widget.catalogService ?? CatalogService();
  final _searchController = TextEditingController();
  bool _loading = true;
  bool _adding = false;
  String _query = '';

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
    _searchController.dispose();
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

  Future<void> _add(CatalogGame entry) async {
    if (_adding) return;
    setState(() => _adding = true);
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final min = entry.minPlayers ?? 1;
    final max = entry.maxPlayers ?? min;
    final minutes = entry.playTimeMinutes ?? 60;
    final game = Game(
      id: const Uuid().v4(),
      title: entry.name,
      imagePath: entry.coverUrl,
      players: min == max ? '$min' : '$min-$max',
      time: entry.playTimeLabel ?? '${minutes}m',
      category: 'Family',
      minPlayers: min,
      maxPlayers: max,
      playTime: minutes,
      catalogSlug: entry.slug,
      description: jsonEncode({
        'en': entry.descriptionEn,
        'ptbr': entry.descriptionPt,
      }),
      rulesMarkdown: jsonEncode({'en': entry.rulesEn, 'ptbr': entry.rulesPt}),
      createdAt: now,
      updatedAt: now,
    );
    try {
      await context.read<GameProvider>().addGame(game);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.catalogAdded(entry.name))));
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _adding = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
              AppHeaderWithBack(title: l10n.catalogTitle),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Text(
                  l10n.catalogSubtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              AppSearchBar(
                hint: l10n.catalogSearchHint,
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
              ),
              Expanded(child: _buildResults(l10n, results, owned)),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: AppButton(
                  label: l10n.catalogManual,
                  icon: Icons.edit_outlined,
                  isSecondary: true,
                  onPressed: () => context.push('/add-game/manual'),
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
    if (results.isEmpty) {
      return EmptyState(
        illustration: const OwlIllustration(size: 120),
        icon: Icons.search_off_rounded,
        title: _query.trim().isEmpty
            ? l10n.catalogLoadError
            : l10n.catalogNoResults,
        subtitle: l10n.catalogNoResultsDesc,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      itemCount: results.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            l10n.catalogBrowseHint,
            style: Theme.of(context).textTheme.headlineSmall,
          );
        }
        final entry = results[index - 1];
        final already = _alreadyInCollection(entry, owned);
        return _CatalogTile(
          entry: entry,
          alreadyAdded: already,
          alreadyLabel: l10n.catalogAlreadyAdded,
          onTap: already || _adding ? null : () => _add(entry),
        );
      },
    );
  }
}

class _CatalogTile extends StatelessWidget {
  final CatalogGame entry;
  final bool alreadyAdded;
  final String alreadyLabel;
  final VoidCallback? onTap;

  const _CatalogTile({
    required this.entry,
    required this.alreadyAdded,
    required this.alreadyLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = [
      if (entry.playerCountLabel != null) entry.playerCountLabel!,
      if (entry.playTimeLabel != null) entry.playTimeLabel!,
      if (entry.designer != null) entry.designer!,
    ].join(' • ');
    return Semantics(
      button: onTap != null,
      label: entry.name,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  width: 72,
                  height: 52,
                  child: AdaptiveImage(
                    networkUrl: entry.coverUrl,
                    fit: BoxFit.cover,
                    placeholder: Container(
                      color: AppColors.sage.withValues(alpha: 0.2),
                      child: const Icon(
                        Icons.casino_outlined,
                        color: AppColors.sageDark,
                      ),
                    ),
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
                        fontFamily: theme.textTheme.headlineSmall?.fontFamily,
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
                          color: AppColors.sageDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                alreadyAdded ? Icons.check_circle : Icons.add_circle_outline,
                color: alreadyAdded ? AppColors.sageDark : AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
