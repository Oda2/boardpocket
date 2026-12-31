import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/services/score_engine.dart';
import '../../data/services/score_share_server_types.dart';
import '../../data/services/score_sync_client.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';
import '../widgets/score_analysis_view.dart';

/// Guest side of a shared match: join by QR/link on the same
/// network, follow natively, suggest points, and — if the host
/// promotes this device to co-editor — launch rounds the host
/// validates. There is intentionally NO finish/abandon/undo here:
/// only the host decides the end of the match. When the host
/// finishes, the guest may save a copy into their own history.
class ScoreGuestScreen extends StatefulWidget {
  final String? initialLink;

  /// Injectable for tests.
  final ScoreSyncClient Function(String url)? clientFactory;

  const ScoreGuestScreen({super.key, this.initialLink, this.clientFactory});

  @override
  State<ScoreGuestScreen> createState() => _ScoreGuestScreenState();
}

class _ScoreGuestScreenState extends State<ScoreGuestScreen> {
  final _link = TextEditingController();
  final _suggestPoints = TextEditingController();
  final Map<String, TextEditingController> _roundFields = {};
  ScoreSyncClient? _client;
  ScoreSessionDetail? _detail;
  Map<String, Object?> _state = const {};
  String? _claimedPlayerId;
  bool _busy = false;
  bool _joined = false;
  bool _revoked = false;
  bool _savedCopy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    if (widget.initialLink != null) _link.text = widget.initialLink!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PlayerProvider>().loadPlayers();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _client?.close();
    _link.dispose();
    _suggestPoints.dispose();
    for (final c in _roundFields.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _roleLabel(AppLocalizations l10n, ScoreGuestRole role) =>
      switch (role) {
        ScoreGuestRole.viewer => l10n.scoreGuestRoleViewer,
        ScoreGuestRole.suggester => l10n.scoreGuestRoleSuggester,
        ScoreGuestRole.editor => l10n.scoreGuestRoleEditor,
      };

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _connect() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      _client?.close();
      _client =
          widget.clientFactory?.call(_link.text) ??
          ScoreSyncClient(shareUrl: _link.text);
      final state = await _client!.fetchState();
      if (!mounted) return;
      setState(() {
        _state = state;
        _detail = ScoreSyncClient.detailFromState(state);
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(l10n.scoreJoinError);
    }
  }

  Future<void> _scan() async {
    final l10n = AppLocalizations.of(context);
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(l10n.scoreJoinScan)),
          body: MobileScanner(
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                final value = barcode.rawValue;
                if (value != null && value.isNotEmpty) {
                  Navigator.of(context).pop(value);
                  return;
                }
              }
            },
          ),
        ),
      ),
    );
    if (scanned == null || !mounted) return;
    setState(() => _link.text = scanned);
    await _connect();
  }

  Future<void> _join() async {
    final l10n = AppLocalizations.of(context);
    final client = _client;
    if (client == null || _claimedPlayerId == null) return;
    setState(() => _busy = true);
    try {
      await client.join(playerId: _claimedPlayerId);
      if (!mounted) return;
      setState(() {
        _joined = true;
        _busy = false;
      });
      _startPolling();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(l10n.scoreJoinError);
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
      final client = _client;
      if (client == null || !mounted) return;
      try {
        final state = await client.fetchState();
        await client.refreshMe();
        if (!mounted) return;
        setState(() {
          _state = state;
          _detail = ScoreSyncClient.detailFromState(state);
        });
      } on ScoreSyncException catch (e) {
        if (e.error == 'guest_revoked' && mounted) {
          _poll?.cancel();
          setState(() => _revoked = true);
        }
      } catch (_) {
        // Host briefly unreachable: keep last state, retry next tick.
      }
    });
  }

  Future<void> _suggest() async {
    final l10n = AppLocalizations.of(context);
    final client = _client;
    final detail = _detail;
    final points = int.tryParse(_suggestPoints.text.trim());
    if (client == null || detail == null || points == null) {
      _snack(l10n.scoreSharePageSuggestError);
      return;
    }
    try {
      await client.suggest(
        playerId: _claimedPlayerId!,
        points: points,
        round: detail.rounds.length + 1,
      );
      _suggestPoints.clear();
      _snack(l10n.scoreSharePageSuggestSent);
    } on ScoreSyncException catch (e) {
      _snack(
        e.error == 'stale_round'
            ? l10n.scoreGuestStaleRound
            : l10n.scoreSharePageSuggestError,
      );
    }
  }

  Future<void> _launchRound() async {
    final l10n = AppLocalizations.of(context);
    final client = _client;
    final detail = _detail;
    if (client == null || detail == null) return;
    final entries = <String, int>{};
    for (final player in detail.players) {
      final text = _roundFields[player.playerId]?.text.trim() ?? '';
      entries[player.playerId] = text.isEmpty ? 0 : int.tryParse(text) ?? 0;
    }
    setState(() => _busy = true);
    try {
      await client.launchRound(
        round: detail.rounds.length + 1,
        entries: entries,
      );
      for (final c in _roundFields.values) {
        c.clear();
      }
      final state = await client.fetchState();
      if (!mounted) return;
      setState(() {
        _state = state;
        _detail = ScoreSyncClient.detailFromState(state);
        _busy = false;
      });
      _snack(l10n.scoreGuestRoundLaunched);
    } on ScoreSyncException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(
        e.error == 'stale_round'
            ? l10n.scoreGuestStaleRound
            : l10n.scoreJoinError,
      );
    }
  }

  /// Save-a-copy with people mapping: each roster player maps to a
  /// person on this device or is imported as a new person.
  Future<void> _saveCopy() async {
    final l10n = AppLocalizations.of(context);
    final detail = _detail;
    if (detail == null || detail.session.status != 'finished') return;
    final people = context.read<PlayerProvider>().players;
    final mapping = <String, String?>{
      for (final p in detail.players)
        p.playerId: people
            .where(
              (person) =>
                  person.name.trim().toLowerCase() ==
                  p.playerName.trim().toLowerCase(),
            )
            .map((person) => person.id)
            .firstOrNull,
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.scoreGuestMapPeople),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final player in detail.players)
                  Row(
                    children: [
                      Expanded(child: Text(player.playerName)),
                      DropdownButton<String?>(
                        value: mapping[player.playerId],
                        hint: Text(l10n.scoreGuestImportNew),
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(l10n.scoreGuestImportNew),
                          ),
                          for (final person in people)
                            DropdownMenuItem<String?>(
                              value: person.id,
                              child: Text(person.name),
                            ),
                        ],
                        onChanged: (value) => setDialogState(
                          () => mapping[player.playerId] = value,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const ValueKey('score-guest-save-copy-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.scoreGuestSaveCopy),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final playerProvider = context.read<PlayerProvider>();
      final resolved = <String, String>{};
      for (final player in detail.players) {
        final mapped = mapping[player.playerId];
        if (mapped != null) {
          resolved[player.playerId] = mapped;
        } else {
          await playerProvider.addPlayer(player.playerName);
          final created = playerProvider.players
              .where((p) => p.name == player.playerName)
              .lastOrNull;
          if (created != null) resolved[player.playerId] = created.id;
        }
      }
      if (!mounted) return;
      await context.read<ScoreProvider>().importSharedCopy(
        detail,
        playerIdMap: resolved,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _savedCopy = true;
      });
      _snack(l10n.scoreGuestSavedCopy);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(l10n.saveError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final detail = _detail;
    final guest = _client?.guest;
    final finished = detail?.session.status == 'finished';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scoreJoinTitle)),
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (!_joined) ...[
                    Text(l10n.scoreJoinHint),
                    const SizedBox(height: 16),
                    TextField(
                      key: const ValueKey('score-join-link'),
                      controller: _link,
                      decoration: InputDecoration(
                        labelText: l10n.scoreJoinLink,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('score-join-scan'),
                            onPressed: _busy ? null : _scan,
                            icon: const Icon(Icons.qr_code_scanner),
                            label: Text(l10n.scoreJoinScan),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            key: const ValueKey('score-join-connect'),
                            onPressed: _busy ? null : _connect,
                            child: Text(l10n.scoreJoinConnect),
                          ),
                        ),
                      ],
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 24),
                      Text(
                        detail.session.gameTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(l10n.scoreJoinWho),
                      Material(
                        type: MaterialType.transparency,
                        child: RadioGroup<String>(
                          groupValue: _claimedPlayerId,
                          onChanged: (value) =>
                              setState(() => _claimedPlayerId = value),
                          child: Column(
                            children: [
                              for (final player in detail.players)
                                RadioListTile<String>(
                                  value: player.playerId,
                                  title: Text(player.playerName),
                                ),
                            ],
                          ),
                        ),
                      ),
                      FilledButton(
                        key: const ValueKey('score-join-enter'),
                        onPressed: (_busy || _claimedPlayerId == null)
                            ? null
                            : _join,
                        child: Text(l10n.scoreJoinEnter),
                      ),
                    ],
                  ] else if (detail != null) ...[
                    Text(
                      detail.session.gameTitle,
                      style: theme.textTheme.headlineSmall,
                    ),
                    if (guest != null)
                      Text(
                        l10n.scoreGuestYouAre(
                          guest.playerName ?? guest.label,
                          _roleLabel(l10n, guest.role),
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    Text(
                      finished
                          ? l10n.scoreSharePageFinished
                          : '${l10n.scoreSharePageRound.replaceAll('{round}', '${detail.rounds.length + 1}')} · ${l10n.scoreGuestHostDecides}',
                    ),
                    if (_revoked) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.scoreGuestRevoked,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _standings(context, detail),
                    if (detail.rounds.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      ScoreAnalysisView(detail: detail),
                    ],
                    if (!finished && !_revoked && guest != null) ...[
                      if (guest.role == ScoreGuestRole.suggester) ...[
                        const SizedBox(height: 20),
                        Text(
                          l10n.scoreSharePageSuggestTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const ValueKey('score-guest-suggest'),
                                controller: _suggestPoints,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      signed: true,
                                    ),
                                decoration: InputDecoration(
                                  labelText: l10n.scoreSharePageSuggestPoints,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            FilledButton(
                              key: const ValueKey('score-guest-suggest-send'),
                              onPressed: _suggest,
                              child: Text(l10n.scoreSharePageSuggestSend),
                            ),
                          ],
                        ),
                      ],
                      if (guest.role == ScoreGuestRole.editor) ...[
                        const SizedBox(height: 20),
                        Text(
                          l10n.scoreGuestLaunchRound,
                          style: theme.textTheme.titleMedium,
                        ),
                        for (final player in detail.players)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: TextField(
                              key: ValueKey(
                                'score-guest-round-${player.playerId}',
                              ),
                              controller: _roundFields.putIfAbsent(
                                player.playerId,
                                TextEditingController.new,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    signed: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: player.playerName,
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        FilledButton(
                          key: const ValueKey('score-guest-launch'),
                          onPressed: _busy ? null : _launchRound,
                          child: Text(l10n.scoreGuestLaunchRound),
                        ),
                      ],
                    ],
                    if (finished && !_savedCopy) ...[
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        key: const ValueKey('score-guest-save-copy'),
                        onPressed: _busy ? null : _saveCopy,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(l10n.scoreGuestSaveCopy),
                      ),
                    ],
                    const SizedBox(height: 12),
                    OutlinedButton(
                      key: const ValueKey('score-guest-leave'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(l10n.scoreGuestLeave),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _standings(BuildContext context, ScoreSessionDetail detail) {
    final l10n = AppLocalizations.of(context);
    final totals = ScoreEngine.totals(detail);
    final standings = ScoreEngine.standings(detail);
    final placements = ScoreEngine.placements(detail);
    final roster = (_state['roster'] as List?) ?? const [];
    String? emojiFor(String id) {
      for (final raw in roster) {
        if (raw is Map && raw['id'] == id) {
          return raw['avatarEmoji']?.toString();
        }
      }
      return null;
    }

    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          for (var i = 0; i < standings.length; i++)
            Card(
              child: ListTile(
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ScoreEngine.isWithdrawn(standings[i])
                          ? '—'
                          : '${placements[standings[i].playerId] ?? i + 1}',
                    ),
                    const SizedBox(width: 10),
                    PersonAvatar(
                      name: standings[i].playerName,
                      avatar: emojiFor(standings[i].playerId),
                      radius: 18,
                    ),
                  ],
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        standings[i].playerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (ScoreEngine.isWithdrawn(standings[i])) ...[
                      const SizedBox(width: 6),
                      Text(
                        l10n.scoreWithdrew,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                trailing: Text(
                  '${totals[standings[i].playerId] ?? 0}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
