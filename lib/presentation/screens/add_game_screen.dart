import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/utils/category_normalize.dart';
import '../../data/models/models.dart';
import '../providers/providers.dart';

class AddGameScreen extends StatelessWidget {
  final String? gameId;

  /// Registering a friend's game ("De amigos"): not owned, owner
  /// name optional, still playable on the score keeper.
  final bool friend;

  const AddGameScreen({super.key, this.gameId, this.friend = false});

  @override
  Widget build(BuildContext context) {
    return _GameFormScreen(gameId: gameId, friend: friend);
  }
}

class _GameFormScreen extends StatefulWidget {
  final String? gameId;
  final bool friend;

  const _GameFormScreen({this.gameId, this.friend = false});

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
  int _complexity = 3;
  String _category = 'Strategy';
  Game? _existingGame;
  bool _isLoading = false;
  bool _loadFailed = false;
  bool _isSaving = false;
  String? _titleError;

  final List<String> _categories = [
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
        _complexity = (game.complexity ?? 3).toInt().clamp(1, 5);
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
          complexity: _complexity.toDouble(),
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
          complexity: _complexity.toDouble(),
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
                        ),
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
                      _buildChipSelector(
                        label: l10n.category,
                        // P1-15: catalog games carry the neutral ''
                        // category; show the known options with none
                        // selected instead of an empty chip.
                        options:
                            _categories.any(
                                  (c) => sameCategory(c, _category),
                                ) ||
                                _category.isEmpty
                            ? _categories
                            : [..._categories, _category],
                        l10n: l10n,
                      ),
                      const SizedBox(height: 24),
                      _buildStarRating(label: l10n.complexity),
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

  Widget _buildChipSelector({
    required String label,
    required List<String> options,
    required AppLocalizations l10n,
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
        ChipSelectorInput(
          items: options,
          labelBuilder: l10n.categoryLabel,
          selected: _category,
          onSelected: (c) => setState(() => _category = c),
        ),
      ],
    );
  }

  Widget _buildStarRating({required String label}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        RatingStarsInput(
          value: _complexity,
          onChanged: (v) => setState(() => _complexity = v),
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
          label: _isEditing ? l10n.save : l10n.addToCollection,
          icon: _isEditing ? Icons.save : Icons.library_add,
          onPressed: _save,
        ),
      ),
    );
  }
}
