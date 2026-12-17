import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/services/services.dart';
import '../providers/providers.dart';

class AddWishlistScreen extends StatelessWidget {
  final String? itemId;

  const AddWishlistScreen({super.key, this.itemId});

  @override
  Widget build(BuildContext context) {
    return _WishlistFormScreen(itemId: itemId);
  }
}

class _WishlistFormScreen extends StatefulWidget {
  final String? itemId;

  const _WishlistFormScreen({this.itemId});

  @override
  State<_WishlistFormScreen> createState() => _WishlistFormScreenState();
}

class _WishlistFormScreenState extends State<_WishlistFormScreen> {
  final _titleController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final _purchaseUrlController = TextEditingController();
  final _priceController = TextEditingController();
  WishlistItem? _existingItem;
  bool _isLoading = false;
  bool _loadFailed = false;
  bool _isSaving = false;
  bool get _isEditing => widget.itemId != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) _loadItem();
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
        _priceController.text = item.price ?? '';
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

  Future<void> _save() async {
    if (_isSaving) return;
    if (_titleController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the game name')),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      String? orNull(String v) => v.isNotEmpty ? v : null;
      if (_isEditing && _existingItem != null) {
        final updatedItem = _existingItem!.copyWith(
          title: _titleController.text,
          imageUrl: orNull(_imageUrlController.text),
          purchaseUrl: orNull(_purchaseUrlController.text),
          price: orNull(_priceController.text),
        );
        await context.read<WishlistProvider>().updateItem(updatedItem);
      } else {
        final item = WishlistItem(
          id: const Uuid().v4(),
          title: _titleController.text,
          imageUrl: orNull(_imageUrlController.text),
          purchaseUrl: orNull(_purchaseUrlController.text),
          price: orNull(_priceController.text),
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
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(l10n),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTextField(
                      label: 'Game Name',
                      controller: _titleController,
                      hint: 'Enter game name',
                      icon: Icons.games_outlined,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    _buildStoreLinks(l10n),
                    const SizedBox(height: 24),
                    _buildTextField(
                      label: 'Image URL',
                      controller: _imageUrlController,
                      hint: 'https://example.com/image.jpg',
                      icon: Icons.image_outlined,
                      keyboardType: TextInputType.url,
                      onChanged: (_) => setState(() {}),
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
                      label: 'Purchase Link',
                      controller: _purchaseUrlController,
                      hint: 'https://store.example.com/game',
                      icon: Icons.shopping_cart_outlined,
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 24),
                    _buildTextField(
                      label: 'Price',
                      controller: _priceController,
                      hint: '59.99',
                      icon: Icons.attach_money,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 24),
                    _buildDateField(isDark),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
            _buildFooter(l10n, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          IconButton(
            onPressed: () => context.popOrGo(),
            icon: const Icon(Icons.arrow_back_ios),
            color: AppColors.primary,
          ),
          Expanded(
            child: Text(
              _isEditing ? 'Edit Wishlist Item' : 'Add to Wishlist',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 18),
            ),
          ),
          TextButton(
            onPressed: () => context.popOrGo(),
            child: Text(l10n.cancel),
          ),
        ],
      ),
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
                onPressed: () => StoreSearch.open(entry, title),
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

  Widget _buildDateField(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Created At',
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
                    ? _formatDate(_existingItem!.createdAt)
                    : _formatDate(DateTime.now()),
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
          label: _isEditing ? 'Save Changes' : 'Add to Wishlist',
          icon: _isEditing ? Icons.save : Icons.favorite_border,
          onPressed: _save,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
