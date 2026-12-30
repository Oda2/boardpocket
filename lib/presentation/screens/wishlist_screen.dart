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

class _WishlistScreenState extends State<WishlistScreen> {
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
    final items = wishlistProvider.filteredItems;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: const BottomTabBar(activeRoute: '/wishlist'),
      floatingActionButton: items.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/add-wishlist'),
              icon: const Icon(Icons.add),
              label: Text(l10n.addToWishlist),
            ),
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
                child: AppHeader(
                  subtitle: 'BoardPocket',
                  title: l10n.wishlist,
                  leading: IconActionButton(
                    icon: Icons.arrow_back_ios_new,
                    isDark: Theme.of(context).brightness == Brightness.dark,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onTap: () => context.popOrGo(),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: ChipSelector(
                  labelBuilder: l10n.categoryLabel,
                  items: [l10n.all, ...wishlistProvider.categories],
                  // Provider stores the 'All' sentinel; chip shows the
                  // localized label (same mapping as Collection).
                  selected:
                      wishlistProvider.selectedCategory ==
                          WishlistProvider.allCategories
                      ? l10n.all
                      : wishlistProvider.selectedCategory,
                  onSelected: (filter) => wishlistProvider.setCategory(
                    filter == l10n.all
                        ? WishlistProvider.allCategories
                        : filter,
                  ),
                ),
              ),
              if (wishlistProvider.items.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                    // P2-01: Wrap instead of a fixed Row so the sort
                    // chips flow to the next line on narrow screens
                    // (320 dp) and with enlarged system fonts instead
                    // of overflowing.
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.sortBy,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        ChoiceChip(
                          label: Text(l10n.sortRecent),
                          selected:
                              wishlistProvider.sort == WishlistSort.recent,
                          onSelected: (_) =>
                              wishlistProvider.setSort(WishlistSort.recent),
                        ),
                        ChoiceChip(
                          label: Text(l10n.sortPriority),
                          selected:
                              wishlistProvider.sort == WishlistSort.priority,
                          onSelected: (_) =>
                              wishlistProvider.setSort(WishlistSort.priority),
                        ),
                        ChoiceChip(
                          label: Text(l10n.sortBestDeal),
                          selected:
                              wishlistProvider.sort == WishlistSort.bestDeal,
                          onSelected: (_) =>
                              wishlistProvider.setSort(WishlistSort.bestDeal),
                        ),
                      ],
                    ),
                  ),
                ),
              if (items.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l10n.wishlistLongPressHint,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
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
              else if (items.isEmpty && wishlistProvider.hasActiveFilter)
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
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) =>
                        _buildWishlistItem(context, items[index]),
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
    final current = item.currentPriceCents;
    final target = item.targetPriceCents;
    return ListItem(
      title: item.title,
      subtitle: [
        if (item.priority != 0)
          item.priority > 0 ? '★ ${l10n.priorityHigh}' : l10n.priorityLow,
        l10n.addedOn(l10n.formatDate(item.createdAt)),
        if (target != null) l10n.targetPriceValue(formatBrl(target)),
      ].join('\n'),
      localImagePath: item.imagePath,
      networkImageUrl: item.imageUrl,
      tag: item.tag,
      // P1-19: legacy free-text price goes through the price helpers
      // when it parses, instead of showing the raw typed string.
      trailingText: current == null ? _legacyPriceLabel(item.price) : null,
      trailingWidget: current == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatBrl(current),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: item.isAtOrBelowTarget
                        ? Theme.of(context).colorScheme.secondary
                        : AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (item.isAtOrBelowTarget) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.priceAtTarget,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSecondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
      onTap: () => context.push('/edit-wishlist/${item.id}'),
      // Long-press opens the store options sheet (Mercado Livre,
      // Amazon, Google Shopping, ...) plus the same actions as the
      // icon buttons below.
      onLongPress: () => _showItemOptions(item),
      actions: [
        ListItemAction(
          icon: Icons.shopping_cart,
          tooltip: l10n.buy,
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          iconColor: AppColors.primary,
          onTap: () => _launchUrl(item),
        ),
        ListItemAction(
          icon: Icons.edit,
          tooltip: l10n.edit,
          backgroundColor: AppColors.petrol.withValues(alpha: 0.12),
          iconColor: AppColors.petrol,
          onTap: () => context.push('/edit-wishlist/${item.id}'),
        ),
        ListItemAction(
          icon: Icons.delete,
          tooltip: l10n.delete,
          backgroundColor: Theme.of(context).colorScheme.error
              .withValues(alpha: 0.12),
          iconColor: Theme.of(context).colorScheme.error,
          onTap: () => _deleteItem(item),
        ),
      ],
    );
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
