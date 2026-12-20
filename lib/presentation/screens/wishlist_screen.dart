import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/services/store_search.dart';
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
          child: Column(
            children: [
              AppHeader(subtitle: 'BoardPocket', title: l10n.wishlist),
              ChipSelector(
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
                  filter == l10n.all ? WishlistProvider.allCategories : filter,
                ),
              ),
              if (items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.wishlistLongPressHint,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Expanded(
                child: wishlistProvider.isLoading
                    ? const Center(child: AppLoading())
                    : items.isEmpty && wishlistProvider.hasActiveFilter
                    ? EmptyState(
                        illustration: const OwlIllustration(),
                        icon: Icons.filter_alt_off_outlined,
                        title: l10n.noResultsTitle,
                        subtitle: l10n.noResultsSubtitle,
                        action: ElevatedButton.icon(
                          onPressed: wishlistProvider.clearFilter,
                          icon: const Icon(Icons.filter_alt_off_outlined),
                          label: Text(l10n.clearFilters),
                        ),
                      )
                    : items.isEmpty
                    ? EmptyState(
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
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          return _buildWishlistItem(context, items[index]);
                        },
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
    return ListItem(
      title: item.title,
      subtitle: l10n.addedOn(_formatDate(item.createdAt)),
      localImagePath: item.imagePath,
      networkImageUrl: item.imageUrl,
      tag: item.tag,
      trailingText: item.price,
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
          backgroundColor: AppColors.wine.withValues(alpha: 0.12),
          iconColor: AppColors.wine,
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
                  l10n.addedOn(_formatDate(item.createdAt)),
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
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
                    backgroundColor: AppColors.wine.withValues(alpha: 0.12),
                    child: const Icon(Icons.delete, color: AppColors.wine),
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

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
