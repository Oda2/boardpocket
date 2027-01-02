import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/utils/display_format.dart';
import '../../data/catalog/catalog_service.dart';
import '../../data/models/models.dart';
import '../../data/services/card_recognition.dart';
import '../../data/services/cover_storage_service.dart';
import '../../data/services/ludopedia_play_sync_service.dart';
import '../../data/services/card_text_recognizer.dart';
import '../../data/services/score_engine.dart';
import '../../data/services/score_rules.dart';
import '../../data/services/scoring_preset_service.dart';
import '../../data/services/scoring_preset_defaults.dart';
import '../../data/services/score_share_server.dart';
import '../../data/services/score_share_server_types.dart';
import '../providers/game_provider.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';
import '../widgets/card_scan_confirmation.dart';
import '../widgets/score_analysis_view.dart';
import '../widgets/score_calculator_panel.dart';
import '../widgets/score_replay.dart';
import '../widgets/bottom_tab_bar.dart';
import '../widgets/score_live_share_dialog.dart';
import '../widgets/score_share_sheet.dart';
import '../widgets/turn_timer.dart';
import '../widgets/match_photos.dart';
import 'score_history_screen.dart';
import 'scheduled_matches_screen.dart';
import 'people_screen.dart';
import 'score_guest_screen.dart';

enum _OutcomeAction { finish, continuePlaying, randomWinner, continueTieBreak }

enum _EndMatchAction { register, remove }

/// Icons a user can assign to a saved scoring preset.
const Map<String, IconData> _presetIconKeys = {
  'dice': Icons.casino_outlined,
  'cards': Icons.style_outlined,
  'strategy': Icons.extension_outlined,
  'train': Icons.train_outlined,
  'castle': Icons.castle_outlined,
  'house': Icons.house_outlined,
  'trophy': Icons.emoji_events_outlined,
  'star': Icons.star_outline_rounded,
  'tune': Icons.tune_outlined,
  'pawn': Icons.person_outline_rounded,
  'timer': Icons.timer_outlined,
  'book': Icons.menu_book_outlined,
};

/// Current avatar (photo/emoji/icon) for a session player, looked up
/// in the people registry by id: the session only snapshots the name,
/// so without this the board/entry/result showed no icon at all and
/// it was hard to tell who is who at the table. A person removed from
/// the registry keeps the initial-letter avatar from the snapshot.
String? _sessionPlayerAvatar(BuildContext context, String playerId) {
  PlayerProvider? provider;
  try {
    provider = Provider.of<PlayerProvider>(context, listen: true);
  } on ProviderNotFoundException {
    return null;
  }
  for (final player in provider.players) {
    if (player.id == playerId) return player.avatar;
  }
  return null;
}

Widget _sessionAvatar(
  BuildContext context,
  ScoreSessionPlayer player, {
  double radius = 20,
}) {
  return PersonAvatar(
    name: player.playerName,
    avatar: _sessionPlayerAvatar(context, player.playerId),
    radius: radius,
  );
}

Future<XFile?> _pickCardImage(ImageSource source) =>
    ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 90);

class ScoreScreen extends StatefulWidget {
  final String? initialGameId;

  /// Viewing a past match from a person's history: standings and
  /// rounds only, no actions that would change the session.
  final bool readOnly;

  /// Opened as the Score bottom tab: shows the tab bar plus the tab
  /// home sections (join, latest matches, history) above the wizard.
  final bool asTab;

  /// Injectable for tests; defaults to the bundled catalog index.
  final CatalogService? catalogService;

  /// Injectable card OCR service; defaults to ML Kit on Android/iOS.
  final CardTextRecognizer? cardTextRecognizer;

  /// Injectable image picker for tests; defaults to image_picker.
  final Future<XFile?> Function(ImageSource source)? cardImagePicker;

  /// Injectable live share server for tests; defaults to the local
  /// HTTP server (native) or the unsupported web stub.
  final ScoreShareServer? shareServer;

  /// Injectable scoring preset table loader for tests.
  final ScoringPresetService? presetService;

  const ScoreScreen({
    super.key,
    this.initialGameId,
    this.readOnly = false,
    this.asTab = false,
    this.catalogService,
    this.cardTextRecognizer,
    this.cardImagePicker,
    this.shareServer,
    this.presetService,
  });

  @override
  State<ScoreScreen> createState() => _ScoreScreenState();
}

class _ScoreScreenState extends State<ScoreScreen> {
  final _gameQuery = TextEditingController();
  final _target = TextEditingController(text: '100');
  final _newPlayer = TextEditingController();
  final _judge = TextEditingController();
  final _presetName = TextEditingController();
  final _presetSearch = TextEditingController();
  final _wizardScroll = ScrollController();
  String _presetIconKey = 'dice';

  /// Selected people in table (seat) order.
  final List<String> _order = [];
  int _step = 0;

  /// Tab home first: Nova partida is an action that opens the
  /// wizard, instead of the wizard embedded below the history.
  bool _wizardOpen = false;
  bool _configTouched = false;
  bool _lastConfigApplied = false;
  final Random _random = Random();
  ScoreMode _mode = ScoreMode.target;
  ScoreRule _rule = ScoreRule.standard;
  List<ScoreCategory> _customCategories = [];
  List<ScoringPreset> _presets = defaultScoringPresets;
  String? _selectedPresetSlug;
  bool _customScoringSelected = false;
  bool _savePreset = false;
  CardInputMode _cardInputMode = CardInputMode.inputOnly;
  bool _groupsEnabled = false;
  MatchTimerMode _timerMode = MatchTimerMode.total;
  int _turnSeconds = 90;
  final _customTurnSeconds = TextEditingController(text: '90');
  int _groupCount = 0;
  final Map<String, int> _playerGroups = {};
  bool _gamePresetApplied = false;
  bool _creating = false;
  bool _showAnalysis = false;
  bool _initialGameApplied = false;
  bool _catalogLoaded = false;
  late final CatalogService _catalog =
      widget.catalogService ?? CatalogService();
  late final CardTextRecognizer _cardRecognizer =
      widget.cardTextRecognizer ?? createCardTextRecognizer();
  late final ScoreShareServer _shareServer =
      widget.shareServer ?? ScoreShareServer();
  late final ScoringPresetService _presetService =
      widget.presetService ?? ScoringPresetService();
  ScoreProvider? _trackedScoreProvider;
  String? _sharedSessionId;
  String? _shareUrl;
  bool _shareStarting = false;

  /// Guest suggestions waiting for review, mirrored from the share
  /// server queue; approved values pre-fill the round entry and are
  /// cleared once the round is launched.
  List<ScoreShareSuggestion> _pendingSuggestions = const [];
  final ValueNotifier<List<ScoreGuest>> _shareGuests = ValueNotifier([]);
  final Map<String, int> _approvedSuggestions = {};
  String? _selectedGameId;
  String? _selectedGameSlug;

  Timer? _matchClock;

  static GameProvider? _maybeGameProvider(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return Provider.of<GameProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _wizardOpen = widget.initialGameId != null;
    _matchClock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final detail = _trackedScoreProvider?.detail;
      if (detail != null &&
          detail.session.status == 'active' &&
          detail.session.trackTime) {
        setState(() {});
      }
    });
    _catalog.load().then((_) {
      if (!mounted) return;
      _catalogLoaded = true;
      if (!_configTouched) {
        _applyLastConfig(
          context.read<ScoreProvider>(),
          gameId: _selectedGameId,
          title: _gameQuery.text,
          slug: _selectedGameSlug,
        );
      }
      unawaited(_loadScoringPresets());
    });
    unawaited(_loadScoringPresets());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PlayerProvider>().loadPlayers();
      final scoreProvider = context.read<ScoreProvider>();
      _trackedScoreProvider = scoreProvider;
      scoreProvider.addListener(_onScoreChanged);
      scoreProvider.loadActive().then((_) {
        if (!mounted) return;
        if (!_configTouched) {
          // The learned preset needs the session history, which may
          // land after the preselected game did.
          _applyLastConfig(
            context.read<ScoreProvider>(),
            gameId: _selectedGameId,
            title: _gameQuery.text,
            slug: _selectedGameSlug,
          );
        }
        unawaited(_loadScoringPresets());
      });
      final gameProvider = _maybeGameProvider(context);
      if (gameProvider == null) return;
      gameProvider.loadGames().then((_) {
        if (!mounted) return;
        _applyInitialGame(gameProvider.allGames);
      });
    });
  }

  void _applyInitialGame(List<Game> games) {
    if (_initialGameApplied) return;
    _initialGameApplied = true;
    final id = widget.initialGameId;
    if (id == null) return;
    for (final game in games) {
      if (game.id == id) {
        setState(() {
          _selectedGameId = game.id;
          _selectedGameSlug = game.catalogSlug;
          _gameQuery.text = game.title;
        });
        _applyLastConfig(
          context.read<ScoreProvider>(),
          gameId: game.id,
          title: game.title,
          slug: game.catalogSlug,
        );
        return;
      }
    }
  }

  @override
  void dispose() {
    _matchClock?.cancel();
    _trackedScoreProvider?.removeListener(_onScoreChanged);
    unawaited(_shareServer.stop());
    _gameQuery.dispose();
    _target.dispose();
    _newPlayer.dispose();
    _judge.dispose();
    _presetName.dispose();
    _presetSearch.dispose();
    _wizardScroll.dispose();
    super.dispose();
  }

  Future<void> _loadScoringPresets() async {
    try {
      final score = context.read<ScoreProvider>();
      final presets = await _presetService.load(
        overlay: _catalogLoaded ? _catalog.overlay : null,
        userPresets: score.customPresets,
      );
      if (!mounted) return;
      setState(() => _presets = presets);
    } catch (_) {
      // Presets are optional; the built-in rule chips still work.
    }
  }

  ScoringPreset? get _selectedPreset {
    final slug = _selectedPresetSlug;
    if (slug == null) return null;
    for (final preset in _presets) {
      if (preset.slug == slug) return preset;
    }
    return null;
  }

  List<int> get _wizardSteps => [0, 1, if (_customScoringSelected) 2, 3];

  List<ScoreCategory> _localizedCategories(
    List<ScoreCategory> categories,
    AppLocalizations l10n,
  ) => [
    for (final category in categories)
      category.label != null
          ? category
          : ScoreCategory(
              category.id,
              category.points,
              label: l10n.scoreCategoryLabel(category.id),
            ),
  ];

  List<ScoreCategory> _categoriesForCurrentRule(AppLocalizations l10n) {
    if (_customCategories.isNotEmpty) return List.of(_customCategories);
    if (_rule == ScoreRule.catan) {
      return _localizedCategories(ScoreRules.catan.categories, l10n);
    }
    final preset = _selectedPreset;
    if (preset != null && preset.categories.isNotEmpty) {
      return preset.categoriesFor(Localizations.localeOf(context).languageCode);
    }
    return const [];
  }

  void _selectRuleOption(ScoreRule rule, AppLocalizations l10n) {
    final previousCategories = _categoriesForCurrentRule(l10n);
    setState(() {
      _rule = rule;
      _selectedPresetSlug = null;
      _customScoringSelected = true;
      _configTouched = true;
      _gamePresetApplied = false;
      if (rule != ScoreRule.cards) {
        _cardInputMode = CardInputMode.inputOnly;
      }
      if (rule == ScoreRule.custom) {
        if (_customCategories.isEmpty && previousCategories.isNotEmpty) {
          _customCategories = previousCategories;
        }
      } else if (rule == ScoreRule.catan) {
        _customCategories = previousCategories.isNotEmpty
            ? previousCategories
            : _localizedCategories(ScoreRules.catan.categories, l10n);
      } else {
        _customCategories = [];
      }
    });
  }

  void _selectPreset(ScoringPreset preset, AppLocalizations l10n) {
    final lang = Localizations.localeOf(context).languageCode;
    final presetSlug = (preset.gameSlug ?? '').trim();
    final presetTitle = (preset.gameTitle ?? '').trim();
    String? linkedTitle;
    String? linkedSlug;
    String? linkedGameId;
    if (presetSlug.isNotEmpty || presetTitle.isNotEmpty) {
      final games =
          _maybeGameProvider(context, listen: false)?.allGames ??
          const <Game>[];
      Game? matched;
      if (presetSlug.isNotEmpty) {
        matched = games
            .where((game) => game.catalogSlug == presetSlug)
            .firstOrNull;
      }
      if (matched == null && presetTitle.isNotEmpty) {
        final needle = presetTitle.toLowerCase();
        matched = games
            .where((game) => game.title.trim().toLowerCase() == needle)
            .firstOrNull;
      }
      linkedTitle =
          matched?.title ??
          (presetTitle.isNotEmpty ? presetTitle : preset.nameFor(lang));
      linkedSlug = (matched?.catalogSlug ?? '').trim().isNotEmpty
          ? matched!.catalogSlug
          : (presetSlug.isNotEmpty ? presetSlug : null);
      linkedGameId = matched?.id;
    }
    setState(() {
      _selectedPresetSlug = preset.slug;
      _rule = preset.rule;
      _cardInputMode = preset.rule == ScoreRule.cards
          ? preset.cardInputMode
          : CardInputMode.inputOnly;
      _customScoringSelected = true;
      _configTouched = true;
      _gamePresetApplied = false;
      if (preset.target != null) {
        _target.text = '${preset.target}';
      }
      if (preset.categories.isNotEmpty) {
        _customCategories = preset.categoriesFor(lang);
      } else if (preset.rule == ScoreRule.catan) {
        _customCategories = _localizedCategories(
          ScoreRules.catan.categories,
          l10n,
        );
      } else {
        _customCategories = [];
      }
      if (linkedTitle != null) {
        _gameQuery.text = linkedTitle;
        _selectedGameId = linkedGameId;
        _selectedGameSlug = linkedSlug;
      }
    });
  }

  void _openPersonalized(AppLocalizations l10n) {
    final categories = _categoriesForCurrentRule(l10n);
    setState(() {
      _customScoringSelected = true;
      _mode = ScoreMode.target;
      _configTouched = true;
      _gamePresetApplied = false;
      if (_rule == ScoreRule.standard || _rule == ScoreRule.lowest) {
        _rule = ScoreRule.custom;
        _selectedPresetSlug = null;
        if (_customCategories.isEmpty && categories.isNotEmpty) {
          _customCategories = categories;
        }
      } else if (_rule == ScoreRule.catan && _customCategories.isEmpty) {
        _customCategories = categories;
      }
      if (_presetName.text.trim().isEmpty) {
        _presetName.text = _gameQuery.text.trim();
      }
    });
  }

  void _convertToCustom(AppLocalizations l10n) {
    if (_rule != ScoreRule.custom) {
      final existing = _categoriesForCurrentRule(l10n);
      _rule = ScoreRule.custom;
      if (_customCategories.isEmpty && existing.isNotEmpty) {
        _customCategories = existing;
      }
    }
    _selectedPresetSlug = null;
    _customScoringSelected = true;
  }

  bool _isPresetSelected(ScoringPreset preset) {
    if (_selectedPresetSlug != null) return _selectedPresetSlug == preset.slug;
    if (preset.rule == ScoreRule.catan || preset.rule == ScoreRule.cards) {
      return _rule == preset.rule;
    }
    return false;
  }

  /// Elapsed clock from match start: live while active, fixed once
  /// finished. Null when the match opted out of time tracking.
  Duration? _matchElapsed(ScoreSession session) {
    if (!session.trackTime) return null;
    final end = session.status == 'finished'
        ? (session.finishedAt ?? session.startedAt)
        : DateTime.now();
    final diff = end.difference(session.startedAt);
    return diff.isNegative ? Duration.zero : diff;
  }

  void _onScoreChanged() {
    final sharedId = _sharedSessionId;
    if (sharedId == null) return;
    final detail = _trackedScoreProvider?.detail;
    if (detail == null || detail.session.id != sharedId) {
      unawaited(_stopSharing());
      return;
    }
    _shareServer.update(detail);
  }

  Map<String, String> _shareLabels(AppLocalizations l10n) => {
    'live': l10n.scoreSharePageLive,
    'finished': l10n.scoreSharePageFinished,
    'round': l10n.scoreSharePageRound,
    'winner': l10n.scoreSharePageWinner,
    'targetReached': l10n.scoreSharePageTargetReached,
    'lastRound': l10n.scoreSharePageLastRound,
    'history': l10n.scoreSharePageHistory,
    'waiting': l10n.scoreSharePageWaiting,
    'target': l10n.scoreSharePageTarget,
    'group': l10n.scoreSharePageGroup,
    'evolution': l10n.scoreAnalysisSectionEvolution,
    'replayStart': l10n.scoreReplayStart,
    'replayFinal': l10n.scoreReplayFinal,
    'replayRound': l10n.scoreReplayRoundTemplate,
    'replayRestart': l10n.scoreReplayRestart,
    'replayPlay': l10n.scoreReplayPlay,
    'replayPause': l10n.scoreReplayPause,
    'suggestTitle': l10n.scoreSharePageSuggestTitle,
    'suggestHint': l10n.scoreSharePageSuggestHint,
    'suggestWho': l10n.scoreSharePageSuggestWho,
    'suggestPoints': l10n.scoreSharePageSuggestPoints,
    'suggestSend': l10n.scoreSharePageSuggestSend,
    'suggestSent': l10n.scoreSharePageSuggestSent,
    'suggestError': l10n.scoreSharePageSuggestError,
  };

  /// Avatar of every session player for the shared page: emoji as
  /// text, photo/icon bytes read from durable storage (served by
  /// the share server under the token, never as a path) and public
  /// icon URLs passed through. Oversized or unreadable photos fall
  /// back to the initial letter.
  Future<Map<String, ScoreShareAvatar>> _shareAvatars(
    ScoreSessionDetail detail,
  ) async {
    final registered = {
      for (final player in context.read<PlayerProvider>().players)
        player.id: player.avatar,
    };
    final storage = CoverStorageService();
    final avatars = <String, ScoreShareAvatar>{};
    for (final player in detail.players) {
      final value = registered[player.playerId]?.trim();
      if (value == null || value.isEmpty) continue;
      final isEmoji =
          value.characters.length <= 2 && !value.contains(RegExp(r'[/.:]'));
      if (isEmoji) {
        avatars[player.playerId] = ScoreShareAvatar(emoji: value);
        continue;
      }
      if (value.startsWith('http://') || value.startsWith('https://')) {
        avatars[player.playerId] = ScoreShareAvatar(remoteUrl: value);
        continue;
      }
      try {
        List<int>? bytes;
        String? contentType;
        if (value.startsWith('data:')) {
          final comma = value.indexOf(',');
          if (comma > 0) {
            contentType = value.substring(5, comma).split(';').first;
            bytes = base64Decode(value.substring(comma + 1));
          }
        } else if (CoverStorageService.isRelativeAvatarPath(value)) {
          bytes = await storage.readRelativeAvatar(value);
          contentType = value.toLowerCase().endsWith('.png')
              ? 'image/png'
              : value.toLowerCase().endsWith('.webp')
              ? 'image/webp'
              : value.toLowerCase().endsWith('.gif')
              ? 'image/gif'
              : 'image/jpeg';
        }
        // Picked avatars are already capped at 512px; anything far
        // larger is not a thumbnail and stays off the local page.
        if (bytes != null && bytes.isNotEmpty && bytes.length <= 1024 * 1024) {
          avatars[player.playerId] = ScoreShareAvatar(
            imageBytes: bytes,
            imageContentType: contentType,
          );
        }
      } catch (_) {
        // Unreadable avatar: the page shows the initial letter.
      }
    }
    return avatars;
  }

  void _onShareSuggestions(List<ScoreShareSuggestion> suggestions) {
    if (!mounted) return;
    setState(() => _pendingSuggestions = suggestions);
  }

  void _onShareGuests(List<ScoreGuest> guests) {
    _shareGuests.value = guests;
  }

  /// Co-editor round: this device is the source of truth. Apply
  /// only if it is still the shared, active match and the round is
  /// still the next one; otherwise the guest sees stale_round.
  /// Guests can never finish/abandon/undo — no such route exists.
  Future<ScoreGuestRoundResult> _onGuestRound(ScoreGuestRound round) async {
    final score = _trackedScoreProvider;
    final detail = score?.detail;
    if (score == null ||
        detail == null ||
        detail.session.id != _sharedSessionId ||
        detail.session.status != 'active') {
      return const ScoreGuestRoundResult.rejected('match_not_active');
    }
    if (round.roundNumber != detail.rounds.length + 1) {
      return const ScoreGuestRoundResult.rejected('stale_round');
    }
    await score.addRound(round.entries);
    return const ScoreGuestRoundResult.applied();
  }

  Future<void> _stopSharing() async {
    _sharedSessionId = null;
    _shareGuests.value = const [];
    _pendingSuggestions = const [];
    _approvedSuggestions.clear();
    try {
      await _shareServer.stop();
    } catch (_) {
      // Server already gone.
    }
    if (mounted && _shareUrl != null) {
      setState(() => _shareUrl = null);
    }
  }

  Future<void> _openLiveShare(
    AppLocalizations l10n,
    ScoreSessionDetail detail,
  ) async {
    if (_shareStarting) return;
    if (!ScoreShareServer.isSupported) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.qr_code_2),
          title: Text(l10n.scoreShareLive),
          content: Text(l10n.scoreShareUnsupported),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      );
      return;
    }
    setState(() => _shareStarting = true);
    String? url;
    try {
      final avatars = await _shareAvatars(detail);
      if (!mounted) return;
      final session = await _shareServer.start(
        detail: detail,
        labels: _shareLabels(l10n),
        avatars: avatars,
        onSuggestionsChanged: _onShareSuggestions,
        onGuestsChanged: _onShareGuests,
        onGuestRound: _onGuestRound,
      );
      if (!mounted) return;
      if (session == null) {
        throw const ScoreShareException('Live sharing unavailable');
      }
      url = session.url;
      setState(() {
        _shareUrl = url;
        _sharedSessionId = detail.session.id;
        _shareStarting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _shareStarting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.scoreShareError)));
      return;
    }
    if (!mounted) return;
    final stop = await showDialog<bool>(
      context: context,
      builder: (_) => ScoreLiveShareDialog(
        url: url!,
        guests: _shareGuests,
        onGuestRole: (guest, role) => _shareServer.setGuestRole(guest.id, role),
        onGuestRevoke: (guest) => _shareServer.revokeGuest(guest.id),
      ),
    );
    if (stop == true && mounted) {
      await _stopSharing();
    }
  }

  List<Game> _suggestedGames(List<Game> games) {
    if (games.isEmpty) return const [];
    final query = _gameQuery.text.trim().toLowerCase();
    if (query.isEmpty) {
      final played = games.where((g) => g.lastPlayed != null).toList()
        ..sort((a, b) {
          final byPlayed = b.lastPlayed!.compareTo(a.lastPlayed!);
          return byPlayed != 0 ? byPlayed : b.createdAt.compareTo(a.createdAt);
        });
      final result = played.take(5).toList();
      for (final game in games) {
        if (result.length >= 5) break;
        if (!result.any((g) => g.id == game.id)) result.add(game);
      }
      return result;
    }
    final matches =
        games.where((g) => g.title.toLowerCase().contains(query)).toList()
          ..sort((a, b) {
            final aStarts = a.title.toLowerCase().startsWith(query);
            final bStarts = b.title.toLowerCase().startsWith(query);
            if (aStarts != bStarts) return aStarts ? -1 : 1;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
    return matches.take(5).toList();
  }

  void _selectGame(Game game) {
    setState(() {
      _selectedGameId = game.id;
      _selectedGameSlug = game.catalogSlug;
      _gameQuery.text = game.title;
      _configTouched = false;
      _lastConfigApplied = false;
      _gamePresetApplied = false;
    });
    _applyLastConfig(
      context.read<ScoreProvider>(),
      gameId: game.id,
      title: game.title,
      slug: game.catalogSlug,
    );
  }

  void _suggestGame(List<Game> games) {
    if (games.isEmpty) return;
    final candidates = games.length > 1
        ? games.where((g) => g.id != _selectedGameId).toList()
        : games;
    final pool = candidates.isEmpty ? games : candidates;
    _selectGame(pool[_random.nextInt(pool.length)]);
  }

  Future<void> _addPlayerFromField() async {
    final name = _newPlayer.text.trim();
    if (name.isEmpty) return;
    final provider = context.read<PlayerProvider>();
    final before = provider.players.map((p) => p.id).toSet();
    try {
      await provider.addPlayer(name);
    } catch (_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
      return;
    }
    if (!mounted) return;
    Player? created;
    for (final player in provider.players) {
      if (!before.contains(player.id) && player.name == name) {
        created = player;
        break;
      }
    }
    setState(() {
      _newPlayer.clear();
      if (created != null && !_order.contains(created.id)) {
        _order.add(created.id);
      }
    });
  }

  Future<void> _startMatch(
    AppLocalizations l10n,
    ScoreProvider score,
    List<Player> players,
  ) async {
    final chosen = _chosenPlayers(players);
    if (chosen.length < 2) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.scoreMinPlayers)));
      return;
    }
    final personalized = _customScoringSelected;
    final effectiveMode = personalized
        ? (_validTarget != null ? ScoreMode.target : ScoreMode.free)
        : _mode;
    int? target;
    if (effectiveMode == ScoreMode.target) {
      target = int.tryParse(_target.text.trim());
      if (target == null || target <= 0) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.scoreInvalidTarget)));
        return;
      }
    }
    final title = _gameQuery.text.trim();
    var gameId = _selectedGameId;
    if (gameId == null && title.isNotEmpty) {
      final allGames =
          _maybeGameProvider(context, listen: false)?.allGames ?? const [];
      final needle = title.toLowerCase();
      for (final game in allGames) {
        if (game.title.trim().toLowerCase() == needle) {
          gameId = game.id;
          break;
        }
      }
    }
    final groups = <String, int>{};
    if (_groupsEnabled) {
      for (final player in chosen) {
        final group = _playerGroups[player.id];
        if (group != null && group >= 1 && group <= _groupCount) {
          groups[player.id] = group;
        }
      }
    }
    setState(() => _creating = true);
    try {
      await score.create(
        title: title.isEmpty ? l10n.scoreDefaultGameTitle : title,
        players: chosen,
        mode: effectiveMode,
        target: target,
        gameId: gameId,
        scoringRule: _rule,
        customCategories: _rule == ScoreRule.custom
            ? List.unmodifiable(_customCategories)
            : const [],
        cardInputMode: _rule == ScoreRule.cards
            ? _cardInputMode
            : CardInputMode.inputOnly,
        playerGroups: groups,
        trackTime: _timerMode != MatchTimerMode.none,
        timerMode: _timerMode,
        turnSeconds: _turnSeconds,
        judgeName: _judge.text.trim().isEmpty ? null : _judge.text.trim(),
      );
      if (!mounted) return;
      _judge.clear();
      setState(() {
        _creating = false;
        _showAnalysis = false;
        _timerMode = MatchTimerMode.total;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  /// Every score stage has a way out: back to the Placar home
  /// (an active match stays saved and resumable) or straight to
  /// the collection list. Nothing traps the user in the flow.
  void _backToScoreHome(ScoreProvider score) {
    score.clearDetail();
    setState(() {
      _wizardOpen = false;
      _step = 0;
      _showAnalysis = false;
    });
  }

  void _backToCollection(ScoreProvider score) {
    score.clearDetail();
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final score = context.watch<ScoreProvider>();
    final detail = score.detail;
    final inFlow = detail != null || _wizardOpen;
    return PopScope(
      // System back returns to the Placar home first instead of
      // leaving the app mid-match/mid-wizard.
      canPop: widget.readOnly || !inFlow,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && inFlow) _backToScoreHome(score);
      },
      child: Scaffold(
        bottomNavigationBar: widget.asTab
            ? const BottomTabBar(activeRoute: '/score')
            : null,
        appBar: AppBar(
          leading: inFlow && !widget.readOnly
              ? IconButton(
                  key: const ValueKey('score-back-home'),
                  tooltip: l10n.backToScoreHome,
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => _backToScoreHome(score),
                )
              : null,
          title: widget.asTab && detail == null && !_wizardOpen
              ? const SizedBox.shrink()
              : Text(l10n.scoreKeeper),
          actions: [
            if (inFlow && !widget.readOnly)
              IconButton(
                key: const ValueKey('score-back-collection'),
                tooltip: l10n.backToCollection,
                icon: const Icon(Icons.grid_view_rounded),
                onPressed: () => _backToCollection(score),
              ),
            if (detail == null && !widget.readOnly)
              IconButton(
                key: const ValueKey('score-join-open'),
                tooltip: l10n.scoreJoinTitle,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ScoreGuestScreen()),
                ),
                icon: const Icon(Icons.group_add_outlined),
              ),
            if (detail != null && !widget.readOnly)
              IconButton(
                key: const ValueKey('score-share-live'),
                tooltip: l10n.scoreShareLive,
                onPressed: _shareStarting
                    ? null
                    : () => _openLiveShare(l10n, detail),
                icon: _shareStarting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.wifi_tethering,
                        color: _shareUrl == null
                            ? null
                            : Theme.of(context).colorScheme.primary,
                      ),
              ),
            if (!widget.readOnly)
              IconButton(
                key: const ValueKey('score-help-button'),
                tooltip: l10n.scoreHelpTooltip,
                onPressed: () => _showScoreHelpDialog(context, l10n),
                icon: const Icon(Icons.help_outline_rounded),
              ),
          ],
        ),
        body: PaperBackground(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: detail == null
                    ? _newSession(context, score, l10n)
                    : _board(context, l10n, score, detail),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// New-match wizard: 1) who plays, 2) game + how you win,
  /// 3) review the table order and start. Going back never loses
  /// what was already picked; an active match still resumes from a
  /// card above step 1.
  Widget _newSession(
    BuildContext context,
    ScoreProvider score,
    AppLocalizations l10n,
  ) {
    final players = context.watch<PlayerProvider>().players;
    final theme = Theme.of(context);
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;
    final chosen = _chosenPlayers(players);
    final wizardSteps = _wizardSteps;
    final visibleStep = _step;
    final stepPosition = wizardSteps
        .indexOf(visibleStep)
        .clamp(0, wizardSteps.length - 1);
    final totalSteps = wizardSteps.length;
    final title = switch (visibleStep) {
      0 => l10n.wizardWhoPlays,
      1 => l10n.wizardGameMode,
      2 => l10n.scoreCustomStepTitle,
      _ => l10n.wizardReview,
    };
    final canContinue = switch (visibleStep) {
      0 => chosen.length >= 2,
      1 =>
        _customScoringSelected ||
            _mode == ScoreMode.free ||
            _validTarget != null,
      2 =>
        _validTarget != null &&
            (!_savePreset || _presetName.text.trim().isNotEmpty) &&
            switch (_rule) {
              ScoreRule.standard ||
              ScoreRule.lowest ||
              ScoreRule.cards ||
              ScoreRule.catan => true,
              ScoreRule.custom =>
                _selectedPresetSlug != null || _customCategories.isNotEmpty,
            },
      _ =>
        chosen.length >= 2 &&
            !_creating &&
            (!_groupsEnabled || _groupsAreValid(chosen)) &&
            (_rule != ScoreRule.custom || _customCategories.isNotEmpty),
    };
    final isLastStep = visibleStep == 3;

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _wizardScroll,
            padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 16),
            children: [
              if (widget.asTab && _step == 0 && !_wizardOpen)
                ..._scoreHome(context, l10n, score),
              if (!(widget.asTab && _step == 0 && !_wizardOpen)) ...[
                if (_step == 0 && !_wizardOpen)
                  for (final detail in score.activeDetails) ...[
                    _activeMatchCard(context, l10n, score, detail),
                    const SizedBox(height: 16),
                  ],
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: theme.textTheme.headlineMedium),
                    ),
                    Text(
                      l10n.wizardStep(stepPosition + 1, totalSteps),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (stepPosition + 1) / totalSteps,
                  borderRadius: BorderRadius.circular(9999),
                ),
                const SizedBox(height: 20),
                if (visibleStep == 0)
                  ..._wizardPeopleStep(context, l10n, players, chosen)
                else if (visibleStep == 1)
                  ..._wizardGameStep(context, l10n)
                else if (visibleStep == 2)
                  ..._wizardCustomStep(context, l10n)
                else
                  ..._wizardReviewStep(context, l10n, chosen),
              ],
            ],
          ),
        ),
        if (!widget.asTab || _wizardOpen)
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 16),
            child: Row(
              children: [
                if (_step > 0 || widget.asTab) ...[
                  OutlinedButton(
                    onPressed: _creating
                        ? null
                        : () {
                            setState(() {
                              if (_step == 3 && _customScoringSelected) {
                                _step = 2;
                              } else if (_step > 1) {
                                _step = 1;
                              } else if (_step == 1) {
                                _step = 0;
                              } else {
                                _wizardOpen = false;
                              }
                            });
                            _scrollWizardToTop();
                          },
                    child: Text(l10n.wizardBack),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('score-wizard-next'),
                    onPressed: !canContinue
                        ? null
                        : isLastStep
                        ? () => _startMatch(l10n, score, players)
                        : () => _advanceWizard(score, l10n),
                    child: _creating && isLastStep
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            isLastStep ? l10n.scoreStart : l10n.wizardContinue,
                          ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Placar home in the reference mockup pattern: big title and
  /// subtitle, the in-progress match card with live standings,
  /// Nova partida, and Últimas partidas. Joining a shared match
  /// stays as a discreet secondary action under Nova partida.
  List<Widget> _scoreHome(
    BuildContext context,
    AppLocalizations l10n,
    ScoreProvider score,
  ) {
    final theme = Theme.of(context);
    return [
      Text(
        l10n.scoreKeeper,
        style: theme.textTheme.displaySmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        l10n.scoreHomeSubtitle,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 20),
      for (final detail in score.activeDetails) ...[
        _activeMatchCard(context, l10n, score, detail),
        const SizedBox(height: 16),
      ],
      FilledButton.icon(
        key: const ValueKey('score-tab-new-match'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: () => setState(() => _wizardOpen = true),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.scoreNewMatch),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        key: const ValueKey('score-tab-schedule'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ScheduledMatchesScreen()),
        ),
        icon: const Icon(Icons.event_outlined),
        label: Text(l10n.scheduleNew),
      ),
      Align(
        alignment: Alignment.center,
        child: TextButton.icon(
          key: const ValueKey('score-tab-join'),
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ScoreGuestScreen())),
          icon: const Icon(Icons.group_add_outlined, size: 18),
          label: Text(l10n.scoreJoinTitle),
        ),
      ),
      if (score.activeDetails.isEmpty &&
          score.pastHistory.isEmpty &&
          score.allSessions.isEmpty) ...[
        const SizedBox(height: 12),
        _scoreEmptyState(context, l10n),
      ],
      if (score.pastHistory.isNotEmpty) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.scoreLatestMatches,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              key: const ValueKey('score-tab-history'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ScoreHistoryScreen()),
              ),
              child: Text(l10n.scoreSeeAllF),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final detail in score.pastHistory.take(3))
          ScoreMatchTile(
            detail: detail,
            compact: true,
            onTap: () async {
              await score.open(detail.session.id);
              if (!context.mounted) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ScoreScreen(readOnly: true),
                ),
              );
              score.clearDetail();
            },
          ),
      ],
    ];
  }

  /// Tutorial steps shared by the first-run empty state and the
  /// help button next to the app bar actions.
  List<(IconData, String)> _scoreHowSteps(AppLocalizations l10n) => [
    (Icons.casino_outlined, l10n.scoreHow1),
    (Icons.edit_note_outlined, l10n.scoreHow2),
    (Icons.workspace_premium_outlined, l10n.scoreHow3),
  ];

  Future<void> _showScoreHelpDialog(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final steps = _scoreHowSteps(l10n);
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('score-help-dialog'),
        icon: Icon(
          Icons.emoji_events_outlined,
          size: 44,
          color: Theme.of(dialogContext).colorScheme.tertiary,
        ),
        title: Text(l10n.scoreEmptyTitle, textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.scoreEmptyBody,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.scoreHowTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: theme.colorScheme.primaryContainer,
                        child: Text(
                          '${i + 1}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(steps[i].$1, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          steps[i].$2,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              MaterialLocalizations.of(dialogContext).closeButtonTooltip,
            ),
          ),
        ],
      ),
    );
  }

  /// No active match: a warm empty state in the mockup pattern so
  /// the tab never reads as a blank page — illustration, how the
  /// score keeper works in three steps, and shortcuts to People,
  /// Collection and the Randomizer.
  Widget _scoreEmptyState(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final steps = _scoreHowSteps(l10n);
    Widget shortcut(Key key, IconData icon, String label, VoidCallback onTap) {
      return Expanded(
        child: OutlinedButton(
          key: key,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          ),
          onPressed: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      key: const ValueKey('score-empty-state'),
      margin: EdgeInsets.zero,
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  size: 44,
                  color: theme.colorScheme.tertiary,
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.casino_outlined,
                  size: 56,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.groups_outlined,
                  size: 44,
                  color: theme.colorScheme.secondary,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.scoreEmptyTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.scoreEmptyBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.scoreHowTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(steps[i].$1, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        steps[i].$2,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                shortcut(
                  const ValueKey('score-empty-people'),
                  Icons.people_outline,
                  l10n.people,
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PeopleScreen(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                shortcut(
                  const ValueKey('score-empty-collection'),
                  Icons.collections_bookmark_outlined,
                  l10n.tabCollection,
                  () => context.go('/'),
                ),
                const SizedBox(width: 10),
                shortcut(
                  const ValueKey('score-empty-randomizer'),
                  Icons.casino_outlined,
                  l10n.tabRandomizer,
                  () => context.go('/randomizer'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// In-progress match card: cover left, name, "Em andamento" seal,
  /// round/target, players and how long ago; below, the standings
  /// with avatar, leader crown and points pill. Tapping resumes.
  Widget _activeMatchCard(
    BuildContext context,
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) {
    final theme = Theme.of(context);
    final session = detail.session;
    final game = scoreLinkedGame(context, session);
    final totals = ScoreEngine.totals(detail);
    final standings = ScoreEngine.standings(detail);
    final activeStandings = standings
        .where((player) => player.withdrawnRound == null)
        .toList();
    final leaderId = detail.rounds.isEmpty || activeStandings.isEmpty
        ? null
        : activeStandings.first.playerId;
    final elapsed = _matchElapsed(session);
    final round = detail.rounds.length + 1;
    final roundLabel = session.totalRounds != null
        ? l10n.scoreRoundOf(round, session.totalRounds!)
        : '${l10n.scoreRound(round)}'
              '${session.targetScore == null ? '' : ' · ${l10n.scoreTarget} ${session.targetScore}'}';
    return Card(
      key: ValueKey('score-resume-card-${session.id}'),
      margin: EdgeInsets.zero,
      child: InkWell(
        key: ValueKey('score-resume-action-${session.id}'),
        onTap: () => score.open(session.id),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: AdaptiveImage(
                        localPath: game?.imagePath,
                        title: session.gameTitle,
                        catalogSlug: game?.catalogSlug,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.gameTitle,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.secondary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  l10n.scoreInProgress,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color:
                                        theme.colorScheme.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(roundLabel, style: theme.textTheme.bodyMedium),
                        Row(
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                l10n.scorePlayersCount(detail.players.length),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.schedule_outlined,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                elapsed == null
                                    ? l10n.scoreAgo(session.startedAt)
                                    : '${l10n.scoreAgo(session.startedAt)}'
                                          ' · ${formatMatchDuration(elapsed)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              if (standings.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                for (final player in standings)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        _sessionAvatar(context, player, radius: 19),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  player.playerName,
                                  style: theme.textTheme.titleMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (player.withdrawnRound != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.errorContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    l10n.scoreWithdrew,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onErrorContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ] else if (player.playerId == leaderId) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 20,
                                  color: theme.colorScheme.tertiary,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Container(
                          constraints: const BoxConstraints(minWidth: 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: player.playerId == leaderId
                                ? theme.colorScheme.tertiaryContainer
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${totals[player.playerId] ?? 0}',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  int? get _validTarget {
    final target = int.tryParse(_target.text.trim());
    return (target == null || target <= 0) ? null : target;
  }

  /// Selected people in table (seat) order, skipping anyone removed
  /// from the roster while the wizard was open.
  List<Player> _chosenPlayers(List<Player> players) {
    final byId = {for (final player in players) player.id: player};
    return [
      for (final id in _order)
        if (byId[id] != null) byId[id]!,
    ];
  }

  void _scrollWizardToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_wizardScroll.hasClients) _wizardScroll.jumpTo(0);
    });
  }

  Future<void> _advanceWizard(
    ScoreProvider score,
    AppLocalizations l10n,
  ) async {
    if (_step == 0) {
      setState(() => _step = 1);
      _scrollWizardToTop();
      if (!_configTouched) {
        // Free-form title typed in a previous visit to step 2 (or a
        // game picked from its detail page) may match a past match:
        // bring its setup along.
        _applyLastConfig(
          score,
          gameId: _selectedGameId,
          title: _gameQuery.text,
          slug: _selectedGameSlug,
        );
      }
      return;
    }
    if (_step == 1) {
      final chosen = _chosenPlayers(context.read<PlayerProvider>().players);
      _syncGroupAssignments(chosen);
      if (_customScoringSelected && _presetName.text.trim().isEmpty) {
        _presetName.text = _gameQuery.text.trim();
      }
      setState(() => _step = _customScoringSelected ? 2 : 3);
      _scrollWizardToTop();
      return;
    }
    if (_step == 2) {
      if (_savePreset &&
          (_rule == ScoreRule.custom || _rule == ScoreRule.cards)) {
        unawaited(_saveCustomPreset(score, l10n));
      }
      setState(() => _step = 3);
      _scrollWizardToTop();
    }
  }

  String _slugifyPresetName(String value) {
    final normalized = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return normalized.isEmpty ? 'preset' : normalized;
  }

  Future<void> _saveCustomPreset(
    ScoreProvider score,
    AppLocalizations l10n,
  ) async {
    final name = _presetName.text.trim();
    if (name.isEmpty) return;
    final isCards = _rule == ScoreRule.cards;
    final categories = [
      if (!isCards)
        for (final category in _customCategories)
          PresetCategory(
            id: category.id,
            points: category.points,
            label: LocalizedText.fromJson(category.label ?? category.id),
          ),
    ];
    final linkedTitle = _gameQuery.text.trim();
    final preset = ScoringPreset(
      slug: 'user-${_slugifyPresetName(name)}',
      name: LocalizedText({'en': name, 'ptbr': name, 'es': name}),
      description: LocalizedText({
        'en': isCards
            ? 'Saved card scoring preset'
            : 'Saved custom scoring preset',
        'ptbr': isCards
            ? 'Preset de cartas salvo'
            : 'Preset de pontuação salvo',
        'es': isCards
            ? 'Preset de cartas guardado'
            : 'Preset de puntuación guardado',
      }),
      rule: isCards ? ScoreRule.cards : ScoreRule.custom,
      target: _validTarget,
      categories: List.unmodifiable(categories),
      cardInputMode: isCards ? _cardInputMode : CardInputMode.inputOnly,
      icon: _presetIconKey,
      gameSlug: _selectedGameSlug,
      gameTitle: linkedTitle.isEmpty ? null : linkedTitle,
      builtIn: false,
    );
    try {
      await score.saveCustomPreset(preset);
      await _loadScoringPresets();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  /// Setup for the selected game: the last setup used for it wins
  /// (learned preset); otherwise the catalog's scoring preset (e.g.
  /// Catan categories, Flip 7 card sum) pre-selects rule and target.
  void _applyLastConfig(
    ScoreProvider score, {
    String? gameId,
    String? title,
    String? slug,
  }) {
    final catalogGame = _catalogLoaded
        ? _catalog.findGame(
            slug: slug ?? _selectedGameSlug,
            title: title ?? _gameQuery.text,
          )
        : null;
    final fallback = catalogGame == null
        ? ScoreRules.fallbackPresetFor(
            slug: slug ?? _selectedGameSlug,
            title: title ?? _gameQuery.text,
          )
        : null;
    final presetRule = catalogGame?.scoringRule ?? fallback?.rule;
    final presetTarget = catalogGame?.scoringTarget ?? fallback?.target;
    final last = score.lastConfigFor(gameId: gameId, title: title);
    if (last != null) {
      setState(() {
        _mode = last.mode == ScoreMode.target
            ? ScoreMode.target
            : ScoreMode.free;
        if (last.targetScore != null) _target.text = '${last.targetScore}';
        _rule = last.scoringRule;
        _customCategories = List.of(last.customCategories);
        _selectedPresetSlug = null;
        _customScoringSelected = last.scoringRule != ScoreRule.standard;
        _cardInputMode = last.cardInputMode;
        _savePreset = false;
        _lastConfigApplied = true;
        _gamePresetApplied = false;
      });
      return;
    }
    if (presetRule == null && presetTarget == null) {
      // No learned config and no preset: keep whatever the user
      // already chose instead of resetting mode/target/rule when
      // navigating back and forth in the wizard.
      setState(() {
        _lastConfigApplied = false;
        _gamePresetApplied = false;
      });
      return;
    }
    setState(() {
      _mode = ScoreMode.target;
      if (presetTarget != null) _target.text = '$presetTarget';
      _rule = presetRule ?? ScoreRule.standard;
      _selectedPresetSlug = null;
      _customScoringSelected = _rule != ScoreRule.standard;
      final matchingPreset = _presets
          .where((preset) => preset.rule == _rule)
          .firstOrNull;
      _cardInputMode = _rule == ScoreRule.cards
          ? matchingPreset?.cardInputMode ?? CardInputMode.inputOnly
          : CardInputMode.inputOnly;
      if (_rule == ScoreRule.catan) {
        _customCategories = _localizedCategories(
          ScoreRules.catan.categories,
          AppLocalizations.of(context),
        );
      } else if (_rule != ScoreRule.custom) {
        _customCategories = [];
      }
      _savePreset = false;
      _lastConfigApplied = false;
      _gamePresetApplied =
          presetRule != null && presetRule != ScoreRule.standard;
    });
  }

  List<Widget> _wizardPeopleStep(
    BuildContext context,
    AppLocalizations l10n,
    List<Player> players,
    List<Player> chosen,
  ) {
    final theme = Theme.of(context);
    return [
      if (_selectedGameId != null && _gameQuery.text.trim().isNotEmpty) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            avatar: Icon(
              Icons.casino_outlined,
              size: 18,
              color: theme.colorScheme.secondary,
            ),
            label: Text(_gameQuery.text.trim()),
          ),
        ),
        const SizedBox(height: 16),
      ],
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _newPlayer,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addPlayerFromField(),
              decoration: InputDecoration(
                labelText: l10n.addPerson,
                prefixIcon: const Icon(Icons.person_add_outlined),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const ValueKey('score-add-person-button'),
            icon: const Icon(Icons.add, color: Colors.white),
            tooltip: l10n.addPerson,
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              fixedSize: const Size(48, 48),
            ),
            onPressed: _addPlayerFromField,
          ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.selectedCount(chosen.length),
              style: theme.textTheme.titleSmall,
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PeopleScreen()),
              );
              if (!mounted) return;
              _pruneOrder();
            },
            icon: const Icon(Icons.people_outline, size: 18),
            label: Text(l10n.people),
          ),
        ],
      ),
      if (chosen.length < 2) ...[
        const SizedBox(height: 4),
        Text(
          l10n.scoreMinPlayers,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (players.isEmpty)
        Text(
          l10n.noPlayersYet,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
      else
        for (final player in players) _wizardPersonTile(context, l10n, player),
    ];
  }

  Widget _wizardPersonTile(
    BuildContext context,
    AppLocalizations l10n,
    Player player,
  ) {
    final theme = Theme.of(context);
    final selected = _order.contains(player.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: selected ? theme.colorScheme.secondaryContainer : null,
      child: ListTile(
        leading: PersonAvatar(name: player.name, avatar: player.avatar),
        title: Row(
          children: [
            Flexible(
              child: Text(
                player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (player.isOwner) ...[
              const SizedBox(width: 8),
              _wizardYouBadge(context, l10n),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected
                  ? theme.colorScheme.secondary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            IconButton(
              icon: const Icon(Icons.more_vert),
              tooltip: l10n.personOptions,
              onPressed: () => _personActions(player),
            ),
          ],
        ),
        onTap: () => setState(() {
          if (selected) {
            _order.remove(player.id);
          } else {
            _order.add(player.id);
          }
        }),
        // The original bug: a registered person could not be
        // removed from here. Long press (or ⋮) now offers edit,
        // profile and removal with the history preserved.
        onLongPress: () => _personActions(player),
      ),
    );
  }

  Widget _wizardYouBadge(BuildContext context, AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        l10n.youBadge,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSecondaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Future<void> _personActions(Player player) async {
    await showPersonActions(context, player);
    if (!mounted) return;
    _pruneOrder();
  }

  void _pruneOrder() {
    final ids = context.read<PlayerProvider>().players.map((p) => p.id).toSet();
    setState(() => _order.removeWhere((id) => !ids.contains(id)));
  }

  bool _groupsAreValid(List<Player> chosen) {
    if (!_groupsEnabled) return true;
    if (chosen.length < 2 || _groupCount < 2) return false;
    final used = <int>{};
    for (final player in chosen) {
      final group = _playerGroups[player.id];
      if (group != null && group >= 1 && group <= _groupCount) used.add(group);
    }
    return used.length >= 2;
  }

  void _syncGroupAssignments(List<Player> chosen) {
    if (!_groupsEnabled) return;
    if (_groupCount < 2) _groupCount = 2;
    final ids = chosen.map((player) => player.id).toSet();
    _playerGroups.removeWhere((id, _) => !ids.contains(id));
    for (final player in chosen) {
      final current = _playerGroups[player.id];
      if (current != null && current >= 1 && current <= _groupCount) continue;
      var bestGroup = 1;
      var bestCount = 1 << 30;
      for (var group = 1; group <= _groupCount; group++) {
        final count = _playerGroups.values.where((g) => g == group).length;
        if (count < bestCount) {
          bestCount = count;
          bestGroup = group;
        }
      }
      _playerGroups[player.id] = bestGroup;
    }
  }

  void _toggleGroups(bool enabled, List<Player> chosen) {
    setState(() {
      _groupsEnabled = enabled;
      _playerGroups.clear();
      if (!enabled) {
        _groupCount = 0;
        return;
      }
      _groupCount = 2;
      final split = (chosen.length + 1) ~/ 2;
      for (var i = 0; i < chosen.length; i++) {
        _playerGroups[chosen[i].id] = i < split ? 1 : 2;
      }
    });
  }

  void _addGroup() {
    setState(() => _groupCount++);
  }

  void _removeGroup() {
    setState(() {
      if (_groupCount <= 2) return;
      final removed = _groupCount;
      _groupCount--;
      _playerGroups.updateAll(
        (_, group) => group == removed ? _groupCount : group,
      );
    });
  }

  String _nextCustomCategoryId() {
    final used = _customCategories.map((category) => category.id).toSet();
    var i = 1;
    while (used.contains('c$i')) {
      i++;
    }
    return 'c$i';
  }

  Future<void> _openCustomCategoryDialog({int? index}) async {
    final initial = index == null ? null : _customCategories[index];
    final result = await showDialog<({String label, int points})>(
      context: context,
      builder: (_) => _ScoreCategoryDialog(initial: initial),
    );
    if (result == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _convertToCustom(l10n);
      if (index == null) {
        _customCategories = [
          ..._customCategories,
          ScoreCategory(
            _nextCustomCategoryId(),
            result.points,
            label: result.label,
          ),
        ];
      } else {
        final updated = [..._customCategories];
        updated[index] = ScoreCategory(
          updated[index].id,
          result.points,
          label: result.label,
        );
        _customCategories = updated;
      }
    });
  }

  void _deleteCustomCategory(int index) {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _convertToCustom(l10n);
      final updated = [..._customCategories]..removeAt(index);
      _customCategories = updated;
    });
  }

  String _presetKey(String slug) => switch (slug) {
    'catan' => 'score-rule-catan',
    'flip-7' => 'score-rule-cards',
    'ticket-to-ride' => 'score-template-ticket',
    'carcassonne' => 'score-template-carcassonne',
    _ => 'score-preset-$slug',
  };

  IconData _presetIcon(ScoringPreset preset) {
    final chosen = _presetIconKeys[preset.icon];
    if (chosen != null) return chosen;
    return switch (preset.slug) {
      'ticket-to-ride' => Icons.train_outlined,
      'carcassonne' => Icons.castle_outlined,
      'catan' => Icons.house_outlined,
      'flip-7' => Icons.style_outlined,
      _ => Icons.tune_outlined,
    };
  }

  List<ScoringPreset> _filteredPresets(String languageCode) {
    final query = _presetSearch.text.trim().toLowerCase();
    if (query.isEmpty) return _presets;
    return [
      for (final preset in _presets)
        if (preset.slug.toLowerCase().contains(query) ||
            preset.nameFor(languageCode).toLowerCase().contains(query) ||
            preset.descriptionFor(languageCode).toLowerCase().contains(query) ||
            (preset.gameTitle ?? '').toLowerCase().contains(query) ||
            (preset.gameSlug ?? '').toLowerCase().contains(query))
          preset,
    ];
  }

  Future<void> _choosePresetIcon(AppLocalizations l10n) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final scheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          key: const ValueKey('score-preset-icon-dialog'),
          title: Text(l10n.scorePresetIconTitle),
          content: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in _presetIconKeys.entries)
                IconButton(
                  key: ValueKey('score-preset-icon-${entry.key}'),
                  tooltip: entry.key,
                  onPressed: () => Navigator.of(dialogContext).pop(entry.key),
                  style: IconButton.styleFrom(
                    backgroundColor: entry.key == _presetIconKey
                        ? scheme.primaryContainer
                        : null,
                    foregroundColor: entry.key == _presetIconKey
                        ? scheme.onPrimaryContainer
                        : null,
                  ),
                  icon: Icon(entry.value),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
          ],
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _presetIconKey = picked);
    }
  }

  List<Widget> _wizardCustomStep(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final presets = _presets;
    final filtered = _filteredPresets(lang);
    final showsCategories =
        _rule == ScoreRule.custom || _rule == ScoreRule.catan;
    return [
      Text(
        l10n.scoreCustomStepSubtitle,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 14),
      TextField(
        key: const ValueKey('score-max-points-field'),
        controller: _target,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => setState(() => _configTouched = true),
        decoration: InputDecoration(
          labelText: l10n.scoreMaxPoints,
          prefixIcon: const Icon(Icons.flag_outlined),
          errorText: _validTarget == null ? l10n.scoreInvalidTarget : null,
        ),
      ),
      const SizedBox(height: 16),
      Text(l10n.scoreBaseScoringTitle, style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            key: const ValueKey('score-rule-standard'),
            label: Text(l10n.scoreRuleLabel('standard')),
            selected:
                _rule == ScoreRule.standard && _selectedPresetSlug == null,
            onSelected: (_) => _selectRuleOption(ScoreRule.standard, l10n),
          ),
          ChoiceChip(
            key: const ValueKey('score-rule-lowest'),
            label: Text(l10n.scoreRuleLabel('lowest')),
            selected: _rule == ScoreRule.lowest && _selectedPresetSlug == null,
            onSelected: (_) => _selectRuleOption(ScoreRule.lowest, l10n),
          ),
          ChoiceChip(
            key: const ValueKey('score-rule-custom'),
            label: Text(l10n.scoreRuleLabel('custom')),
            selected: _rule == ScoreRule.custom && _selectedPresetSlug == null,
            onSelected: (_) => _selectRuleOption(ScoreRule.custom, l10n),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.scorePresetsTitle,
              style: theme.textTheme.titleSmall,
            ),
          ),
          if (presets.length > 4)
            Text(
              l10n.scorePresetCount(filtered.length, presets.length),
              key: const ValueKey('score-preset-count'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      if (_presets.length > 4) ...[
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('score-preset-search'),
          controller: _presetSearch,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: l10n.scorePresetSearch,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _presetSearch.text.isEmpty
                ? null
                : IconButton(
                    key: const ValueKey('score-preset-search-clear'),
                    tooltip: l10n.clear,
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(_presetSearch.clear),
                  ),
          ),
        ),
      ],
      const SizedBox(height: 8),
      if (filtered.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            l10n.scorePresetNone,
            key: const ValueKey('score-preset-none'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        )
      else
        SizedBox(
          height: min(filtered.length * 72.0, 300.0),
          child: ListView.builder(
            key: const ValueKey('score-preset-list'),
            primary: false,
            itemExtent: 72,
            padding: EdgeInsets.zero,
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final preset = filtered[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  key: ValueKey(_presetKey(preset.slug)),
                  margin: EdgeInsets.zero,
                  color: _isPresetSelected(preset)
                      ? theme.colorScheme.secondaryContainer
                      : null,
                  child: ListTile(
                    dense: true,
                    selected: _isPresetSelected(preset),
                    leading: Icon(
                      _presetIcon(preset),
                      color: _isPresetSelected(preset)
                          ? theme.colorScheme.onSecondaryContainer
                          : theme.colorScheme.primary,
                    ),
                    title: Text(
                      preset.nameFor(lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: preset.description.isEmpty
                        ? null
                        : Text(
                            preset.descriptionFor(lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                    trailing: Icon(
                      _isPresetSelected(preset)
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: _isPresetSelected(preset)
                          ? theme.colorScheme.secondary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () => _selectPreset(preset, l10n),
                  ),
                ),
              );
            },
          ),
        ),
      const SizedBox(height: 6),
      Text(
        _selectedPreset != null && !_selectedPreset!.description.isEmpty
            ? _selectedPreset!.descriptionFor(lang)
            : l10n.scoreRuleDesc(_rule.value),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      if (_rule == ScoreRule.cards) ...[
        const SizedBox(height: 16),
        Text(l10n.scoreCardEntryModeTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const ValueKey('score-card-entry-cards-only'),
              label: Text(l10n.scoreCardEntryCardsOnly),
              selected: _cardInputMode == CardInputMode.cardsOnly,
              onSelected: (_) => setState(() {
                _cardInputMode = CardInputMode.cardsOnly;
                _configTouched = true;
              }),
            ),
            ChoiceChip(
              key: const ValueKey('score-card-entry-cards-input'),
              label: Text(l10n.scoreCardEntryCardsInput),
              selected: _cardInputMode == CardInputMode.cardsAndInput,
              onSelected: (_) => setState(() {
                _cardInputMode = CardInputMode.cardsAndInput;
                _configTouched = true;
              }),
            ),
            ChoiceChip(
              key: const ValueKey('score-card-entry-input'),
              label: Text(l10n.scoreCardEntryInputOnly),
              selected: _cardInputMode == CardInputMode.inputOnly,
              onSelected: (_) => setState(() {
                _cardInputMode = CardInputMode.inputOnly;
                _configTouched = true;
              }),
            ),
          ],
        ),
      ],
      if (showsCategories) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.scoreCustomCategories, style: theme.textTheme.titleSmall),
            TextButton.icon(
              key: const ValueKey('score-custom-add'),
              onPressed: _openCustomCategoryDialog,
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.scoreCustomAdd),
            ),
          ],
        ),
        if (_customCategories.isEmpty) ...[
          const SizedBox(height: 4),
          Text(
            l10n.scoreCustomEmpty,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.scoreCustomRequired,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ] else
          for (var i = 0; i < _customCategories.length; i++)
            Card(
              key: ValueKey('score-custom-item-$i'),
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text(
                  _customCategories[i].label ?? _customCategories[i].id,
                ),
                subtitle: Text(
                  l10n.scoreCustomUnitPoints(_customCategories[i].points),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('score-custom-edit-$i'),
                      tooltip: l10n.scoreCustomEdit,
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => _openCustomCategoryDialog(index: i),
                    ),
                    IconButton(
                      key: ValueKey('score-custom-delete-$i'),
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () => _deleteCustomCategory(i),
                    ),
                  ],
                ),
              ),
            ),
      ],
      if (_rule == ScoreRule.custom || _rule == ScoreRule.cards) ...[
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                key: const ValueKey('score-save-preset-switch'),
                secondary: const Icon(Icons.bookmark_add_outlined),
                title: Text(l10n.scoreSavePreset),
                value: _savePreset,
                onChanged: (value) => setState(() {
                  _savePreset = value;
                  if (value && _presetName.text.trim().isEmpty) {
                    _presetName.text = _gameQuery.text.trim();
                  }
                  if (value) {
                    _presetIconKey =
                        _selectedPreset?.icon ??
                        (_rule == ScoreRule.cards ? 'cards' : 'dice');
                  }
                }),
              ),
              if (_savePreset)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('score-preset-name'),
                          controller: _presetName,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: l10n.scorePresetName,
                            errorText: _presetName.text.trim().isEmpty
                                ? l10n.scorePresetNameRequired
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        key: const ValueKey('score-preset-icon'),
                        tooltip: l10n.scorePresetIcon,
                        onPressed: () => _choosePresetIcon(l10n),
                        icon: Icon(
                          _presetIconKeys[_presetIconKey] ??
                              Icons.tune_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _wizardGameStep(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final gameProvider = _maybeGameProvider(context, listen: true);
    final games = gameProvider?.allGames ?? const <Game>[];
    final suggestions = _selectedGameId == null
        ? _suggestedGames(games)
        : const <Game>[];
    final selectedGame = _selectedGameId == null
        ? null
        : games.where((g) => g.id == _selectedGameId).firstOrNull;

    return [
      Text(l10n.scoreGameTitle, style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      TextField(
        controller: _gameQuery,
        textInputAction: TextInputAction.next,
        onChanged: (value) {
          setState(() {
            _selectedGameId = null;
            _selectedGameSlug = null;
            _configTouched = false;
            _lastConfigApplied = false;
            _gamePresetApplied = false;
          });
          // A free-form name that exactly matches a past match
          // brings that match's setup along (learned preset).
          _applyLastConfig(context.read<ScoreProvider>(), title: value);
        },
        decoration: InputDecoration(
          hintText: l10n.scoreGameSearch,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            icon: const Icon(Icons.casino_outlined),
            tooltip: l10n.scoreSuggestGame,
            onPressed: games.isEmpty ? null : () => _suggestGame(games),
          ),
        ),
      ),
      if (games.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.scoreNoCollectionGames,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _selectedGameId != null ? l10n.game : l10n.scoreSuggestions,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _suggestGame(games),
                icon: const Icon(Icons.casino, size: 18),
                label: Text(l10n.scoreSuggestGame),
              ),
            ],
          ),
        ),
        if (_selectedGameId != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              avatar: Icon(
                Icons.check_circle,
                size: 18,
                color: theme.colorScheme.secondary,
              ),
              label: Text(
                selectedGame == null
                    ? _gameQuery.text
                    : selectedGame.isOwned
                    ? selectedGame.title
                    : '${selectedGame.title} • '
                          '${l10n.scoreOutsideCollection}',
              ),
            ),
          )
        else if (suggestions.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final game in suggestions)
                ActionChip(
                  avatar: game.isOwned
                      ? null
                      : const Icon(Icons.bookmark_border, size: 16),
                  label: Text(game.title),
                  onPressed: () => _selectGame(game),
                ),
            ],
          ),
      ],
      if (_selectedGameId == null && _gameQuery.text.trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.scoreOutsideHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      if (_lastConfigApplied || _gamePresetApplied) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              _lastConfigApplied ? Icons.history : Icons.auto_awesome_outlined,
              size: 16,
              color: theme.colorScheme.secondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _lastConfigApplied
                    ? l10n.lastConfigApplied
                    : l10n.scoreRuleFromGame,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 20),
      _modeCard(
        context,
        l10n,
        mode: ScoreMode.target,
        icon: Icons.flag_outlined,
        title: l10n.modeTargetCardTitle,
        description: l10n.modeTargetCardDesc(_validTarget ?? 100),
      ),
      const SizedBox(height: 12),
      _modeCard(
        context,
        l10n,
        mode: ScoreMode.free,
        icon: Icons.all_inclusive,
        title: l10n.modeFreeCardTitle,
        description: l10n.modeFreeCardDesc,
      ),
      if (_mode == ScoreMode.target && !_customScoringSelected) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in const [100, 200, 500])
              ChoiceChip(
                label: Text('$value'),
                selected: _validTarget == value,
                onSelected: (_) => setState(() {
                  _target.text = '$value';
                  _configTouched = true;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _target,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() => _configTouched = true),
          decoration: InputDecoration(labelText: l10n.scoreTarget),
        ),
        if (_validTarget == null) ...[
          const SizedBox(height: 6),
          Text(
            l10n.scoreInvalidTarget,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ],
      const SizedBox(height: 12),
      Card(
        key: const ValueKey('score-personalized-card'),
        color: _customScoringSelected
            ? theme.colorScheme.secondaryContainer
            : null,
        child: ListTile(
          selected: _customScoringSelected,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Icon(
            Icons.tune,
            size: 28,
            color: _customScoringSelected
                ? theme.colorScheme.onSecondaryContainer
                : theme.colorScheme.onSurfaceVariant,
          ),
          title: Text(
            l10n.scoreRuleLabel('custom'),
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Text(l10n.scoreCustomStepSubtitle),
          trailing: Icon(
            _customScoringSelected
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            color: _customScoringSelected
                ? theme.colorScheme.secondary
                : theme.colorScheme.onSurfaceVariant,
          ),
          onTap: () => _openPersonalized(l10n),
        ),
      ),
      if (_customScoringSelected) ...[
        const SizedBox(height: 8),
        ThemeContainer(
          key: const ValueKey('score-personalized-summary'),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.auto_awesome_outlined,
                size: 18,
                color: theme.colorScheme.secondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedPreset?.nameFor(lang) ??
                          l10n.scoreRuleLabel(_rule.value),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _selectedPreset != null &&
                              !_selectedPreset!.description.isEmpty
                          ? _selectedPreset!.descriptionFor(lang)
                          : l10n.scoreRuleDesc(_rule.value),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _modeCard(
    BuildContext context,
    AppLocalizations l10n, {
    required ScoreMode mode,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final theme = Theme.of(context);
    final selected = !_customScoringSelected && _mode == mode;
    return Card(
      key: ValueKey('score-mode-${mode.value}'),
      color: selected ? theme.colorScheme.secondaryContainer : null,
      child: ListTile(
        selected: selected,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(
          icon,
          size: 28,
          color: selected
              ? theme.colorScheme.onSecondaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(description),
        trailing: Icon(
          selected ? Icons.check_circle : Icons.radio_button_unchecked,
          color: selected
              ? theme.colorScheme.secondary
              : theme.colorScheme.onSurfaceVariant,
        ),
        onTap: () => setState(() {
          _mode = mode;
          _customScoringSelected = false;
          _rule = ScoreRule.standard;
          _selectedPresetSlug = null;
          _customCategories = [];
          _cardInputMode = CardInputMode.inputOnly;
          _savePreset = false;
          _configTouched = true;
        }),
      ),
    );
  }

  List<Widget> _wizardReviewStep(
    BuildContext context,
    AppLocalizations l10n,
    List<Player> chosen,
  ) {
    final theme = Theme.of(context);
    final title = _gameQuery.text.trim().isEmpty
        ? l10n.scoreDefaultGameTitle
        : _gameQuery.text.trim();
    final names = [
      for (final player in chosen) player.isOwner ? l10n.youBadge : player.name,
    ];
    final playersLabel = switch (names.length) {
      0 => '',
      1 => names.single,
      2 => '${names[0]} ${l10n.andWord} ${names[1]}',
      _ =>
        '${names.sublist(0, names.length - 1).join(', ')} '
            '${l10n.andWord} ${names.last}',
    };
    final summary =
        (_customScoringSelected || _mode == ScoreMode.target) &&
            _validTarget != null
        ? l10n.reviewSummaryTarget(title, playersLabel, _validTarget!)
        : l10n.reviewSummaryFree(title, playersLabel);

    return [
      ThemeContainer(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.scoreboard, color: theme.colorScheme.secondary),
            const SizedBox(width: 12),
            Expanded(child: Text(summary, style: theme.textTheme.titleMedium)),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Card(
        margin: EdgeInsets.zero,
        child: SwitchListTile(
          key: const ValueKey('score-groups-switch'),
          secondary: const Icon(Icons.groups_outlined),
          title: Text(l10n.scoreGroupsTitle),
          subtitle: Text(l10n.scoreGroupsDesc),
          value: _groupsEnabled,
          onChanged: (value) => _toggleGroups(value, chosen),
        ),
      ),
      if (_groupsEnabled) ...[
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.scoreGroupsCount(_groupCount),
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (_groupCount > 2)
              TextButton(
                key: const ValueKey('score-groups-remove'),
                onPressed: _removeGroup,
                child: Text(l10n.scoreGroupsRemove),
              ),
            TextButton.icon(
              key: const ValueKey('score-groups-add'),
              onPressed: _addGroup,
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.scoreGroupsAdd),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final player in chosen)
          Card(
            key: ValueKey('score-group-row-${player.id}'),
            margin: const EdgeInsets.only(bottom: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
              child: Row(
                children: [
                  PersonAvatar(
                    name: player.name,
                    avatar: player.avatar,
                    radius: 14,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownButton<int>(
                    key: ValueKey('score-group-${player.id}'),
                    value: (_playerGroups[player.id] ?? 1).clamp(
                      1,
                      _groupCount < 2 ? 2 : _groupCount,
                    ),
                    underline: const SizedBox.shrink(),
                    items: [
                      for (var group = 1; group <= _groupCount; group++)
                        DropdownMenuItem<int>(
                          key: ValueKey('score-group-${player.id}-$group'),
                          value: group,
                          child: Text(l10n.scoreGroupLabel(group)),
                        ),
                    ],
                    onChanged: (group) {
                      if (group == null) return;
                      setState(() => _playerGroups[player.id] = group);
                    },
                  ),
                ],
              ),
            ),
          ),
        if (!_groupsAreValid(chosen))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.scoreGroupsNeedTwo,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 12),
      ],
      Text(l10n.seatOrder, style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(
        l10n.seatOrderHint,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 12),
      ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: chosen.length,
        onReorderItem: (oldIndex, newIndex) {
          setState(() {
            // Prune first so indexes line up with what is shown.
            _order.retainWhere((id) => chosen.any((player) => player.id == id));
            final moved = _order.removeAt(oldIndex);
            _order.insert(newIndex, moved);
          });
        },
        itemBuilder: (context, index) {
          final player = chosen[index];
          return Card(
            key: ValueKey('seat-${player.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: PersonAvatar(name: player.name, avatar: player.avatar),
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (player.isOwner) ...[
                    const SizedBox(width: 8),
                    _wizardYouBadge(context, l10n),
                  ],
                ],
              ),
              trailing: ReorderableDragStartListener(
                index: index,
                child: const Icon(Icons.drag_handle),
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 16),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.gavel_rounded, color: theme.colorScheme.secondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.scoreJudgeTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.scoreJudgeDesc,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('score-judge-field'),
                controller: _judge,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.scoreJudgeField,
                  hintText: l10n.scoreJudgeHint,
                  prefixIcon: const Icon(Icons.badge_outlined),
                  suffixIcon: _judge.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.clear,
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(_judge.clear),
                        ),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        margin: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              key: const ValueKey('score-track-time-switch'),
              secondary: const Icon(Icons.timer_outlined),
              title: Text(l10n.timerModeTitle),
              subtitle: Text(l10n.scoreTrackTimeDesc),
              value: _timerMode != MatchTimerMode.none,
              onChanged: (value) => setState(
                () => _timerMode = value
                    ? MatchTimerMode.total
                    : MatchTimerMode.none,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (mode, label) in [
                        (MatchTimerMode.none, l10n.timerModeNone),
                        (MatchTimerMode.total, l10n.timerModeTotal),
                        (MatchTimerMode.turn, l10n.timerModeTurn),
                      ])
                        ChoiceChip(
                          key: ValueKey('timer-mode-${mode.value}'),
                          label: Text(label),
                          selected: _timerMode == mode,
                          onSelected: (_) => setState(() => _timerMode = mode),
                        ),
                    ],
                  ),
                  if (_timerMode == MatchTimerMode.turn) ...[
                    const SizedBox(height: 12),
                    Text(l10n.timerTurnBudget),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final seconds in [60, 90, 120])
                          ChoiceChip(
                            key: ValueKey('turn-seconds-$seconds'),
                            label: Text(
                              seconds == 120
                                  ? '2min'
                                  : l10n.timerSecondsShort('$seconds'),
                            ),
                            selected: _turnSeconds == seconds,
                            onSelected: (_) => setState(() {
                              _turnSeconds = seconds;
                              _customTurnSeconds.text = '$seconds';
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('turn-seconds-custom'),
                      controller: _customTurnSeconds,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.timerCustomSeconds,
                      ),
                      onChanged: (value) {
                        final parsed = int.tryParse(value.trim());
                        if (parsed != null && parsed > 0) {
                          setState(() => _turnSeconds = parsed);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _board(
    BuildContext context,
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) {
    final theme = Theme.of(context);
    final totals = ScoreEngine.totals(detail);
    final standings = ScoreEngine.standings(detail);
    final usesGroups = ScoreEngine.usesGroups(detail);
    final groupStandings = usesGroups
        ? ScoreEngine.groupStandings(detail)
        : const <ScoreGroupEntry>[];
    final groupPlacements = usesGroups
        ? ScoreEngine.groupPlacements(detail)
        : const <String, int>{};
    final individualPlacements = usesGroups
        ? const <String, int>{}
        : ScoreEngine.placements(detail);
    final finished = detail.session.status == 'finished';
    final winners = ScoreEngine.winnerIds(detail);
    final winnerNames = detail.players
        .where((p) => winners.contains(p.playerId))
        .map((p) => p.playerName)
        .join(', ');
    final targetReached =
        !finished &&
        detail.session.status == 'active' &&
        ScoreEngine.isFinished(detail);
    final canShowAnalysis = detail.rounds.isNotEmpty;
    final hasRanking =
        finished ||
        (detail.rounds.isNotEmpty && totals.values.any((value) => value != 0));
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;
    final gameProvider = _maybeGameProvider(context, listen: true);
    final linkedGame = detail.session.gameId == null
        ? null
        : gameProvider?.allGames
              .where((g) => g.id == detail.session.gameId)
              .firstOrNull;
    final outsideCollection = linkedGame != null && !linkedGame.isOwned;
    final elapsed = _matchElapsed(detail.session);

    return ListView(
      padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 32),
      children: [
        Text(
          detail.session.gameTitle,
          style: theme.textTheme.headlineMedium,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!finished || detail.rounds.isNotEmpty)
              Text(
                l10n.scoreRound(detail.rounds.length + (finished ? 0 : 1)),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (elapsed != null)
              Text(
                formatMatchDuration(elapsed),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            if (detail.session.scoringRule != ScoreRule.standard)
              _pill(
                context,
                icon: Icons.auto_awesome_outlined,
                label: l10n.scoreRuleLabel(detail.session.scoringRule.value),
              ),
            if (detail.session.judgeName case final judge?)
              _pill(
                context,
                icon: Icons.gavel_rounded,
                label: l10n.scoreJudgeLabel(judge),
              ),
            if (outsideCollection)
              _pill(
                context,
                icon: Icons.bookmark_border,
                label: l10n.scoreOutsideCollection,
              ),
          ],
        ),
        if (!finished &&
            !widget.readOnly &&
            detail.session.timerMode == MatchTimerMode.turn) ...[
          const SizedBox(height: 12),
          TurnTimer(
            players: detail.players,
            budgetSeconds: detail.session.turnSeconds ?? 90,
            onTurnFinished: (playerId, turn) =>
                score.recordTurn(playerId, turn),
          ),
        ],
        if (canShowAnalysis) ...[
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            expandedInsets: EdgeInsets.zero,
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.scoreboard),
                label: Text(
                  l10n.scoreBoardTab,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.show_chart),
                label: Text(
                  l10n.scoreAnalysisTab,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            selected: {_showAnalysis},
            showSelectedIcon: false,
            onSelectionChanged: (value) =>
                setState(() => _showAnalysis = value.first),
          ),
        ],
        const SizedBox(height: 16),
        if (_showAnalysis && canShowAnalysis)
          ScoreAnalysisView(detail: detail)
        else ...[
          if (targetReached) ...[
            _buildTargetReachedBanner(context, l10n),
            const SizedBox(height: 16),
          ],
          if (finished) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.scoreFinalStandings,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (canShowAnalysis) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: TextButton.icon(
                      key: const ValueKey('score-final-replay'),
                      onPressed: () {
                        resetScoreReplay(detail);
                        setState(() => _showAnalysis = true);
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.replay, size: 18),
                      label: Text(
                        l10n.scoreReplayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
          ] else if (hasRanking) ...[
            Text(l10n.ranking, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
          ],
          if (usesGroups)
            for (final entry in groupStandings)
              if (entry.groupIndex == null)
                _buildStandingCard(
                  context,
                  l10n,
                  entry.players.single,
                  entry.active ? (groupPlacements[entry.key] ?? 1) : 0,
                  entry.total,
                  detail,
                  showRanking: hasRanking,
                )
              else
                _buildGroupStandingCard(
                  context,
                  l10n,
                  entry,
                  entry.active ? (groupPlacements[entry.key] ?? 1) : 0,
                  detail,
                  showRanking: hasRanking,
                )
          else
            for (var i = 0; i < standings.length; i++)
              _buildStandingCard(
                context,
                l10n,
                standings[i],
                ScoreEngine.isWithdrawn(standings[i])
                    ? 0
                    : (individualPlacements[standings[i].playerId] ?? i + 1),
                totals[standings[i].playerId] ?? 0,
                detail,
                showRanking: hasRanking,
                onWithdraw:
                    !finished &&
                        !widget.readOnly &&
                        !ScoreEngine.isWithdrawn(standings[i]) &&
                        ScoreEngine.activePlayers(detail).length > 1
                    ? () => _confirmWithdraw(l10n, score, standings[i])
                    : null,
              ),
        ],
        if (!finished && !widget.readOnly && _pendingSuggestions.isNotEmpty)
          _buildSuggestionsCard(context, l10n, detail),
        const SizedBox(height: 16),
        const SizedBox(height: 16),
        if (finished) ...[
          ThemeContainer(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.emoji_events,
                  color: theme.colorScheme.tertiary,
                  size: 28,
                ),
                const SizedBox(width: 12),
                for (final winner in detail.players.where(
                  (p) => winners.contains(p.playerId),
                )) ...[
                  _sessionAvatar(context, winner, radius: 18),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    '${l10n.scoreWinner}: $winnerNames',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('score-share-result'),
              onPressed: () => showScoreShareSheet(
                context,
                detail: detail,
                game: _linkedGameFor(detail),
                avatarsById: _avatarsById(),
              ),
              icon: const Icon(Icons.ios_share_rounded),
              label: Text(l10n.scoreShareResult),
            ),
          ),
          if (!widget.readOnly) ...[
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('score-rematch'),
              onPressed: () {
                setState(() => _showAnalysis = false);
                score.rematch();
              },
              child: Text(l10n.scoreRematch),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('score-result-home'),
                    onPressed: () => _backToScoreHome(score),
                    icon: const Icon(Icons.scoreboard_outlined, size: 18),
                    label: Text(
                      l10n.backToScoreHome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.colorScheme.surface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('score-result-collection'),
                    onPressed: () => _backToCollection(score),
                    icon: const Icon(Icons.grid_view_rounded, size: 18),
                    label: Text(
                      l10n.backToCollection,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: theme.colorScheme.surface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ] else if (!widget.readOnly) ...[
          // Match actions follow one pattern: full-width primary,
          // two equal secondary buttons, and abandon as a full
          // outlined danger button on a solid surface — the old
          // bare text button washed out over the app background.
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _creating
                  ? null
                  : () => _addRound(l10n, score, detail),
              icon: const Icon(Icons.add),
              label: Text(l10n.scoreAddRound),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: detail.rounds.isEmpty ? null : score.undo,
                  icon: const Icon(Icons.undo, size: 18),
                  label: Text(
                    l10n.scoreUndo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: theme.colorScheme.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _finishMatch(l10n, score, detail),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(
                    l10n.scoreFinish,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: theme.colorScheme.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Share live (QR/link for people with or without the
          // app) pairs with abandon so the action block keeps
          // its height and undo/finish stay on screen.
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('score-share-live-button'),
                  onPressed: _shareStarting
                      ? null
                      : () => _openLiveShare(l10n, detail),
                  icon: _shareStarting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.qr_code_2, size: 20),
                  label: Text(
                    l10n.scoreShareLive,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: theme.colorScheme.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: score.abandon,
                  icon: const Icon(Icons.exit_to_app, size: 18),
                  label: Text(
                    l10n.scoreAbandon,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    backgroundColor: theme.colorScheme.surface,
                    side: BorderSide(color: theme.colorScheme.error),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              key: const ValueKey('score-board-home'),
              onPressed: () => _backToScoreHome(score),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(l10n.backToScoreHome),
            ),
          ),
        ],
        const SizedBox(height: 24),
        MatchPhotos(sessionId: detail.session.id, readOnly: widget.readOnly),
        if (detail.players.any((p) => p.averageTurn != null)) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final player in detail.players)
                if (player.averageTurn != null)
                  _pill(
                    context,
                    icon: Icons.timer_outlined,
                    label:
                        '${player.playerName}: ${l10n.timerAvgTurn(formatMatchDuration(player.averageTurn!))}',
                  ),
            ],
          ),
        ],
      ],
    );
  }

  /// Guest suggestions waiting for review. Approving only
  /// pre-fills the round entry (the host still launches the round
  /// and can change anything); editing approves with a corrected
  /// value; rejecting drops the suggestion.
  Widget _buildSuggestionsCard(
    BuildContext context,
    AppLocalizations l10n,
    ScoreSessionDetail detail,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: ThemeContainer(
        key: const ValueKey('score-suggestions-card'),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.how_to_vote_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${l10n.scoreSuggestionsTitle} '
                    '(${_pendingSuggestions.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.scoreSuggestionsHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            for (final suggestion in _pendingSuggestions)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    _sessionAvatar(
                      context,
                      detail.players.firstWhere(
                        (player) => player.playerId == suggestion.playerId,
                        orElse: () => ScoreSessionPlayer(
                          sessionId: detail.session.id,
                          playerId: suggestion.playerId,
                          playerName: suggestion.playerName,
                          seatOrder: 0,
                        ),
                      ),
                      radius: 16,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${suggestion.playerName} · '
                        '${suggestion.points > 0 ? '+' : ''}'
                        '${suggestion.points}',
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      key: ValueKey(
                        'score-suggestion-approve-${suggestion.playerId}',
                      ),
                      tooltip: l10n.scoreSuggestionApprove,
                      icon: const Icon(Icons.check_circle_outline),
                      color: theme.colorScheme.primary,
                      onPressed: () => _approveSuggestion(
                        suggestion.playerId,
                        suggestion.points,
                      ),
                    ),
                    IconButton(
                      key: ValueKey(
                        'score-suggestion-edit-${suggestion.playerId}',
                      ),
                      tooltip: l10n.edit,
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _editSuggestion(l10n, suggestion),
                    ),
                    IconButton(
                      key: ValueKey(
                        'score-suggestion-reject-${suggestion.playerId}',
                      ),
                      tooltip: l10n.scoreSuggestionReject,
                      icon: const Icon(Icons.cancel_outlined),
                      color: theme.colorScheme.error,
                      onPressed: () =>
                          _shareServer.removeSuggestion(suggestion.playerId),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _approveSuggestion(String playerId, int points) {
    setState(() => _approvedSuggestions[playerId] = points);
    _shareServer.removeSuggestion(playerId);
  }

  Future<void> _editSuggestion(
    AppLocalizations l10n,
    ScoreShareSuggestion suggestion,
  ) async {
    final edited = await showDialog<int>(
      context: context,
      builder: (_) => _SuggestionEditDialog(
        title: '${l10n.scoreSuggestionEditTitle} · ${suggestion.playerName}',
        initialPoints: suggestion.points,
        fieldLabel: l10n.scoreSharePageSuggestPoints,
        cancelLabel: l10n.cancel,
        approveLabel: l10n.scoreSuggestionApprove,
      ),
    );
    if (edited != null && mounted) {
      _approveSuggestion(suggestion.playerId, edited);
    }
  }

  Widget _pill(
    BuildContext context, {
    required IconData icon,
    required String label,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: scheme.onSecondaryContainer),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetReachedBanner(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ThemeContainer(
      padding: const EdgeInsets.all(16),
      customBackgroundColor: scheme.tertiaryContainer,
      customBorderColor: scheme.tertiary.withValues(alpha: 0.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.emoji_events, color: scheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.scoreTargetReachedBanner,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmWithdraw(
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionPlayer player,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.scoreWithdrawTitle),
        content: Text(l10n.scoreWithdrawBody(player.playerName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('score-withdraw-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.scoreWithdraw),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await score.withdrawPlayer(player.playerId);
    if (!mounted) return;
    final updated = score.detail;
    if (updated == null) return;
    final active = ScoreEngine.activePlayers(updated);
    if (active.length <= 1) {
      await _showEndMatchDialog(l10n, score, updated, active);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.scoreWithdrawDone(player.playerName))),
    );
  }

  Future<void> _showEndMatchDialog(
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
    List<ScoreSessionPlayer> activePlayers,
  ) async {
    final action = await showDialog<_EndMatchAction>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.flag_outlined,
          size: 40,
          color: Theme.of(dialogContext).colorScheme.primary,
        ),
        title: Text(l10n.scoreEndMatchTitle, textAlign: TextAlign.center),
        content: Text(
          activePlayers.length == 1
              ? l10n.scoreEndMatchBody(activePlayers.single.playerName)
              : l10n.scoreEndMatchBodyNone,
          textAlign: TextAlign.center,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                key: const ValueKey('score-end-register'),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_EndMatchAction.register),
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(l10n.scoreEndMatchRegister),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('score-end-remove'),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_EndMatchAction.remove),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(l10n.scoreEndMatchRemove),
              ),
            ],
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _EndMatchAction.register:
        await _finishMatch(l10n, score, detail);
      case _EndMatchAction.remove:
        final messenger = ScaffoldMessenger.of(context);
        await score.deleteMatch(detail.session.id);
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.scoreDeleteMatchDone)),
        );
      case null:
        break;
    }
  }

  Widget _buildStandingCard(
    BuildContext context,
    AppLocalizations l10n,
    ScoreSessionPlayer player,
    int placement,
    int total,
    ScoreSessionDetail detail, {
    bool showRanking = false,
    VoidCallback? onWithdraw,
  }) {
    final theme = Theme.of(context);
    final withdrawn = ScoreEngine.isWithdrawn(player);
    final target =
        detail.session.mode == ScoreMode.free ||
            detail.session.status == 'finished' ||
            withdrawn
        ? null
        : detail.session.targetScore;
    final showCrown =
        showRanking && !withdrawn && RankingCrown.supports(placement);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            _sessionAvatar(context, player, radius: 22),
            if (showCrown)
              Positioned(
                left: -7,
                top: -9,
                child: RankingCrown(
                  key: ValueKey('score-rank-crown-${player.playerId}'),
                  placement: placement,
                  size: 22,
                ),
              ),
            if (!withdrawn && placement > 0)
              Positioned(
                right: -4,
                bottom: -4,
                child: PlacementBadge(
                  key: ValueKey('score-placement-${player.playerId}'),
                  placement: placement,
                  size: 20,
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                player.playerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: withdrawn
                    ? theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      )
                    : null,
              ),
            ),
            if (withdrawn) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.scoreWithdrew,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (onWithdraw != null) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: l10n.scoreWithdraw,
                child: InkWell(
                  key: ValueKey('score-withdraw-${player.playerId}'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: onWithdraw,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.person_off_outlined,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: target == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: (total / target).clamp(0.0, 1.0).toDouble(),
                  ),
                  const SizedBox(height: 4),
                  Text(l10n.scoreRemaining(max(0, target - total))),
                ],
              ),
        trailing: Text('$total', style: theme.textTheme.headlineSmall),
      ),
    );
  }

  Widget _buildGroupStandingCard(
    BuildContext context,
    AppLocalizations l10n,
    ScoreGroupEntry entry,
    int placement,
    ScoreSessionDetail detail, {
    bool showRanking = false,
  }) {
    final theme = Theme.of(context);
    final target =
        detail.session.mode == ScoreMode.free ||
            detail.session.status == 'finished'
        ? null
        : detail.session.targetScore;
    final showCrown =
        showRanking && entry.active && RankingCrown.supports(placement);
    return Card(
      key: ValueKey('score-group-card-${entry.groupIndex}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: theme.colorScheme.secondaryContainer,
              child: Icon(
                Icons.groups,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            if (showCrown)
              Positioned(
                left: -7,
                top: -9,
                child: RankingCrown(
                  key: ValueKey('score-group-crown-${entry.groupIndex}'),
                  placement: placement,
                  size: 22,
                ),
              ),
            if (entry.active && placement > 0)
              Positioned(
                right: -4,
                bottom: -4,
                child: PlacementBadge(
                  key: ValueKey('score-group-placement-${entry.groupIndex}'),
                  placement: placement,
                  size: 20,
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                l10n.scoreGroupLabel(entry.groupIndex ?? 0),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!entry.active) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.scoreWithdrew,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final player in entry.players)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _sessionAvatar(context, player, radius: 11),
                      const SizedBox(width: 4),
                      Text(player.playerName, style: theme.textTheme.bodySmall),
                    ],
                  ),
              ],
            ),
            if (target != null) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (entry.total / target).clamp(0.0, 1.0).toDouble(),
              ),
              const SizedBox(height: 4),
              Text(l10n.scoreRemaining(max(0, target - entry.total))),
            ],
          ],
        ),
        trailing: Text('${entry.total}', style: theme.textTheme.headlineSmall),
      ),
    );
  }

  Future<void> _addRound(
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) async {
    final beforeReached = ScoreEngine.isFinished(detail);
    final points = await showModalBottomSheet<Map<String, int>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RoundEntrySheet(
        detail: detail,
        cardRecognizer: _cardRecognizer,
        pickCardImage: widget.cardImagePicker ?? _pickCardImage,
        initialPoints: Map.unmodifiable(_approvedSuggestions),
      ),
    );
    if (points == null || !mounted) return;
    setState(() => _creating = true);
    try {
      await score.addRound(points);
    } catch (_) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saveError)));
      return;
    }
    if (!mounted) return;
    // The round launched: approved/pending suggestions belonged to
    // it and must not leak into the next one.
    _approvedSuggestions.clear();
    _shareServer.clearSuggestions();
    setState(() => _creating = false);
    final after = score.detail;
    if (after == null) return;
    final targetMode =
        after.session.mode == ScoreMode.target &&
        after.session.targetScore != null;
    if (!targetMode || !ScoreEngine.isFinished(after)) return;
    final beforeTie = beforeReached
        ? ScoreEngine.tiedLeaderPlayerIds(detail)
        : const <String>[];
    final afterTie = ScoreEngine.tiedLeaderPlayerIds(after);
    final newlyReached = !beforeReached;
    final tieBroke = beforeTie.isNotEmpty && afterTie.isEmpty;
    if (newlyReached || tieBroke) {
      await _showTargetReachedDialog(score, after);
    }
  }

  /// Finishes the session and records the play in game history. Games
  /// typed free-form (not in the collection) are created as unowned
  /// tracked games instead of being added to the collection.
  Future<void> _finishMatch(
    AppLocalizations l10n,
    ScoreProvider score,
    ScoreSessionDetail detail, {
    String? winnerPlayerId,
  }) async {
    if (detail.session.status == 'finished') return;
    await score.finish(winnerPlayerId: winnerPlayerId);
    if (!mounted) return;
    final finished = score.detail;
    if (finished == null) return;
    final gameProvider = _maybeGameProvider(context, listen: false);
    if (gameProvider == null) return;
    final title = finished.session.gameTitle.trim();
    final isDefaultTitle = title == l10n.scoreDefaultGameTitle;
    if (finished.session.gameId == null && isDefaultTitle) return;

    final ownerIds = context
        .read<PlayerProvider>()
        .players
        .where((p) => p.isOwner)
        .map((p) => p.id)
        .toSet();
    final matchOwnerIds = finished.players
        .where((p) => ownerIds.contains(p.playerId))
        .map((p) => p.playerId)
        .toSet();
    final winnerIds = ScoreEngine.winnerIds(finished).toSet();
    bool? won;
    if (matchOwnerIds.isNotEmpty) {
      won = winnerIds.any(matchOwnerIds.contains);
    }
    final participants = [
      for (final player in finished.players)
        LudopediaPlayPlayer(
          name: player.playerName,
          points: player.finalTotal,
          won: winnerIds.contains(player.playerId),
          isOwner: ownerIds.contains(player.playerId),
        ),
    ];
    final startedAt = finished.session.startedAt;
    final finishedAt = finished.session.finishedAt ?? DateTime.now();
    final durationMs = finished.session.trackTime
        ? finishedAt.difference(startedAt).inMilliseconds
        : null;
    try {
      var game = await gameProvider.recordScorePlay(
        gameId: finished.session.gameId,
        title: finished.session.gameTitle,
        won: won,
        durationMs: durationMs != null && durationMs > 0 ? durationMs : null,
        catalogSlug: _selectedGameSlug,
        players: participants,
      );
      if (game != null && (game.imagePath ?? '').trim().isEmpty) {
        final catalogGame = _catalogLoaded
            ? _catalog.findGame(slug: game.catalogSlug, title: game.title)
            : null;
        final coverUrl = catalogGame?.coverUrl?.trim();
        if (coverUrl != null && coverUrl.isNotEmpty) {
          game = game.copyWith(
            imagePath: coverUrl,
            catalogSlug: game.catalogSlug ?? catalogGame?.slug,
            updatedAt: DateTime.now(),
          );
          await gameProvider.updateGame(game);
        }
      }
      if (game != null && finished.session.gameId != game.id) {
        await score.linkGame(game.id);
      }
    } catch (_) {
      // History tracking must not roll back a finished match on screen.
    }
  }

  Map<String, String?> _avatarsById() {
    try {
      final players = Provider.of<PlayerProvider>(
        context,
        listen: false,
      ).players;
      return {for (final player in players) player.id: player.avatar};
    } on ProviderNotFoundException {
      return const {};
    }
  }

  Game? _linkedGameFor(ScoreSessionDetail detail) {
    final provider = _maybeGameProvider(context);
    if (provider == null) return null;
    Game? linked;
    final gameId = detail.session.gameId;
    if (gameId != null) {
      for (final game in provider.allGames) {
        if (game.id == gameId) {
          linked = game;
          break;
        }
      }
    }
    if (linked == null) {
      final needle = detail.session.gameTitle.trim().toLowerCase();
      if (needle.isNotEmpty) {
        for (final game in provider.allGames) {
          if (game.title.trim().toLowerCase() == needle) {
            linked = game;
            break;
          }
        }
      }
    }
    if (linked == null) return null;
    if ((linked.imagePath ?? '').trim().isNotEmpty) return linked;
    final catalogGame = _catalogLoaded
        ? _catalog.findGame(slug: linked.catalogSlug, title: linked.title)
        : null;
    final coverUrl = catalogGame?.coverUrl?.trim();
    if (coverUrl == null || coverUrl.isEmpty) return linked;
    return linked.copyWith(imagePath: coverUrl);
  }

  Future<void> _showTargetReachedDialog(
    ScoreProvider score,
    ScoreSessionDetail detail,
  ) async {
    final winners = ScoreEngine.winnerIds(detail);
    final tiedIds = ScoreEngine.tiedLeaderPlayerIds(detail);
    final isTie = tiedIds.length > 1;
    final relevantIds = isTie ? tiedIds : winners;
    final relevantPlayers = detail.players
        .where((p) => relevantIds.contains(p.playerId))
        .toList();
    final names = relevantPlayers.map((p) => p.playerName).join(', ');
    final topScore = ScoreEngine.topScore(detail);
    final l10n = AppLocalizations.of(context);
    final action = await showDialog<_OutcomeAction>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final dialogL10n = AppLocalizations.of(dialogContext);
        final theme = Theme.of(dialogContext);
        final avatarRow = Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final winner in relevantPlayers)
              _sessionAvatar(dialogContext, winner, radius: 24),
          ],
        );
        if (isTie) {
          return AlertDialog(
            icon: Icon(
              Icons.balance_rounded,
              size: 48,
              color: theme.colorScheme.tertiary,
            ),
            title: Text(dialogL10n.scoreTieTitle, textAlign: TextAlign.center),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  avatarRow,
                  const SizedBox(height: 12),
                  Text(
                    dialogL10n.scoreTieBody(names, topScore),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            actions: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('score-tie-random'),
                    onPressed: () =>
                        Navigator.of(dialogContext)
                            .pop(_OutcomeAction.randomWinner),
                    icon: const Icon(Icons.casino_outlined, size: 18),
                    label: Text(dialogL10n.scoreTieRandomWinner),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('score-tie-continue'),
                    onPressed: () =>
                        Navigator.of(dialogContext)
                            .pop(_OutcomeAction.continueTieBreak),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(dialogL10n.scoreTieContinueLeaders),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    key: const ValueKey('score-tie-end'),
                    onPressed: () =>
                        Navigator.of(dialogContext).pop(_OutcomeAction.finish),
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: Text(dialogL10n.scoreTieEndTied),
                  ),
                ],
              ),
            ],
          );
        }
        return AlertDialog(
          icon: Icon(
            Icons.emoji_events,
            size: 48,
            color: theme.colorScheme.tertiary,
          ),
          title: Text(
            dialogL10n.scoreTargetReachedTitle(names),
            textAlign: TextAlign.center,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                avatarRow,
                const SizedBox(height: 12),
                Text(
                  dialogL10n.scoreTargetReachedBody(names, topScore),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext)
                      .pop(_OutcomeAction.continuePlaying),
              child: Text(dialogL10n.scoreContinueForSecond),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_OutcomeAction.finish),
              child: Text(dialogL10n.scoreEndGame),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    switch (action) {
      case _OutcomeAction.finish:
        await _finishMatch(l10n, score, detail);
      case _OutcomeAction.randomWinner:
        final chosen = relevantPlayers[_random.nextInt(relevantPlayers.length)];
        await _finishMatch(
          l10n,
          score,
          detail,
          winnerPlayerId: chosen.playerId,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.scoreTieRandomChosen(chosen.playerName))),
        );
      case _OutcomeAction.continueTieBreak:
        await score.continueWithPlayers(tiedIds.toSet());
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.scoreTieContinued(names))));
      case _OutcomeAction.continuePlaying:
      case null:
        break;
    }
  }
}

/// Owns its text controller so the dialog exit animation never
/// rebuilds a disposed controller after `showDialog` resolves.
class _SuggestionEditDialog extends StatefulWidget {
  final String title;
  final int initialPoints;
  final String fieldLabel;
  final String cancelLabel;
  final String approveLabel;

  const _SuggestionEditDialog({
    required this.title,
    required this.initialPoints,
    required this.fieldLabel,
    required this.cancelLabel,
    required this.approveLabel,
  });

  @override
  State<_SuggestionEditDialog> createState() => _SuggestionEditDialogState();
}

class _SuggestionEditDialogState extends State<_SuggestionEditDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.initialPoints}',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('score-suggestion-edit-field'),
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(signed: true),
        inputFormatters: [
          TextInputFormatter.withFunction(
            (oldValue, newValue) => RegExp(r'^-?\d*$').hasMatch(newValue.text)
                ? newValue
                : oldValue,
          ),
        ],
        decoration: InputDecoration(labelText: widget.fieldLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          onPressed: () {
            final value = int.tryParse(_controller.text.trim());
            if (value != null && value.abs() <= 10000) {
              Navigator.of(context).pop(value);
            }
          },
          child: Text(widget.approveLabel),
        ),
      ],
    );
  }
}

class _RoundEntrySheet extends StatefulWidget {
  final ScoreSessionDetail detail;
  final CardTextRecognizer cardRecognizer;
  final Future<XFile?> Function(ImageSource source) pickCardImage;

  /// Guest suggestions the host approved: pre-filled points per
  /// player. Still fully editable before launching the round.
  final Map<String, int> initialPoints;

  const _RoundEntrySheet({
    required this.detail,
    required this.cardRecognizer,
    required this.pickCardImage,
    this.initialPoints = const {},
  });

  @override
  State<_RoundEntrySheet> createState() => _RoundEntrySheetState();
}

class _RoundEntrySheetState extends State<_RoundEntrySheet> {
  static final _signedIntFormatter = TextInputFormatter.withFunction(
    (oldValue, newValue) =>
        RegExp(r'^-?\d*$').hasMatch(newValue.text) ? newValue : oldValue,
  );
  static final _cardsFormatter = TextInputFormatter.withFunction(
    (oldValue, newValue) =>
        RegExp(r'^[0-9,;\s+\-*xX×!/÷#dD()=]*$').hasMatch(newValue.text)
        ? newValue
        : oldValue,
  );

  late final Map<String, TextEditingController> _controllers;
  late final Map<String, int> _categoryCounts;
  late final Map<String, TextEditingController> _cardControllers;
  String? _error;
  String? _scanningPlayerId;
  String? _calculatorPlayerId;

  ScoreRuleDefinition get _rule => ScoreRules.of(
    widget.detail.session.scoringRule,
    customCategories: widget.detail.session.customCategories,
  );

  static String _categoryKey(String playerId, String categoryId) =>
      '$playerId::$categoryId';

  /// Withdrawn players keep their previous points but are skipped in
  /// every new round.
  List<ScoreSessionPlayer> get _players => [
    for (final player in widget.detail.players)
      if (player.withdrawnRound == null) player,
  ];

  @override
  void initState() {
    super.initState();
    final players = _players;
    _controllers = {
      for (final player in players)
        player.playerId: TextEditingController(
          text: widget.initialPoints[player.playerId]?.toString() ?? '',
        ),
    };
    _categoryCounts = {
      if (_rule.usesCategories)
        for (final player in players)
          for (final category in _rule.categories)
            _categoryKey(player.playerId, category.id): 0,
    };
    _cardControllers = {
      if (_rule.usesCardSum)
        for (final player in players) player.playerId: TextEditingController(),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final controller in _cardControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  int _categoryPointsFor(String playerId) {
    final counts = <String, int>{};
    for (final category in _rule.categories) {
      counts[category.id] =
          _categoryCounts[_categoryKey(playerId, category.id)] ?? 0;
    }
    return ScoreRules.pointsForCategories(_rule.categories, counts);
  }

  void _changeCategoryCount(String playerId, String categoryId, int delta) {
    final key = _categoryKey(playerId, categoryId);
    final next = ((_categoryCounts[key] ?? 0) + delta).clamp(0, 999);
    setState(() => _categoryCounts[key] = next);
  }

  CardScore? _cardScoreFor(String playerId) =>
      ScoreRules.scoreCards(_cardControllers[playerId]?.text ?? '');

  String _categoryLabel(AppLocalizations l10n, ScoreCategory category) =>
      category.label ?? l10n.scoreCategoryLabel(category.id);

  /// Approved suggestion standing in for a player whose category /
  /// card fields are still untouched: the total cannot be split
  /// back into categories or cards, so it applies as the round
  /// points until the host types anything for that player.
  int? _suggestedOverrideFor(String playerId) {
    final suggested = widget.initialPoints[playerId];
    if (suggested == null) return null;
    if (_rule.usesCategories) {
      final untouched = _rule.categories.every(
        (category) =>
            (_categoryCounts[_categoryKey(playerId, category.id)] ?? 0) == 0,
      );
      return untouched ? suggested : null;
    }
    if (_rule.usesCardSum) {
      final untouched = (_cardControllers[playerId]?.text.trim() ?? '').isEmpty;
      return untouched ? suggested : null;
    }
    return null;
  }

  int _roundPreviewFor(ScoreSessionPlayer player) {
    final override = _suggestedOverrideFor(player.playerId);
    if (override != null) return override;
    if (_rule.usesCategories) return _categoryPointsFor(player.playerId);
    if (_rule.usesCardSum) return _cardScoreFor(player.playerId)?.points ?? 0;
    final raw = _controllers[player.playerId]?.text.trim() ?? '';
    return int.tryParse(raw) ?? 0;
  }

  void _submit(AppLocalizations l10n) {
    final result = <String, int>{};
    if (_rule.usesCategories) {
      for (final player in _players) {
        final override = _suggestedOverrideFor(player.playerId);
        if (override != null) {
          result[player.playerId] = override;
          continue;
        }
        final counts = <String, int>{
          for (final category in _rule.categories)
            category.id:
                _categoryCounts[_categoryKey(player.playerId, category.id)] ??
                0,
        };
        result[player.playerId] = ScoreRules.pointsForCategories(
          _rule.categories,
          counts,
        );
      }
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(result);
      return;
    }
    if (_rule.usesCardSum) {
      for (final player in _players) {
        final override = _suggestedOverrideFor(player.playerId);
        if (override != null) {
          result[player.playerId] = override;
          continue;
        }
        final score = ScoreRules.scoreCards(
          _cardControllers[player.playerId]?.text ?? '',
        );
        if (score == null) {
          setState(() => _error = l10n.scoreCardsInvalid);
          return;
        }
        result[player.playerId] = score.points;
      }
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(result);
      return;
    }

    for (final player in _players) {
      final raw = _controllers[player.playerId]!.text.trim();
      if (raw.isEmpty) {
        result[player.playerId] = 0;
        continue;
      }
      final parsed = int.tryParse(raw);
      if (parsed == null) {
        setState(() => _error = l10n.scoreInvalidPoints);
        return;
      }
      result[player.playerId] = parsed;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(result);
  }

  /// Player header on every entry card: avatar first so the person
  /// being scored is recognizable at a glance, then name and total.
  Widget _entryHeader(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ScoreSessionPlayer player,
    int total,
  ) {
    return Row(
      children: [
        _sessionAvatar(context, player, radius: 16),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            player.playerName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall,
          ),
        ),
        if (widget.initialPoints[player.playerId] != null) ...[
          const SizedBox(width: 8),
          Chip(
            visualDensity: VisualDensity.compact,
            avatar: const Icon(Icons.how_to_vote_outlined, size: 16),
            label: Text(
              l10n.scoreSuggestedPoints(widget.initialPoints[player.playerId]!),
            ),
          ),
        ],
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: .55,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            l10n.scoreCurrentTotal(total),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryCard(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ScoreSessionPlayer player,
    int playerIndex,
    int total,
  ) {
    final categories = _rule.categories;
    final preview = _categoryPointsFor(player.playerId);
    return ThemeContainer(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _entryHeader(context, l10n, theme, player, total),
          if (playerIndex == 0) ...[
            const SizedBox(height: 4),
            Text(
              l10n.scoreSelectItemsHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 8),
          for (var c = 0; c < categories.length; c++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey(
                    'score-cat-${player.playerId}-${categories[c].id}',
                  ),
                  onTap: () => _changeCategoryCount(
                    player.playerId,
                    categories[c].id,
                    1,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _categoryLabel(l10n, categories[c]),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                              Text(
                                l10n.scoreCustomUnitPoints(
                                  categories[c].points,
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: ValueKey(
                            'score-cat-dec-${player.playerId}-${categories[c].id}',
                          ),
                          tooltip: l10n.scoreItemDecrement,
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          onPressed:
                              (_categoryCounts[_categoryKey(
                                        player.playerId,
                                        categories[c].id,
                                      )] ??
                                      0) ==
                                  0
                              ? null
                              : () => _changeCategoryCount(
                                  player.playerId,
                                  categories[c].id,
                                  -1,
                                ),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Container(
                          constraints: const BoxConstraints(minWidth: 30),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${_categoryCounts[_categoryKey(player.playerId, categories[c].id)] ?? 0}',
                            key: ValueKey(
                              'score-cat-count-${player.playerId}-${categories[c].id}',
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        IconButton(
                          key: ValueKey(
                            'score-cat-add-${player.playerId}-${categories[c].id}',
                          ),
                          tooltip: l10n.scoreItemIncrement,
                          visualDensity: VisualDensity.compact,
                          iconSize: 20,
                          onPressed: () => _changeCategoryCount(
                            player.playerId,
                            categories[c].id,
                            1,
                          ),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              l10n.scoreRoundPreview(preview),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<({CardRecognitionResult result, String imagePath})?> _pickAndRecognize(
    AppLocalizations l10n,
    ScoreSessionPlayer player, {
    required bool flipSeven,
  }) async {
    if (!widget.cardRecognizer.isSupported) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.cardScanUnavailable)));
      return null;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) {
        final sheetL10n = AppLocalizations.of(sheetContext);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  sheetL10n.cardScan,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(sheetL10n.takePhoto),
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(sheetL10n.chooseFromGallery),
                onTap: () =>
                    Navigator.of(sheetContext).pop(ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );
    if (source == null || !mounted) return null;
    setState(() => _scanningPlayerId = player.playerId);
    try {
      final picked = await widget.pickCardImage(source);
      if (picked == null) return null;
      final blocks = await widget.cardRecognizer.recognizeBlocks(picked.path);
      return (
        result: CardRecognitionParser.parseBlocks(blocks, flipSeven: flipSeven),
        imagePath: picked.path,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.cardScanError)));
      }
      return null;
    } finally {
      if (mounted) setState(() => _scanningPlayerId = null);
    }
  }

  /// Scans a player's cards from a photo. On the card-sum rule the
  /// declaration fills the card field; on plain point entry (standard /
  /// lowest) the suggested total fills the points field instead, so the
  /// reader is available in every scoring flow.
  Future<void> _scanCards(
    AppLocalizations l10n,
    ScoreSessionPlayer player, {
    required bool fillPoints,
  }) async {
    final scanned = await _pickAndRecognize(
      l10n,
      player,
      flipSeven: !fillPoints,
    );
    if (scanned == null || !mounted) return;
    final edited = await showDialog<CardScanConfirmationResult>(
      context: context,
      useSafeArea: false,
      builder: (_) => Dialog.fullscreen(
        child: CardScanConfirmationScreen(
          result: scanned.result,
          imagePath: scanned.imagePath,
          flipSeven: !fillPoints,
        ),
      ),
    );
    if (edited != null && mounted) {
      if (fillPoints) {
        // Chosen formula result fills the points field.
        _controllers[player.playerId]?.text = '${edited.option.points}';
      } else {
        _cardControllers[player.playerId]?.text =
            '${edited.result.declaration}${edited.option.marker}'.trim();
      }
      setState(() {});
    }
  }

  Widget _fieldIconButton({
    required Key key,
    required String tooltip,
    required Widget icon,
    required VoidCallback? onPressed,
    bool active = false,
  }) {
    final theme = Theme.of(context);
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
      style: IconButton.styleFrom(
        backgroundColor: active
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: .55),
        foregroundColor: active
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant,
        side: BorderSide(
          color: active
              ? theme.colorScheme.primary.withValues(alpha: .5)
              : theme.colorScheme.outlineVariant.withValues(alpha: .7),
        ),
        shape: const CircleBorder(),
      ),
      iconSize: 20,
      icon: icon,
    );
  }

  /// Card photo reader as an optional suffix icon on each player's
  /// input, so it stays out of the way when points are typed by hand.
  Widget _scanFieldIcon(
    AppLocalizations l10n,
    ScoreSessionPlayer player, {
    required bool fillPoints,
  }) {
    final scanning = _scanningPlayerId == player.playerId;
    final theme = Theme.of(context);
    return _fieldIconButton(
      key: ValueKey('score-scan-${player.playerId}'),
      tooltip: l10n.cardScan,
      onPressed: _scanningPlayerId == null
          ? () => _scanCards(l10n, player, fillPoints: fillPoints)
          : null,
      icon: scanning
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: theme.colorScheme.primary,
              ),
            )
          : const Icon(Icons.document_scanner_outlined),
    );
  }

  void _toggleCalculator(ScoreSessionPlayer player) {
    setState(() {
      _calculatorPlayerId = _calculatorPlayerId == player.playerId
          ? null
          : player.playerId;
    });
  }

  Widget _calculatorFieldIcon(
    AppLocalizations l10n,
    ScoreSessionPlayer player,
  ) {
    final open = _calculatorPlayerId == player.playerId;
    return _fieldIconButton(
      key: ValueKey('score-calculator-toggle-${player.playerId}'),
      tooltip: l10n.scoreCalculator,
      active: open,
      onPressed: () => _toggleCalculator(player),
      icon: Icon(open ? Icons.calculate_rounded : Icons.calculate_outlined),
    );
  }

  static const List<(String, String)> _cardTokens = [
    ('0', '0'),
    ('1', '1'),
    ('2', '2'),
    ('3', '3'),
    ('4', '4'),
    ('5', '5'),
    ('6', '6'),
    ('7', '7'),
    ('8', '8'),
    ('9', '9'),
    ('10', '10'),
    ('11', '11'),
    ('12', '12'),
    ('13!', '13!'),
    ('+2', '+2'),
    ('+4', '+4'),
    ('+6', '+6'),
    ('+8', '+8'),
    ('+10', '+10'),
    ('-2', '-2'),
    ('-4', '-4'),
    ('-6', '-6'),
    ('-8', '-8'),
    ('-10', '-10'),
    ('×2', 'x2'),
    ('÷2', '÷2'),
  ];

  void _addCardToken(String playerId, String token) {
    final controller = _cardControllers[playerId];
    if (controller == null) return;
    final current = controller.text.trim();
    controller.text = current.isEmpty
        ? token
        : current.endsWith(',')
        ? '$current $token'
        : '$current, $token';
    setState(() {});
  }

  void _removeLastCardToken(String playerId) {
    final controller = _cardControllers[playerId];
    if (controller == null) return;
    final current = controller.text.trim();
    if (current.isEmpty) return;
    final comma = current.lastIndexOf(',');
    controller.text = comma < 0 ? '' : current.substring(0, comma).trim();
    setState(() {});
  }

  void _clearCardTokens(String playerId) {
    final controller = _cardControllers[playerId];
    if (controller == null) return;
    controller.text = '';
    setState(() {});
  }

  Widget _buildCardTokenPicker(
    BuildContext context,
    AppLocalizations l10n,
    String playerId,
  ) {
    final theme = Theme.of(context);
    final controller = _cardControllers[playerId];
    final hasValue = controller != null && controller.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.scoreCardsTokensTitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (label, token) in _cardTokens)
              ActionChip(
                key: ValueKey('score-card-token-$playerId-$token'),
                label: Text(label),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onPressed: () => _addCardToken(playerId, token),
              ),
          ],
        ),
        if (hasValue) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                key: ValueKey('score-cards-backspace-$playerId'),
                onPressed: () => _removeLastCardToken(playerId),
                icon: const Icon(Icons.backspace_outlined, size: 16),
                label: Text(l10n.scoreCardsRemoveLast),
              ),
              TextButton.icon(
                key: ValueKey('score-cards-clear-$playerId'),
                onPressed: () => _clearCardTokens(playerId),
                icon: const Icon(Icons.clear, size: 16),
                label: Text(l10n.scoreCardsClear),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCardSumCard(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ScoreSessionPlayer player,
    int playerIndex,
    int total,
  ) {
    final isLastPlayer = playerIndex == _players.length - 1;
    final score = _cardScoreFor(player.playerId);
    final inputMode = widget.detail.session.cardInputMode;
    final controller = _cardControllers[player.playerId];
    final showPicker = inputMode != CardInputMode.inputOnly;
    final showInput = inputMode != CardInputMode.cardsOnly;
    return ThemeContainer(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _entryHeader(context, l10n, theme, player, total),
          const SizedBox(height: 8),
          if (showPicker) ...[
            _buildCardTokenPicker(context, l10n, player.playerId),
            const SizedBox(height: 8),
          ],
          if (showInput)
            TextField(
              key: ValueKey('score-cards-${player.playerId}'),
              controller: controller,
              autofocus:
                  inputMode == CardInputMode.inputOnly && playerIndex == 0,
              keyboardType: TextInputType.text,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: isLastPlayer
                  ? TextInputAction.done
                  : TextInputAction.next,
              inputFormatters: [_cardsFormatter],
              onChanged: (_) => setState(() {}),
              onSubmitted: isLastPlayer ? (_) => _submit(l10n) : null,
              decoration: InputDecoration(
                labelText: l10n.scoreCardsLabel,
                hintText: l10n.scoreCardsHint,
                errorText: score == null ? l10n.scoreCardsInvalid : null,
                suffixIcon: _scanFieldIcon(l10n, player, fillPoints: false),
              ),
            )
          else
            Container(
              key: ValueKey('score-cards-preview-${player.playerId}'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                (controller?.text.trim().isEmpty ?? true)
                    ? l10n.scoreCardsHint
                    : controller!.text,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: (controller?.text.trim().isEmpty ?? true)
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: score == null
                ? const SizedBox.shrink()
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (score.bust) ...[
                        Text(
                          l10n.scoreCardsBust,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        l10n.scoreRoundPreview(score.points),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.secondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerEntry(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ScoreSessionPlayer player,
    int playerIndex,
    int total,
  ) {
    if (_rule.usesCategories) {
      return _buildCategoryCard(
        context,
        l10n,
        theme,
        player,
        playerIndex,
        total,
      );
    }
    if (_rule.usesCardSum) {
      return _buildCardSumCard(
        context,
        l10n,
        theme,
        player,
        playerIndex,
        total,
      );
    }
    final players = _players;
    final isLastPlayer = playerIndex == players.length - 1;
    return ThemeContainer(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _entryHeader(context, l10n, theme, player, total),
          const SizedBox(height: 10),
          TextField(
            key: ValueKey('score-points-${player.playerId}'),
            controller: _controllers[player.playerId],
            autofocus: playerIndex == 0,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            textInputAction: isLastPlayer
                ? TextInputAction.done
                : TextInputAction.next,
            inputFormatters: [_signedIntFormatter],
            onChanged: (_) => setState(() {}),
            onSubmitted: isLastPlayer ? (_) => _submit(l10n) : null,
            decoration: InputDecoration(
              labelText: l10n.scorePoints,
              hintText: '0',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _calculatorFieldIcon(l10n, player),
                    const SizedBox(width: 6),
                    _scanFieldIcon(l10n, player, fillPoints: true),
                  ],
                ),
              ),
            ),
          ),
          if (_calculatorPlayerId == player.playerId)
            ScoreCalculatorPanel(
              playerId: player.playerId,
              initialExpression: _controllers[player.playerId]?.text ?? '',
              onClose: () => setState(() => _calculatorPlayerId = null),
              onApply: (value) {
                _controllers[player.playerId]?.text = '$value';
                setState(() => _calculatorPlayerId = null);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final players = _players;
    final totals = ScoreEngine.totals(widget.detail);
    final usesGroups = ScoreEngine.usesGroups(widget.detail);
    final groupEntries = usesGroups
        ? ScoreEngine.groupEntries(widget.detail)
              .where(
                (entry) => entry.players.any((p) => p.withdrawnRound == null),
              )
              .toList()
        : const <ScoreGroupEntry>[];
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                (MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom) *
                0.92,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      key: const ValueKey('round-entry-back'),
                      tooltip: l10n.wizardBack,
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        l10n.scoreRound(widget.detail.rounds.length + 1),
                        style: theme.textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                if (widget.detail.session.scoringRule !=
                    ScoreRule.standard) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.scoreRuleLabel(
                      widget.detail.session.scoringRule.value,
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (usesGroups)
                  for (final entry in groupEntries)
                    if (entry.groupIndex == null)
                      _buildPlayerEntry(
                        context,
                        l10n,
                        theme,
                        entry.players.single,
                        players.indexWhere(
                          (p) => p.playerId == entry.players.single.playerId,
                        ),
                        totals[entry.players.single.playerId] ?? 0,
                      )
                    else
                      Column(
                        key: ValueKey('score-round-group-${entry.groupIndex}'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.groups,
                                  size: 18,
                                  color: theme.colorScheme.secondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    l10n.scoreGroupLabel(entry.groupIndex!),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  l10n.scoreCurrentTotal(entry.total),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final player in entry.players)
                            if (player.withdrawnRound == null)
                              _buildPlayerEntry(
                                context,
                                l10n,
                                theme,
                                player,
                                players.indexWhere(
                                  (p) => p.playerId == player.playerId,
                                ),
                                totals[player.playerId] ?? 0,
                              ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                l10n.scoreGroupRoundPreview(
                                  entry.players
                                      .where((p) => p.withdrawnRound == null)
                                      .fold<int>(
                                        0,
                                        (sum, player) =>
                                            sum + _roundPreviewFor(player),
                                      ),
                                ),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.secondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                else
                  for (var i = 0; i < players.length; i++)
                    _buildPlayerEntry(
                      context,
                      l10n,
                      theme,
                      players[i],
                      i,
                      totals[players[i].playerId] ?? 0,
                    ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        key: const ValueKey('round-entry-cancel'),
                        label: l10n.cancel,
                        isSecondary: true,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Equal flex: 1:2 squeezed "Cancelar" into
                    // "Cancela/r" on the round-entry sheet (print
                    // 1 Jan 2027).
                    Expanded(
                      child: AppButton(
                        label: l10n.scoreAddRound,
                        onPressed: () => _submit(l10n),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreCategoryDialog extends StatefulWidget {
  final ScoreCategory? initial;

  const _ScoreCategoryDialog({this.initial});

  @override
  State<_ScoreCategoryDialog> createState() => _ScoreCategoryDialogState();
}

class _ScoreCategoryDialogState extends State<_ScoreCategoryDialog> {
  static final _signedIntFormatter = TextInputFormatter.withFunction(
    (oldValue, newValue) =>
        RegExp(r'^-?\d*$').hasMatch(newValue.text) ? newValue : oldValue,
  );

  late final TextEditingController _nameController;
  late final TextEditingController _pointsController;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initial?.label ?? '');
    _pointsController = TextEditingController(
      text: widget.initial == null ? '' : '${widget.initial!.points}',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _pointsController.dispose();
    super.dispose();
  }

  String get _name => _nameController.text.trim();

  int? get _points {
    final value = int.tryParse(_pointsController.text.trim());
    if (value == null || value == 0) return null;
    return value;
  }

  void _submit() {
    final points = _points;
    if (_name.isEmpty || points == null) {
      setState(() => _showErrors = true);
      return;
    }
    Navigator.of(context).pop((label: _name, points: points));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('score-category-dialog'),
      title: Text(
        widget.initial == null ? l10n.scoreCustomAdd : l10n.scoreCustomEdit,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('score-category-name'),
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                if (_showErrors) setState(() {});
              },
              decoration: InputDecoration(
                labelText: l10n.scoreCustomName,
                errorText: _showErrors && _name.isEmpty
                    ? l10n.scoreCustomNameRequired
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('score-category-points'),
              controller: _pointsController,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              inputFormatters: [_signedIntFormatter],
              onChanged: (_) {
                if (_showErrors) setState(() {});
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.scoreCustomPointsPerUnit,
                hintText: l10n.scoreCustomPointsHint,
                errorText: _showErrors && _points == null
                    ? l10n.scoreCustomPointsInvalid
                    : null,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('score-category-save'),
          onPressed: _submit,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
