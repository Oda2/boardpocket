import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/services/platform_check.dart';
import '../../core/utils/category_normalize.dart';
import '../../core/utils/price_format.dart';
import '../../data/models/models.dart';
import '../../data/services/ludopedia_service.dart';
import '../../data/services/ludopedia_sync_service.dart';
import '../providers/providers.dart';
import '../widgets/complexity_bar.dart';
import '../widgets/detail_action_button.dart';
import '../widgets/selection_tile.dart';

class AddGameScreen extends StatelessWidget {
  final String? gameId;

  /// Injectable for tests; production uses the real API client.
  final LudopediaService? ludopediaService;

  /// Registering a friend's game ("De amigos"): not owned, owner
  /// name optional, still playable on the score keeper.
  final bool friend;

  const AddGameScreen({
    super.key,
    this.gameId,
    this.friend = false,
    this.ludopediaService,
  });

  @override
  Widget build(BuildContext context) {
    return _GameFormScreen(
      gameId: gameId,
      friend: friend,
      ludopediaService: ludopediaService,
    );
  }
}

class _GameFormScreen extends StatefulWidget {
  final String? gameId;
  final bool friend;
  final LudopediaService? ludopediaService;

  const _GameFormScreen({
    this.gameId,
    this.friend = false,
    this.ludopediaService,
  });

  @override
  State<_GameFormScreen> createState() => _GameFormScreenState();
}

class _GameFormScreenState extends State<_GameFormScreen> {
  final _titleController = TextEditingController();
  final _ownerController = TextEditingController();
  String? _selectedImagePath;
  int _minPlayers = 1;
  int _maxPlayers = 4;

  /// Upper bound for the player selectors. Party games go well past 20
  /// (Werewolf, Billionaires' Club is 4-45), so this stays generous.
  static const int kMaxPlayerCount = 99;
  int _playTime = 60;
  double _complexity = 3;
  DateTime? _acquiredAt = DateTime.now();
  final _priceController = TextEditingController();
  bool _syncingLudopedia = false;
  String _category = 'Strategy';
  Game? _existingGame;
  bool _isLoading = false;
  bool _loadFailed = false;
  bool _isSaving = false;
  String? _titleError;

  static const List<String> _baseCategories = [
    'Strategy',
    'Family',
    'Party',
    'Euro',
    'Solo',
    'Co-op',
    'Abstract',
  ];
  bool get _isEditing => widget.gameId != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) _loadGame();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<PlayerProvider>().loadPlayers();
      } on ProviderNotFoundException {
        // Roster is optional in standalone form tests.
      }
    });
  }

  Future<void> _loadGame() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final game = await context.read<GameProvider>().getGameById(
        widget.gameId!,
      );
      if (!mounted) return;
      if (game == null) {
        setState(() {
          _isLoading = false;
          _loadFailed = true;
        });
        return;
      }
      setState(() {
        _existingGame = game;
        _titleController.text = game.title;
        _ownerController.text = game.ownerName ?? '';
        _selectedImagePath = game.imagePath;
        // P1-12: clamp loaded values to the selectors' ranges; a
        // legacy/backup row outside them (min 0, playTime 0,
        // complexity 9) left the steppers stuck or overflowing.
        _minPlayers = (game.minPlayers ?? 1).clamp(1, kMaxPlayerCount);
        _maxPlayers = (game.maxPlayers ?? 4).clamp(
          _minPlayers,
          kMaxPlayerCount,
        );
        _playTime = (game.playTime ?? 60).clamp(5, 480);
        _complexity = (game.complexity ?? 3).clamp(0, 5).toDouble();
        _acquiredAt = game.acquiredAt ?? game.createdAt;
        _priceController.text = game.purchasePriceCents == null
            ? ''
            : formatPriceInput(game.purchasePriceCents!);
        // P2-13: a variant spelling ("Estratégia") selects the
        // canonical chip instead of appending a duplicate one.
        _category = canonicalCategory(game.category);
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

  List<String> _categoryOptions(List<String> existing) {
    final result = <String>['', ..._baseCategories];
    void add(String value) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return;
      if (result.any((item) => sameCategory(item, trimmed))) return;
      result.add(canonicalCategory(trimmed));
    }

    for (final value in existing) {
      add(value);
    }
    add(_category);
    final rest = result.sublist(1)
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return ['', ...rest];
  }

  Future<void> _addCustomCategory() async {
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NewCategoryDialog(l10n: l10n),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final canonical = canonicalCategory(name);
    setState(() => _category = canonical);
  }

  List<Player> _rosterSuggestions(BuildContext context) {
    try {
      final players = Provider.of<PlayerProvider>(
        context,
        listen: true,
      ).players;
      final names = <String>[];
      for (final player in players) {
        final name = player.name.trim();
        if (name.isNotEmpty && !names.contains(name)) names.add(name);
      }
      names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return [
        for (final name in names)
          Player(id: name, name: name, createdAt: DateTime(0)),
      ];
    } on ProviderNotFoundException {
      return const [];
    }
  }

  Widget _buildOwnerSuggestions(BuildContext context, AppLocalizations l10n) {
    final suggestions = _rosterSuggestions(context);
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final selected = _ownerController.text.trim();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.friendsOwnerSuggestions,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final player in suggestions)
                ChoiceChip(
                  key: ValueKey('owner-suggestion-${player.name}'),
                  avatar: const Icon(Icons.person_outline, size: 16),
                  label: Text(player.name),
                  selected: selected == player.name,
                  onSelected: (_) {
                    setState(() => _ownerController.text = player.name);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_titleController.text.trim().isEmpty) {
      setState(
        () => _titleError = AppLocalizations.of(context).pleaseEnterGameTitle,
      );
      return;
    }
    setState(() => _titleError = null);
    setState(() => _isSaving = true);
    final closeOverlay = showSavingOverlay(
      context,
      label: AppLocalizations.of(context).saving,
    );
    try {
      if (_isEditing && _existingGame != null) {
        final updatedGame = _existingGame!.copyWith(
          title: _titleController.text.trim(),
          imagePath: _selectedImagePath,
          players: '$_minPlayers-$_maxPlayers',
          time: '${_playTime}m',
          category: _category,
          minPlayers: _minPlayers,
          maxPlayers: _maxPlayers,
          playTime: _playTime,
          complexity: _complexity,
          acquiredAt: _acquiredAt,
          purchasePriceCents: parsePriceToCents(_priceController.text),
          ownerName: _existingGame!.isOwned
              ? _existingGame!.ownerName
              : (_ownerController.text.trim().isEmpty
                    ? null
                    : _ownerController.text.trim()),
          updatedAt: DateTime.now(),
        );
        await context.read<GameProvider>().updateGame(updatedGame);
      } else {
        final game = Game(
          id: const Uuid().v4(),
          title: _titleController.text.trim(),
          imagePath: _selectedImagePath,
          players: '$_minPlayers-$_maxPlayers',
          time: '${_playTime}m',
          category: _category,
          minPlayers: _minPlayers,
          maxPlayers: _maxPlayers,
          playTime: _playTime,
          complexity: _complexity,
          acquiredAt: _acquiredAt,
          purchasePriceCents: parsePriceToCents(_priceController.text),
          isOwned: !widget.friend,
          ownerName: widget.friend && _ownerController.text.trim().isNotEmpty
              ? _ownerController.text.trim()
              : null,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await context.read<GameProvider>().addGame(game);
      }
      closeOverlay();
      if (!mounted) return;
      context.popOrGo();
    } catch (_) {
      closeOverlay();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveError)),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Opens the online cover search, pre-filled with the title already typed.
  ///
  /// Returns the chosen image URL, which is stored as-is in `imagePath`:
  /// nothing is downloaded, the platform fetches it when the card is shown.
  Future<void> _searchCover() async {
    final title = _titleController.text.trim();
    final location = Uri(
      path: '/search-cover',
      queryParameters: {if (title.isNotEmpty) 'q': title},
    );

    final imageUrl = await context.push<String>(location.toString());
    if (imageUrl != null && mounted) {
      setState(() => _selectedImagePath = imageUrl);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _ownerController.dispose();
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
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(
                title: _isEditing
                    ? l10n.editGame
                    : widget.friend
                    ? l10n.friendsAddGame
                    : l10n.newBoardGame,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTextField(
                        label: l10n.gameTitle,
                        controller: _titleController,
                        hint: l10n.enterGameTitle,
                        icon: Icons.label_outline,
                        errorText: _titleError,
                        onChanged: (_) {
                          if (_titleError != null) {
                            setState(() => _titleError = null);
                          }
                        },
                      ),
                      if (widget.friend ||
                          (_existingGame != null &&
                              !_existingGame!.isOwned)) ...[
                        const SizedBox(height: 24),
                        _buildTextField(
                          label: l10n.friendsOwner,
                          controller: _ownerController,
                          hint: l10n.friendsOwnerHint,
                          icon: Icons.people_outline,
                          onChanged: (_) => setState(() {}),
                        ),
                        _buildOwnerSuggestions(context, l10n),
                      ],
                      const SizedBox(height: 24),
                      ImageUpload(
                        imagePath: _selectedImagePath,
                        hintText: l10n.uploadCover,
                        onImageSelected: (path) =>
                            setState(() => _selectedImagePath = path),
                        onSearchTap: _searchCover,
                        onImageRemoved: (path) =>
                            setState(() => _selectedImagePath = path),
                      ),
                      const SizedBox(height: 24),
                      // P1-12: only the selectors flex. The old
                      // _buildRow wrapped every child (including the
                      // 16dp spacer) in Expanded, squeezing each
                      // selector into a third of the width and
                      // overflowing NumberInput on narrow screens.
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildNumberSelector(
                              label: l10n.minPlayers,
                              value: _minPlayers,
                              min: 1,
                              max: _maxPlayers,
                              onChanged: (v) => setState(() => _minPlayers = v),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildNumberSelector(
                              label: l10n.maxPlayers,
                              value: _maxPlayers,
                              min: _minPlayers,
                              max: kMaxPlayerCount,
                              onChanged: (v) => setState(() => _maxPlayers = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildNumberSelector(
                        label: l10n.playTime,
                        value: _playTime,
                        min: 5,
                        max: 480,
                        suffix: 'm',
                        onChanged: (v) => setState(() => _playTime = v),
                      ),
                      const SizedBox(height: 24),
                      _buildCategoryCombo(
                        label: l10n.category,
                        options: _categoryOptions(
                          context.watch<GameProvider>().categories,
                        ),
                        l10n: l10n,
                      ),
                      const SizedBox(height: 24),
                      _buildComplexity(l10n),
                      const SizedBox(height: 24),
                      _buildAcquiredAndPrice(l10n),
                      if (_isEditing) ...[
                        const SizedBox(height: 24),
                        _buildLudopediaSync(l10n),
                      ],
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

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String? errorText,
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
          errorText: errorText,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildNumberSelector({
    required String label,
    required int value,
    required int min,
    required int max,
    String? suffix,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        // P1-12: half-width selector on a 320dp screen (or with
        // enlarged fonts / two-digit values) is narrower than
        // NumberInput's intrinsic width; scale down instead of
        // overflowing. No-op when it already fits.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: NumberInput(
            value: value,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  /// Category as a searchable combo: the list grows with custom
  /// categories (and long Ludopedia ones), so chips no longer fit.
  /// The field shows the current value; tapping opens a sheet with
  /// search, "no category" and "new category".
  Widget _buildCategoryCombo({
    required String label,
    required List<String> options,
    required AppLocalizations l10n,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('add-category-button'),
              onPressed: _addCustomCategory,
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.addCategory),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: const ValueKey('category-combo'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => _pickCategory(options, l10n),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.category_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.categoryLabel(_category),
                      key: const ValueKey('category-combo-value'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickCategory(
    List<String> options,
    AppLocalizations l10n,
  ) async {
    var query = '';
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final needle = query.trim().toLowerCase();
          final visible = [
            for (final option in options)
              if (needle.isEmpty ||
                  l10n.categoryLabel(option).toLowerCase().contains(needle) ||
                  option.toLowerCase().contains(needle))
                option,
          ];
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SizedBox(
                height:
                    (MediaQuery.sizeOf(context).height -
                        MediaQuery.viewInsetsOf(context).bottom) *
                    0.7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                      child: Text(
                        l10n.categoryPickTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: TextField(
                        key: const ValueKey('category-search-field'),
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: l10n.categorySearchHint,
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onChanged: (value) =>
                            setSheetState(() => query = value),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final (index, option) in visible.indexed)
                            SelectionTile(
                              key: ValueKey(
                                'category-option-${option.isEmpty ? 'none' : option}',
                              ),
                              index: index,
                              selected:
                                  sameCategory(option, _category) ||
                                  (option.isEmpty && _category.trim().isEmpty),
                              title: Text(l10n.categoryLabel(option)),
                              trailing:
                                  sameCategory(option, _category) ||
                                      (option.isEmpty &&
                                          _category.trim().isEmpty)
                                  ? const Icon(Icons.check)
                                  : null,
                              onTap: () =>
                                  Navigator.of(sheetContext).pop(option),
                            ),
                          SelectionTile(
                            key: const ValueKey('category-option-new'),
                            index: visible.length,
                            leading: const Icon(Icons.add),
                            title: Text(l10n.addCategory),
                            onTap: () async {
                              Navigator.of(sheetContext).pop();
                              await _addCustomCategory();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _category = picked);
    }
  }

  Widget _buildComplexity(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.complexity,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ComplexityBarInput(
          value: _complexity,
          valueLabel: l10n.complexityValue(_complexity.toStringAsFixed(1)),
          onChanged: (v) => setState(() => _complexity = v),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.complexityHint,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildAcquiredAndPrice(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final acquired = _acquiredAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.acquiredAt,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: const ValueKey('acquired-at-field'),
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: acquired ?? now,
                firstDate: DateTime(1990),
                lastDate: now.add(const Duration(days: 365)),
              );
              if (picked != null && mounted) {
                setState(() => _acquiredAt = picked);
              }
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      acquired == null
                          ? l10n.acquiredAtHint
                          : MaterialLocalizations.of(context)
                                .formatShortDate(acquired),
                      key: const ValueKey('acquired-at-value'),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  if (acquired != null)
                    IconButton(
                      key: const ValueKey('acquired-at-clear'),
                      tooltip: l10n.acquiredClear,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _acquiredAt = null),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        _buildTextField(
          label: l10n.purchasePrice,
          controller: _priceController,
          hint: l10n.purchasePriceHint,
          icon: Icons.payments_outlined,
        ),
      ],
    );
  }

  /// Individual Ludopedia sync while editing: same service as the
  /// collection sync in Settings, for this one game. Without a
  /// token (or on web) the button is disabled with the reason.
  Widget _buildLudopediaSync(AppLocalizations l10n) {
    String token = '';
    try {
      token = context.watch<SettingsProvider>().ludopediaToken;
    } catch (_) {
      token = '';
    }
    final supported = supportsIntegrations;
    final enabled = supported && token.isNotEmpty && !_syncingLudopedia;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailActionButton(
          key: const ValueKey('ludopedia-sync-game'),
          label: l10n.ludopediaSyncGame,
          icon: Icons.sync_outlined,
          onPressed: enabled ? () => _syncWithLudopedia(l10n, token) : null,
        ),
        const SizedBox(height: 8),
        Text(
          !supported
              ? l10n.ludopediaSyncWeb
              : token.isEmpty
              ? l10n.ludopediaSyncNoToken
              : l10n.ludopediaSyncGameHint,
          key: const ValueKey('ludopedia-sync-hint'),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Future<void> _syncWithLudopedia(AppLocalizations l10n, String token) async {
    final existing = _existingGame;
    if (existing == null || _syncingLudopedia) return;
    setState(() => _syncingLudopedia = true);
    // Sync the game as currently typed (title may have been fixed),
    // keeping local data (plays, ownership, acquisition, price).
    final base = existing.copyWith(
      title: _titleController.text.trim().isEmpty
          ? existing.title
          : _titleController.text.trim(),
    );
    Game? updated;
    final result = await LudopediaSyncService(service: widget.ludopediaService)
        .syncGames(
          token: token,
          games: [base],
          onUpdate: (game) async => updated = game,
        );
    if (!mounted) return;
    setState(() => _syncingLudopedia = false);
    final messenger = ScaffoldMessenger.of(context);
    if (result.isOk && updated != null) {
      final game = updated!;
      setState(() {
        _existingGame = game;
        _selectedImagePath = game.imagePath;
        _minPlayers = (game.minPlayers ?? _minPlayers).clamp(
          1,
          kMaxPlayerCount,
        );
        _maxPlayers = (game.maxPlayers ?? _maxPlayers).clamp(
          _minPlayers,
          kMaxPlayerCount,
        );
        _playTime = (game.playTime ?? _playTime).clamp(5, 480);
        if (game.complexity != null) {
          _complexity = game.complexity!.clamp(0, 5).toDouble();
        }
        _category = canonicalCategory(game.category);
      });
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.ludopediaSyncGameDone)),
      );
    } else if (result.isOk) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.ludopediaSyncNotFound)),
      );
    } else {
      messenger.showSnackBar(SnackBar(content: Text(l10n.ludopediaSyncError)));
    }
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
          label: _isEditing ? l10n.save : l10n.addToCollection,
          icon: _isEditing ? Icons.save : Icons.library_add,
          onPressed: _save,
        ),
      ),
    );
  }
}

class _NewCategoryDialog extends StatefulWidget {
  final AppLocalizations l10n;

  const _NewCategoryDialog({required this.l10n});

  @override
  State<_NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<_NewCategoryDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = widget.l10n.categoryNameRequired);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.l10n.newCategoryTitle),
      content: TextField(
        key: const ValueKey('new-category-field'),
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: widget.l10n.categoryName,
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('new-category-save'),
          onPressed: _submit,
          child: Text(widget.l10n.save),
        ),
      ],
    );
  }
}
