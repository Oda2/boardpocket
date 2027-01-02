import 'package:material_ui/material_ui.dart';

import 'package:go_router/go_router.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/price_format.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/models/models.dart';
import '../../data/services/services.dart';
import '../providers/providers.dart';
import '../widgets/selection_tile.dart';

class AddWishlistScreen extends StatelessWidget {
  final String? itemId;

  /// Injectable for tests; defaults to the bundled offline catalog.
  final CatalogService? catalogService;

  const AddWishlistScreen({super.key, this.itemId, this.catalogService});

  @override
  Widget build(BuildContext context) {
    return _WishlistFormScreen(itemId: itemId, catalogService: catalogService);
  }
}

class _WishlistFormScreen extends StatefulWidget {
  final String? itemId;
  final CatalogService? catalogService;

  const _WishlistFormScreen({this.itemId, this.catalogService});

  @override
  State<_WishlistFormScreen> createState() => _WishlistFormScreenState();
}

class _WishlistFormScreenState extends State<_WishlistFormScreen> {
  final _titleController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final _purchaseUrlController = TextEditingController();
  final _priceController = TextEditingController();
  final _targetPriceController = TextEditingController();
  WishlistItem? _existingItem;
  bool _isLoading = false;
  bool _loadFailed = false;
  bool _isSaving = false;
  String? _titleError;
  String? _imageUrlError;
  String? _purchaseUrlError;
  String? _priceError;
  String? _targetPriceError;
  bool get _isEditing => widget.itemId != null;
  late final CatalogService _catalog =
      widget.catalogService ?? CatalogService();
  List<CatalogGame> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _loadItem();
    } else {
      _catalog.load();
    }
  }

  void _onTitleChanged(String value) {
    setState(() {
      _titleError = null;
      _suggestions = value.trim().length < 2
          ? const []
          : _catalog.search(value, limit: 5);
    });
  }

  void _applySuggestion(CatalogGame entry) {
    setState(() {
      _titleController.text = entry.name;
      if ((entry.coverUrl ?? '').isNotEmpty) {
        _imageUrlController.text =
            AdaptiveImage.canonicalCoverUrl(entry.coverUrl) ?? '';
      }
      _suggestions = const [];
      _titleError = null;
      _imageUrlError = null;
    });
  }

  Future<void> _loadItem() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final item = await context.read<WishlistProvider>().getItemById(
        widget.itemId!,
      );
      if (!mounted) return;
      if (item == null) {
        setState(() {
          _isLoading = false;
          _loadFailed = true;
        });
        return;
      }
      setState(() {
        _existingItem = item;
        _titleController.text = item.title;
        _imageUrlController.text = item.imageUrl ?? '';
        _purchaseUrlController.text = item.purchaseUrl ?? '';
        _priceController.text = item.currentPriceCents != null
            ? formatPriceInput(item.currentPriceCents!)
            : (item.price ?? '');
        _targetPriceController.text = item.targetPriceCents != null
            ? formatPriceInput(item.targetPriceCents!)
            : '';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  bool _isValidUrl(String value) =>
      StoreSearch.normalizePurchaseUrl(value) != null;

  String? _normalizedUrl(String value) =>
      StoreSearch.normalizePurchaseUrl(value)?.toString();

  Future<void> _save() async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _titleError = _titleController.text.trim().isEmpty
          ? l10n.pleaseEnterGameName
          : null;
      _imageUrlError =
          _imageUrlController.text.trim().isNotEmpty &&
              !_isValidUrl(_imageUrlController.text)
          ? l10n.invalidUrl
          : null;
      _purchaseUrlError =
          _purchaseUrlController.text.trim().isNotEmpty &&
              !_isValidUrl(_purchaseUrlController.text)
          ? l10n.invalidUrl
          : null;
      _priceError =
          _priceController.text.trim().isNotEmpty &&
              parsePriceToCents(_priceController.text) == null
          ? l10n.invalidPrice
          : null;
      _targetPriceError =
          _targetPriceController.text.trim().isNotEmpty &&
              parsePriceToCents(_targetPriceController.text) == null
          ? l10n.invalidPrice
          : null;
    });
    if (_titleError != null ||
        _imageUrlError != null ||
        _purchaseUrlError != null ||
        _priceError != null ||
        _targetPriceError != null) {
      return;
    }
    final currentPriceCents = parsePriceToCents(_priceController.text);
    final targetPriceCents = parsePriceToCents(_targetPriceController.text);
    final imageUrl = _normalizedUrl(_imageUrlController.text);
    setState(() => _isSaving = true);
    try {
      if (_isEditing && _existingItem != null) {
        final existing = _existingItem!;
        // Keep the cached offline cover only while the URL is
        // unchanged; a new/cleared URL drops it (the provider then
        // downloads the new one or clears the image).
        final keepCachedCover =
            imageUrl != null && imageUrl == existing.imageUrl;
        final updatedItem = existing.copyWith(
          title: _titleController.text.trim(),
          imagePath: keepCachedCover ? existing.imagePath : null,
          imageUrl: imageUrl,
          purchaseUrl: _normalizedUrl(_purchaseUrlController.text),
          // Legacy text mirrors the formatted current price.
          price: currentPriceCents == null
              ? null
              : formatBrl(currentPriceCents),
          currentPriceCents: currentPriceCents,
          targetPriceCents: targetPriceCents,
        );
        await context.read<WishlistProvider>().updateItem(updatedItem);
      } else {
        final item = WishlistItem(
          id: const Uuid().v4(),
          title: _titleController.text.trim(),
          imageUrl: imageUrl,
          purchaseUrl: _normalizedUrl(_purchaseUrlController.text),
          price: currentPriceCents == null
              ? null
              : formatBrl(currentPriceCents),
          currentPriceCents: currentPriceCents,
          targetPriceCents: targetPriceCents,
          createdAt: DateTime.now(),
        );
        await context.read<WishlistProvider>().addItem(item);
      }
      if (!mounted) return;
      context.popOrGo();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveError)),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _imageUrlController.dispose();
    _purchaseUrlController.dispose();
    _priceController.dispose();
    _targetPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(body: Center(child: AppLoading()));
    }
    if (_loadFailed) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.error_outline,
          title: l10n.gameNotFound,
          subtitle: l10n.loadError,
          action: ElevatedButton(
            onPressed: () => context.popOrGo(),
            child: Text(l10n.goBack),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(
                title: _isEditing ? l10n.editWishlistItem : l10n.addToWishlist,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTextField(
                        label: l10n.gameName,
                        controller: _titleController,
                        hint: l10n.enterGameName,
                        icon: Icons.games_outlined,
                        errorText: _titleError,
                        onChanged: _onTitleChanged,
                      ),
                      if (_suggestions.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _buildCatalogSuggestions(l10n),
                      ],
                      const SizedBox(height: 12),
                      _buildStoreLinks(l10n),
                      const SizedBox(height: 24),
                      _buildTextField(
                        label: l10n.imageUrl,
                        controller: _imageUrlController,
                        hint: 'https://example.com/image.jpg',
                        icon: Icons.image_outlined,
                        keyboardType: TextInputType.url,
                        errorText: _imageUrlError,
                        onChanged: (_) => setState(() => _imageUrlError = null),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _searchCover,
                          icon: const Icon(Icons.image_search, size: 20),
                          label: Text(l10n.searchCovers),
                        ),
                      ),
                      if (_imageUrlController.text.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _buildImagePreview(),
                      ],
                      const SizedBox(height: 24),
                      _buildTextField(
                        label: l10n.purchaseLink,
                        controller: _purchaseUrlController,
                        hint: 'https://store.example.com/game',
                        icon: Icons.shopping_cart_outlined,
                        keyboardType: TextInputType.url,
                        errorText: _purchaseUrlError,
                        onChanged: (_) =>
                            setState(() => _purchaseUrlError = null),
                      ),
                      const SizedBox(height: 24),
                      _buildTextField(
                        label: l10n.currentPrice,
                        controller: _priceController,
                        hint: '1.234,56',
                        icon: Icons.attach_money,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        errorText: _priceError,
                        onChanged: (_) => setState(() => _priceError = null),
                      ),
                      const SizedBox(height: 24),
                      _buildTextField(
                        label: l10n.targetPrice,
                        controller: _targetPriceController,
                        hint: '999,90',
                        icon: Icons.flag_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        errorText: _targetPriceError,
                        onChanged: (_) =>
                            setState(() => _targetPriceError = null),
                      ),
                      const SizedBox(height: 24),
                      _buildDateField(l10n, isDark),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
              _buildFooter(l10n, isDark),
            ],
          ),
        ),
      ),
    );
  }

  /// Offline catalog suggestions: tap to fill name (and cover).
  Widget _buildCatalogSuggestions(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.catalogBrowseHint,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        for (final (index, entry) in _suggestions.indexed)
          Material(
            color: Colors.transparent,
            child: SelectionTile(
              index: index,
              rounded: true,
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(entry.name),
              subtitle: Text(
                [
                  if (entry.playerCountLabel != null) entry.playerCountLabel!,
                  if (entry.playTimeLabel != null)
                    l10n.displayPlayTime(entry.playTimeLabel),
                ].join(' · '),
              ),
              onTap: () => _applySuggestion(entry),
            ),
          ),
      ],
    );
  }

  /// Opens each storefront's search page for the title already typed.
  Widget _buildStoreLinks(AppLocalizations l10n) {
    final title = _titleController.text.trim();
    if (title.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.searchWhereToBuy,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in StoreSearch.entries)
              ActionChip(
                avatar: Icon(entry.icon, size: 18),
                label: Text(entry.label),
                onPressed: () async {
                  final opened = await StoreSearch.open(entry, title);
                  if (!opened && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.couldNotOpenLink)),
                    );
                  }
                },
              ),
          ],
        ),
      ],
    );
  }

  /// Looks up a cover reference with the same free search used on the game
  /// form, and stores the chosen URL.
  Future<void> _searchCover() async {
    final title = _titleController.text.trim();
    final location = Uri(
      path: '/search-cover',
      queryParameters: {if (title.isNotEmpty) 'q': title},
    );
    final imageUrl = await context.push<String>(location.toString());
    if (imageUrl != null && mounted) {
      setState(() => _imageUrlController.text = imageUrl);
    }
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    String? errorText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        TextFieldInput(
          controller: controller,
          hint: hint,
          icon: icon,
          keyboardType: keyboardType,
          onChanged: onChanged,
          errorText: errorText,
        ),
      ],
    );
  }

  Widget _buildImagePreview() {
    return Container(
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ImagePreviewInput(imageUrl: _imageUrlController.text),
      ),
    );
  }

  Widget _buildDateField(AppLocalizations l10n, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.createdAt,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(9999),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                color: AppColors.primary.withValues(alpha: 0.6),
                size: 20,
              ),
              const SizedBox(width: 12),
              Text(
                _isEditing && _existingItem != null
                    ? l10n.formatDate(_existingItem!.createdAt)
                    : l10n.formatDate(DateTime.now()),
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(AppLocalizations l10n, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Theme.of(context).scaffoldBackgroundColor,
            (Theme.of(context).scaffoldBackgroundColor).withValues(alpha: 0),
          ],
        ),
      ),
      child: SafeArea(
        child: AppButton(
          label: _isEditing ? l10n.saveChanges : l10n.addToWishlist,
          icon: _isEditing ? Icons.save : Icons.favorite_border,
          onPressed: _save,
        ),
      ),
    );
  }
}
