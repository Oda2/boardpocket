import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../../data/services/calendar_invite_service.dart';
import '../providers/game_provider.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';
import 'score_screen.dart';

/// Scheduled game nights: plan with optional game, date/time,
/// duration, place and guests; share an `.ics` calendar file
/// (Google Calendar / iPhone) or a WhatsApp-ready text; start the
/// match with game and people already filled in.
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

  Future<void> _shareText(AppLocalizations l10n, ScheduledMatch match) async {
    await SharePlus.instance.share(
      ShareParams(
        text: _invite.buildShareText(
          match,
          title: _title(l10n, match),
          whenLabel: l10n.scheduleWhen,
          whenText: _when(match),
          whereLabel: l10n.scheduleWhere,
          whoLabel: l10n.scheduleWho,
        ),
        subject: _title(l10n, match),
      ),
    );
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

  Future<void> _create(AppLocalizations l10n) async {
    final games = context.read<GameProvider>().games;
    final players = context.read<PlayerProvider>().players;
    Game? game;
    var date = DateTime.now().add(const Duration(days: 1));
    var time = const TimeOfDay(hour: 19, minute: 0);
    var duration = 120;
    final selected = <String>{};
    final locationController = TextEditingController();
    final notesController = TextEditingController();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            8,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.scheduleNew,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<Game?>(
                  key: const ValueKey('schedule-game-field'),
                  initialValue: game,
                  decoration: InputDecoration(
                    labelText: l10n.scheduleGameOptional,
                  ),
                  items: [
                    DropdownMenuItem<Game?>(
                      value: null,
                      child: Text(l10n.scheduleNoGame),
                    ),
                    for (final item in games)
                      DropdownMenuItem<Game?>(
                        value: item,
                        child: Text(item.title),
                      ),
                  ],
                  onChanged: (value) => setSheetState(() => game = value),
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
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 1),
                      ),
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
                Text(l10n.scheduleDuration),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final minutes in [60, 90, 120, 180, 240])
                      ChoiceChip(
                        key: ValueKey('schedule-duration-$minutes'),
                        label: Text(l10n.scheduleDurationMin('$minutes')),
                        selected: duration == minutes,
                        onSelected: (_) =>
                            setSheetState(() => duration = minutes),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('schedule-save'),
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                    child: Text(l10n.scheduleSave),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved != true) return;
    final chosen = [
      for (final player in players)
        if (selected.contains(player.id)) player,
    ];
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
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
              children: [
                Text(
                  l10n.scheduleUpcoming,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final match in _matches)
                  Card(
                    key: ValueKey('scheduled-${match.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            match.gameTitle.trim().isEmpty
                                ? l10n.scheduleNoGame
                                : match.gameTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_when(match)} · '
                            '${l10n.scheduleDurationMin('${match.durationMinutes}')}',
                          ),
                          if ((match.location ?? '').isNotEmpty)
                            Text('${l10n.scheduleWhere}: ${match.location}'),
                          if (match.playerNames.isNotEmpty)
                            Text(
                              '${l10n.scheduleWho}: '
                              '${match.playerNames.join(', ')}',
                            ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                key: ValueKey('schedule-start-${match.id}'),
                                onPressed: match.playerIds.isEmpty
                                    ? null
                                    : () => _start(l10n, match),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: Text(l10n.scheduleStartNow),
                              ),
                              OutlinedButton.icon(
                                key: ValueKey('schedule-ics-${match.id}'),
                                onPressed: () => _shareIcs(l10n, match),
                                icon: const Icon(Icons.event_outlined),
                                label: Text(l10n.scheduleShareCalendar),
                              ),
                              OutlinedButton.icon(
                                key: ValueKey('schedule-share-${match.id}'),
                                onPressed: () => _shareText(l10n, match),
                                icon: const Icon(Icons.share_outlined),
                                label: Text(l10n.scheduleShareText),
                              ),
                              IconButton(
                                key: ValueKey('schedule-delete-${match.id}'),
                                tooltip: l10n.scheduleDelete,
                                onPressed: () async {
                                  await _repo.deleteScheduledMatch(match.id);
                                  await _load();
                                },
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
