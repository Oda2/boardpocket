import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../../data/services/calendar_invite_service.dart';
import '../providers/game_provider.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';
import '../widgets/keyboard_aware_sheet.dart';
import '../widgets/selection_tile.dart';
import 'score_screen.dart';

/// Scheduled game nights: plan with optional game, date/time,
/// duration, place and guests; share an `.ics` calendar file
/// (Google Calendar / iPhone) or a text invite via WhatsApp/Telegram
/// or the system share sheet; start the match with game and people
/// already filled in.
class ScheduledMatchesScreen extends StatefulWidget {
  final MesaRepository? repository;
  const ScheduledMatchesScreen({super.key, this.repository});

  @override
  State<ScheduledMatchesScreen> createState() => _ScheduledMatchesScreenState();
}

class _ScheduledMatchesScreenState extends State<ScheduledMatchesScreen> {
  late final MesaRepository _repo = widget.repository ?? MesaRepository();
  final _invite = const CalendarInviteService();
  List<ScheduledMatch> _matches = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final players = context.read<PlayerProvider>();
        final games = context.read<GameProvider>();
        await players.loadPlayers();
        await games.loadGames();
      } catch (_) {}
      await _load();
    });
  }

  Future<void> _load() async {
    try {
      final matches = await _repo.scheduledMatches();
      if (!mounted) return;
      setState(() {
        _matches = matches.where((m) => m.status == 'scheduled').toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _when(ScheduledMatch match) {
    final locale = Localizations.localeOf(context).toString();
    final date = DateFormat.yMMMd(locale).format(match.scheduledAt);
    final time = DateFormat.Hm(locale).format(match.scheduledAt);
    return '$date · $time';
  }

  String _title(AppLocalizations l10n, ScheduledMatch match) =>
      match.gameTitle.trim().isEmpty
      ? l10n.scheduleNoGame
      : l10n.scheduleInviteTitle(match.gameTitle);

  String _durationLabel(AppLocalizations l10n, ScheduledMatch match) =>
      match.durationMinutes > 0
      ? l10n.scheduleDurationMin('${match.durationMinutes}')
      : l10n.scheduleDurationFree;

  String _inviteText(AppLocalizations l10n, ScheduledMatch match) =>
      _invite.buildShareText(
        match,
        title: _title(l10n, match),
        whenLabel: l10n.scheduleWhen,
        whenText: _when(match),
        whereLabel: l10n.scheduleWhere,
        whoLabel: l10n.scheduleWho,
      );

  Future<void> _shareIcs(AppLocalizations l10n, ScheduledMatch match) async {
    final ics = _invite.buildIcs(
      match,
      title: _title(l10n, match),
      description: [
        if (match.playerNames.isNotEmpty)
          '${l10n.scheduleWho}: ${match.playerNames.join(', ')}',
        if ((match.notes ?? '').isNotEmpty) match.notes!,
      ].join('\n'),
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(ics),
            name: _invite.icsFileName(match),
            mimeType: 'text/calendar',
          ),
        ],
        subject: _title(l10n, match),
      ),
    );
  }

  Future<void> _shareMore(AppLocalizations l10n, ScheduledMatch match) async {
    await SharePlus.instance.share(
      ShareParams(text: _inviteText(l10n, match), subject: _title(l10n, match)),
    );
  }

  /// Opens the OS intent. When no app can handle it (or on web),
  /// falls back to the system share sheet so the invite still goes out.
  Future<void> _openShareIntent(
    AppLocalizations l10n,
    ScheduledMatch match,
    Uri uri,
  ) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (opened || !mounted) return;
    await _shareMore(l10n, match);
  }

  Future<void> _shareOptions(
    AppLocalizations l10n,
    ScheduledMatch match,
  ) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  l10n.scheduleShareText,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              SelectionTile(
                key: ValueKey('schedule-share-whatsapp-${match.id}'),
                index: 0,
                leading: const Icon(Icons.chat_bubble_outline),
                title: Text(l10n.scheduleShareWhatsapp),
                onTap: () => Navigator.of(sheetContext).pop('whatsapp'),
              ),
              SelectionTile(
                key: ValueKey('schedule-share-telegram-${match.id}'),
                index: 1,
                leading: const Icon(Icons.send_outlined),
                title: Text(l10n.scheduleShareTelegram),
                onTap: () => Navigator.of(sheetContext).pop('telegram'),
              ),
              SelectionTile(
                key: ValueKey('schedule-share-more-${match.id}'),
                index: 2,
                leading: const Icon(Icons.share_outlined),
                title: Text(l10n.scheduleShareMore),
                onTap: () => Navigator.of(sheetContext).pop('more'),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    final text = _inviteText(l10n, match);
    switch (choice) {
      case 'whatsapp':
        await _openShareIntent(l10n, match, _invite.whatsappUri(text));
      case 'telegram':
        await _openShareIntent(l10n, match, _invite.telegramUri(text));
      case 'more':
        await _shareMore(l10n, match);
    }
  }

  Future<void> _start(AppLocalizations l10n, ScheduledMatch match) async {
    final score = context.read<ScoreProvider>();
    final registry = context.read<PlayerProvider>().players;
    final players = <Player>[];
    for (var i = 0; i < match.playerIds.length; i++) {
      final id = match.playerIds[i];
      final found = registry.where((p) => p.id == id).firstOrNull;
      players.add(
        found ??
            Player(
              id: id,
              name: i < match.playerNames.length ? match.playerNames[i] : id,
              createdAt: DateTime.now(),
            ),
      );
    }
    if (players.isEmpty) return;
    final sessionId = await score.create(
      title: match.gameTitle.trim().isEmpty
          ? l10n.scheduleNoGame
          : match.gameTitle,
      players: players,
      mode: ScoreMode.free,
      gameId: match.gameId,
    );
    await _repo.updateScheduledMatch(
      match.copyWith(status: 'converted', sessionId: sessionId),
    );
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ScoreScreen()));
    await _load();
  }

  Future<void> _delete(ScheduledMatch match) async {
    await _repo.deleteScheduledMatch(match.id);
    await _load();
  }

  Future<void> _showCardOptions(
    AppLocalizations l10n,
    ScheduledMatch match,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  match.gameTitle.trim().isEmpty
                      ? l10n.scheduleNoGame
                      : match.gameTitle,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              SelectionTile(
                key: ValueKey('schedule-start-${match.id}'),
                index: 0,
                leading: const Icon(Icons.play_arrow_rounded),
                title: Text(l10n.scheduleStartNow),
                onTap: match.playerIds.isEmpty
                    ? null
                    : () => Navigator.of(sheetContext).pop('start'),
              ),
              SelectionTile(
                key: ValueKey('schedule-share-${match.id}'),
                index: 1,
                leading: const Icon(Icons.share_outlined),
                title: Text(l10n.scheduleShareText),
                onTap: () => Navigator.of(sheetContext).pop('share'),
              ),
              SelectionTile(
                key: ValueKey('schedule-ics-${match.id}'),
                index: 2,
                leading: const Icon(Icons.event_outlined),
                title: Text(l10n.scheduleShareCalendar),
                onTap: () => Navigator.of(sheetContext).pop('ics'),
              ),
              SelectionTile(
                key: ValueKey('schedule-delete-${match.id}'),
                index: 3,
                leading: Icon(
                  Icons.delete_outline,
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
                title: Text(
                  l10n.scheduleDelete,
                  style: TextStyle(
                    color: Theme.of(sheetContext).colorScheme.error,
                  ),
                ),
                onTap: () => Navigator.of(sheetContext).pop('delete'),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'start':
        await _start(l10n, match);
      case 'share':
        await _shareOptions(l10n, match);
      case 'ics':
        await _shareIcs(l10n, match);
      case 'delete':
        await _delete(match);
    }
  }

  int _suggestedDuration(Game? game) {
    final minutes = game?.playTime ?? 0;
    return minutes > 0 ? minutes : 120;
  }

  Future<void> _create(AppLocalizations l10n) async {
    final games = context.read<GameProvider>().games;
    final players = context.read<PlayerProvider>().players;
    Game? game;
    var date = DateTime.now().add(const Duration(days: 1));
    var time = const TimeOfDay(hour: 19, minute: 0);
    final durationController = TextEditingController(
      text: '${_suggestedDuration(game)}',
    );
    var manualDuration = false;
    final selected = <String>{};
    final locationController = TextEditingController();
    final notesController = TextEditingController();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => KeyboardAwareSheet(
          title: l10n.scheduleNew,
          footer: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('schedule-save'),
              onPressed: () => Navigator.of(sheetContext).pop(true),
              child: Text(l10n.scheduleSave),
            ),
          ),
          children: [
            DropdownButtonFormField<Game?>(
              key: const ValueKey('schedule-game-field'),
              initialValue: game,
              decoration: InputDecoration(labelText: l10n.scheduleGameOptional),
              items: [
                DropdownMenuItem<Game?>(
                  value: null,
                  child: Text(l10n.scheduleNoGame),
                ),
                for (final item in games)
                  DropdownMenuItem<Game?>(value: item, child: Text(item.title)),
              ],
              onChanged: (value) => setSheetState(() {
                game = value;
                if (!manualDuration) {
                  durationController.text = '${_suggestedDuration(value)}';
                }
              }),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.scheduleDate),
              subtitle: Text(
                DateFormat.yMMMd(Localizations.localeOf(context).toString())
                    .format(date),
              ),
              trailing: const Icon(Icons.calendar_month_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                );
                if (picked != null) setSheetState(() => date = picked);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.scheduleTime),
              subtitle: Text(time.format(context)),
              trailing: const Icon(Icons.schedule_outlined),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: time,
                );
                if (picked != null) setSheetState(() => time = picked);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('schedule-duration-field'),
              controller: durationController,
              keyboardType: TextInputType.number,
              onChanged: (_) {
                manualDuration = true;
                setSheetState(() {});
              },
              decoration: InputDecoration(
                labelText: l10n.scheduleDuration,
                suffixText: 'min',
                helperText: l10n.scheduleDurationFieldHint(
                  '${_suggestedDuration(game)}',
                ),
                helperMaxLines: 2,
                suffixIcon: IconButton(
                  key: const ValueKey('schedule-duration-free'),
                  tooltip: l10n.scheduleDurationFree,
                  icon: const Icon(Icons.all_inclusive_rounded),
                  onPressed: () {
                    manualDuration = true;
                    durationController.clear();
                    setSheetState(() {});
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('schedule-location-field'),
              controller: locationController,
              decoration: InputDecoration(
                labelText: l10n.scheduleLocation,
                hintText: l10n.scheduleLocationHint,
              ),
            ),
            const SizedBox(height: 12),
            Text(l10n.scheduleGuests),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final player in players)
                  FilterChip(
                    key: ValueKey('schedule-guest-${player.id}'),
                    label: Text(player.name),
                    selected: selected.contains(player.id),
                    onSelected: (value) => setSheetState(() {
                      if (value) {
                        selected.add(player.id);
                      } else {
                        selected.remove(player.id);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('schedule-notes-field'),
              controller: notesController,
              decoration: InputDecoration(labelText: l10n.scheduleNotes),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final chosen = [
      for (final player in players)
        if (selected.contains(player.id)) player,
    ];
    final parsedDuration = int.tryParse(durationController.text.trim());
    final duration = parsedDuration == null
        ? 0
        : parsedDuration.clamp(0, 24 * 60);
    await _repo.addScheduledMatch(
      ScheduledMatch(
        id: MesaRepository.newId('schedule'),
        gameId: game?.id,
        gameTitle: game?.title ?? '',
        scheduledAt: DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
        durationMinutes: duration,
        location: locationController.text.trim().isEmpty
            ? null
            : locationController.text.trim(),
        notes: notesController.text.trim().isEmpty
            ? null
            : notesController.text.trim(),
        playerIds: [for (final player in chosen) player.id],
        playerNames: [for (final player in chosen) player.name],
        createdAt: DateTime.now(),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mobile = MediaQuery.sizeOf(context).width < 720;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scheduleTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('schedule-new'),
        onPressed: () => _create(l10n),
        icon: const Icon(Icons.event_outlined),
        label: Text(l10n.scheduleNew),
      ),
      body: _loading
          ? const Center(child: AppLoading())
          : _matches.isEmpty
          ? EmptyState(
              icon: Icons.event_outlined,
              title: l10n.scheduleUpcoming,
              subtitle: l10n.scheduleEmpty,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  child: Text(
                    l10n.scheduleUpcoming,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                for (final match in _matches)
                  Card(
                    key: ValueKey('scheduled-${match.id}'),
                    margin: const EdgeInsets.only(bottom: 12),
                    clipBehavior: Clip.antiAlias,
                    shape: const RoundedRectangleBorder(),
                    child: InkWell(
                      onTap: mobile
                          ? () => _showCardOptions(l10n, match)
                          : null,
                      onLongPress: mobile
                          ? () => _showCardOptions(l10n, match)
                          : null,
                      child: SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      match.gameTitle.trim().isEmpty
                                          ? l10n.scheduleNoGame
                                          : match.gameTitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  if (mobile)
                                    const Icon(Icons.more_horiz_rounded),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_when(match)} · '
                                '${_durationLabel(l10n, match)}',
                              ),
                              if ((match.location ?? '').isNotEmpty)
                                Text(
                                  '${l10n.scheduleWhere}: ${match.location}',
                                ),
                              if (match.playerNames.isNotEmpty)
                                Text(
                                  '${l10n.scheduleWho}: '
                                  '${match.playerNames.join(', ')}',
                                ),
                              if (!mobile) ...[
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    FilledButton.icon(
                                      key: ValueKey(
                                        'schedule-start-${match.id}',
                                      ),
                                      onPressed: match.playerIds.isEmpty
                                          ? null
                                          : () => _start(l10n, match),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                      ),
                                      label: Text(l10n.scheduleStartNow),
                                    ),
                                    OutlinedButton.icon(
                                      key: ValueKey('schedule-ics-${match.id}'),
                                      onPressed: () => _shareIcs(l10n, match),
                                      icon: const Icon(Icons.event_outlined),
                                      label: Text(l10n.scheduleShareCalendar),
                                    ),
                                    OutlinedButton.icon(
                                      key: ValueKey(
                                        'schedule-share-${match.id}',
                                      ),
                                      onPressed: () =>
                                          _shareOptions(l10n, match),
                                      icon: const Icon(Icons.share_outlined),
                                      label: Text(l10n.scheduleShareText),
                                    ),
                                    IconButton(
                                      key: ValueKey(
                                        'schedule-delete-${match.id}',
                                      ),
                                      tooltip: l10n.scheduleDelete,
                                      onPressed: () => _delete(match),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.touch_app_outlined,
                                      size: 16,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      l10n.scheduleOptionsHint,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
