import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/price_format.dart';
import '../../data/models/models.dart';
import '../../data/services/store_search.dart';
import '../../router/router.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

enum _WishlistFilter { all, highPriority, upTo200, recent }

class _WishlistScreenState extends State<WishlistScreen> {
  _WishlistFilter _filter = _WishlistFilter.all;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WishlistProvider>().loadItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wishlistProvider = context.watch<WishlistProvider>();
    final allItems = wishlistProvider.filteredItems;
    final items = switch (_filter) {
      _WishlistFilter.all => allItems,
      _WishlistFilter.highPriority =>
        allItems.where((i) => i.priority > 0).toList(),
      _WishlistFilter.upTo200 =>
        allItems
            .where(
              (i) =>
                  i.currentPriceCents != null && i.currentPriceCents! <= 20000,
            )
            .toList(),
      _WishlistFilter.recent => [
        ...allItems,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
    };
    final priced = wishlistProvider.items
        .where((i) => i.currentPriceCents != null)
        .toList();
    final totalCents = priced.fold<int>(
      0,
      (sum, i) => sum + i.currentPriceCents!,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: const BottomTabBar(activeRoute: '/wishlist'),
      floatingActionButton: null,
      body: PaperBackground(
        child: SafeArea(
          // Leftovers: one scroll view for header + list. At font
          // scale 2.0 the fixed header/chips/sort block alone is
          // taller than a 640dp viewport, so a Column with an
          // Expanded list overflowed by ~279px; slivers let the
          // whole page scroll instead.
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => context.popOrGo(),
                          ),
                          Expanded(
                            child: Text(
                              l10n.wishlist,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('wishlist-add-button'),
                            tooltip: l10n.addToWishlist,
                            icon: const Icon(Icons.favorite_border_rounded),
                            color: AppColors.primary,
                            onPressed: () => context.push('/add-wishlist'),
                          ),
                        ],
                      ),
                      Text(
                        l10n.wishlistSaved(wishlistProvider.items.length),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final (filter, label, icon) in [
                              (_WishlistFilter.all, l10n.all, null),
                              (
                                _WishlistFilter.highPriority,
                                l10n.priorityHigh,
                                Icons.star_rounded,
                              ),
                              (
                                _WishlistFilter.upTo200,
                                l10n.upToPrice200,
                                null,
                              ),
                              (
                                _WishlistFilter.recent,
                                l10n.sortRecent,
                                Icons.keyboard_arrow_down_rounded,
                              ),
                            ]) ...[
                              ChoiceChip(
                                key: ValueKey('wishlist-filter-$filter'),
                                avatar: icon == null
                                    ? null
                                    : Icon(icon, size: 16),
                                label: Text(label),
                                selected: _filter == filter,
                                selectedColor: AppColors.sageDark,
                                labelStyle: TextStyle(
                                  color: _filter == filter
                                      ? Colors.white
                                      : null,
                                  fontWeight: FontWeight.w700,
                                ),
                                onSelected: (_) =>
                                    setState(() => _filter = filter),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              if (wishlistProvider.isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: AppLoading()),
                )
              else if (wishlistProvider.error != null &&
                  wishlistProvider.items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.error_outline,
                    title: l10n.loadError,
                    action: ElevatedButton.icon(
                      onPressed: wishlistProvider.loadItems,
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.tryAgain),
                    ),
                  ),
                )
              else if (items.isEmpty &&
                  (wishlistProvider.hasActiveFilter ||
                      _filter != _WishlistFilter.all))
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    illustration: const OwlIllustration(),
                    icon: Icons.filter_alt_off_outlined,
                    title: l10n.noResultsTitle,
                    subtitle: l10n.noResultsSubtitle,
                    action: ElevatedButton.icon(
                      onPressed: wishlistProvider.clearFilter,
                      icon: const Icon(Icons.filter_alt_off_outlined),
                      label: Text(l10n.clearFilters),
                    ),
                  ),
                )
              else if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    illustration: const OwlIllustration(),
                    icon: Icons.favorite_border,
                    title: l10n.yourWishlistIsEmpty,
                    subtitle: l10n.addGamesYouWant,
                    action: AppButton(
                      label: l10n.addToWishlist,
                      icon: Icons.add,
                      width: 260,
                      onPressed: () => context.push('/add-wishlist'),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) =>
                        _buildWishlistItem(context, items[index]),
                  ),
                ),
              if (priced.isNotEmpty && items.isNotEmpty)
                SliverToBoxAdapter(
                  child: Container(
                    key: const ValueKey('wishlist-total'),
                    margin: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mustard,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.card_giftcard_rounded,
                          color: Colors.black87,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.wishlistTotal,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatBrl(totalCents),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    color: Colors.black87,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            Text(
                              l10n.wishlistTotalIn(priced.length),
                              style: const TextStyle(color: Colors.black87),
                            ),
                          ],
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

  Widget _buildWishlistItem(BuildContext context, WishlistItem item) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final current = item.currentPriceCents;
    final store = _storeLabel(item.purchaseUrl);
    final meta = [
      l10n.playerRangeLabel(item.players),
      l10n.displayPlayTime(item.time),
    ].where((e) => e.isNotEmpty).join(' • ');
    final category = (item.category ?? item.tag ?? '').trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        key: ValueKey('wishlist-item-${item.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/edit-wishlist/${item.id}'),
        onLongPress: () => _showItemOptions(item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 92,
                      height: 118,
                      child: AdaptiveImage(
                        localPath: item.imagePath,
                        // The cached offline copy wins over the remote URL.
                        networkUrl: (item.imagePath ?? '').trim().isEmpty
                            ? item.imageUrl
                            : null,
                        title: item.title,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  if (item.priority > 0)
                    Positioned(
                      top: -8,
                      right: -14,
                      child: Container(
                        key: ValueKey('wishlist-priority-seal-${item.id}'),
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppColors.mustard,
                          shape: BoxShape.circle,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: Colors.black87,
                            ),
                            Text(
                              l10n.priorityHigh,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: const TextStyle(
                                fontSize: 7,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 26),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(meta, style: theme.textTheme.bodyMedium),
                    ],
                    if (category.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        l10n.categoryLabel(category),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    if (current != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        formatBrl(current),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: item.isAtOrBelowTarget
                              ? theme.colorScheme.secondary
                              : AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ] else if (_legacyPriceLabel(item.price) != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _legacyPriceLabel(item.price)!,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                    if (item.isAtOrBelowTarget)
                      Text(
                        l10n.priceAtTarget,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.secondary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    Row(
                      children: [
                        if (store != null) ...[
                          const Icon(
                            Icons.sell_outlined,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(child: Text(store)),
                        ] else
                          const Spacer(),
                        IconButton(
                          key: ValueKey('wishlist-heart-${item.id}'),
                          tooltip: l10n.buy,
                          icon: const Icon(
                            Icons.favorite_rounded,
                            color: AppColors.primary,
                          ),
                          onPressed: () => _launchUrl(item),
                        ),
                      ],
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

  /// Store name only when the saved purchase link proves it;
  /// otherwise omitted instead of invented.
  String? _storeLabel(String? url) {
    final host = Uri.tryParse(url ?? '')?.host.toLowerCase() ?? '';
    if (host.contains('amazon')) return 'Amazon';
    if (host.contains('ludofy')) return 'Ludofy';
    if (host.contains('mercadolivre') || host.contains('mercadolibre')) {
      return 'Mercado Livre';
    }
    if (host.contains('shopee')) return 'Shopee';
    if (host.contains('magazineluiza') || host.contains('magalu')) {
      return 'Magalu';
    }
    return null;
  }

  /// Options for one wishlist item: search it in every storefront we
  /// know (reusing the [StoreSearch] link builders), then the usual
  /// buy / edit / delete actions.
  void _showItemOptions(WishlistItem item) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: Theme.of(sheetContext).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.addedOn(l10n.formatDate(item.createdAt)),
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.priority,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (value, label) in [
                      (1, l10n.priorityHigh),
                      (0, l10n.priorityNormal),
                      (-1, l10n.priorityLow),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: item.priority == value,
                        onSelected: (_) async {
                          Navigator.of(sheetContext).pop();
                          await context.read<WishlistProvider>().updateItem(
                            item.copyWith(priority: value),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildPriceSection(sheetContext, l10n, item),
                const SizedBox(height: 20),
                Text(
                  l10n.searchWhereToBuy,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final entry in StoreSearch.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.12,
                      ),
                      child: Icon(entry.icon, color: AppColors.primary),
                    ),
                    title: Text(entry.label),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _openStore(entry, item);
                    },
                  ),
                const Divider(height: 32),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: const Icon(
                      Icons.shopping_cart,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(l10n.buy),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _launchUrl(item);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.petrol.withValues(alpha: 0.12),
                    child: const Icon(Icons.edit, color: AppColors.petrol),
                  ),
                  title: Text(l10n.edit),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.push('/edit-wishlist/${item.id}');
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(sheetContext).colorScheme.error
                        .withValues(alpha: 0.12),
                    child: Icon(
                      Icons.delete,
                      color: Theme.of(sheetContext).colorScheme.error,
                    ),
                  ),
                  title: Text(l10n.delete),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _deleteItem(item);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Current/target price and the recorded history (newest first) in
  /// the long-press sheet.
  Widget _buildPriceSection(
    BuildContext context,
    AppLocalizations l10n,
    WishlistItem item,
  ) {
    final current = item.currentPriceCents;
    final target = item.targetPriceCents;
    final history = [...item.priceHistory]
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.priceHistory, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (current != null)
          Text('${l10n.currentPrice}: ${formatBrl(current)}'),
        if (target != null) Text(l10n.targetPriceValue(formatBrl(target))),
        if (item.isAtOrBelowTarget)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.priceAtTarget,
              style: TextStyle(
                color: Theme.of(context).colorScheme.secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        const SizedBox(height: 8),
        if (history.isEmpty)
          Text(
            l10n.noPriceHistory,
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          for (final entry in history)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(l10n.formatDate(entry.recordedAt))),
                  const SizedBox(width: 12),
                  Text(formatBrl(entry.cents)),
                ],
              ),
            ),
      ],
    );
  }

  Future<void> _openStore(StoreSearchEntry entry, WishlistItem item) async {
    final opened = await StoreSearch.open(entry, item.title);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).couldNotOpenLink)),
      );
    }
  }

  Future<void> _deleteItem(WishlistItem item) async {
    final confirmed = await showConfirmDeleteDialog(context, name: item.title);
    if (!confirmed || !mounted) return;
    try {
      await context.read<WishlistProvider>().deleteItem(item.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).deleteError)),
      );
    }
  }

  Future<void> _launchUrl(WishlistItem item) async {
    // No purchase link saved: search the title on Google instead of
    // doing nothing, which read as a broken button.
    final uri =
        StoreSearch.normalizePurchaseUrl(item.purchaseUrl) ??
        StoreSearch.google(item.title);
    final opened = await StoreSearch.openExternal(uri);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).couldNotOpenLink)),
      );
    }
  }

  String? _legacyPriceLabel(String? raw) {
    if (raw == null) return null;
    final cents = parsePriceToCents(raw);
    return cents == null ? raw : formatBrl(cents);
  }
}
