import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/services/cover_storage_service.dart';
import '../../data/services/person_avatar_service.dart';
import '../../data/services/player_stats.dart';
import '../providers/player_provider.dart';
import '../providers/score_provider.dart';
import 'score_screen.dart';

/// Initial-letter avatar in the game-box palette. No photo/color is
/// stored for a person; the color is derived from the name so the
/// same person always wears the same meeple color.
class PersonAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final String? avatar;
  final VoidCallback? onTap;

  const PersonAvatar({
    super.key,
    required this.name,
    this.radius = 20,
    this.avatar,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final backgrounds = [
      scheme.primaryContainer,
      scheme.secondaryContainer,
      scheme.tertiaryContainer,
      scheme.errorContainer,
    ];
    final foregrounds = [
      scheme.onPrimaryContainer,
      scheme.onSecondaryContainer,
      scheme.onTertiaryContainer,
      scheme.onErrorContainer,
    ];
    final trimmed = name.trim();
    final index = trimmed.isEmpty
        ? 0
        : trimmed.codeUnits.fold<int>(0, (sum, unit) => sum + unit) %
              backgrounds.length;
    final avatarValue = avatar?.trim();
    final hasAvatar = avatarValue != null && avatarValue.isNotEmpty;
    final size = radius * 2;
    final content = SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: ColoredBox(
          color: backgrounds[index],
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Text(
                  trimmed.isEmpty
                      ? '?'
                      : trimmed.characters.first.toUpperCase(),
                  style: TextStyle(
                    color: foregrounds[index],
                    fontSize: radius * 0.85,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (hasAvatar)
                // Initial stays underneath while the photo/icon loads
                // or when an offline remote icon cannot be fetched.
                AdaptiveImage(
                  localPath: avatarValue,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  placeholder: const SizedBox.expand(),
                  errorWidget: const SizedBox.expand(),
                ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).changePhoto,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: content,
      ),
    );
  }
}

enum _AvatarAction { random, gallery, camera, remove }

/// Opens the person photo picker: a fresh Robohash icon, a gallery
/// image, a camera photo or clearing the current avatar.
Future<void> showPersonPhotoPicker(BuildContext context, Player player) async {
  final l10n = AppLocalizations.of(context);
  final provider = context.read<PlayerProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final action = await showModalBottomSheet<_AvatarAction>(
    context: context,
    builder: (sheetContext) {
      final sheetL10n = AppLocalizations.of(sheetContext);
      final hasPhoto = player.avatar?.trim().isNotEmpty ?? false;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                sheetL10n.personPhotoTitle,
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.casino_outlined),
              title: Text(sheetL10n.randomIcon),
              onTap: () => Navigator.of(sheetContext).pop(_AvatarAction.random),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(sheetL10n.chooseFromGallery),
              onTap: () =>
                  Navigator.of(sheetContext).pop(_AvatarAction.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(sheetL10n.takePhoto),
              onTap: () => Navigator.of(sheetContext).pop(_AvatarAction.camera),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(sheetL10n.removePhoto),
                onTap: () =>
                    Navigator.of(sheetContext).pop(_AvatarAction.remove),
              ),
          ],
        ),
      );
    },
  );
  if (action == null) return;
  try {
    String? avatar;
    switch (action) {
      case _AvatarAction.random:
        avatar = await PersonAvatarService.randomAvatar();
      case _AvatarAction.gallery:
        final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 512,
          maxHeight: 512,
          imageQuality: 85,
        );
        if (picked == null) return;
        avatar = await CoverStorageService().persistPickedAvatar(picked);
      case _AvatarAction.camera:
        final picked = await ImagePicker().pickImage(
          source: ImageSource.camera,
          maxWidth: 512,
          maxHeight: 512,
          imageQuality: 85,
        );
        if (picked == null) return;
        avatar = await CoverStorageService().persistPickedAvatar(picked);
      case _AvatarAction.remove:
        avatar = null;
    }
    await provider.setAvatar(player, avatar);
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
  }
}

Widget _youBadge(BuildContext context) {
  final l10n = AppLocalizations.of(context);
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

/// Rename dialog shared by the wizard, the people list and the
/// profile. Past matches keep the name snapshot from their day.
Future<void> showEditPersonDialog(BuildContext context, Player player) async {
  final l10n = AppLocalizations.of(context);
  final provider = context.read<PlayerProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _EditPersonDialog(initialName: player.name),
  );
  if (name == null || name.trim().isEmpty) return;
  try {
    await provider.renamePlayer(player, name);
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
  }
}

/// Owns its controller so it is disposed with the dialog route,
/// not while the exit animation still paints the field.
class _EditPersonDialog extends StatefulWidget {
  final String initialName;

  const _EditPersonDialog({required this.initialName});

  @override
  State<_EditPersonDialog> createState() => _EditPersonDialogState();
}

class _EditPersonDialogState extends State<_EditPersonDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.editName),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.of(context).pop(value),
        decoration: InputDecoration(labelText: l10n.personName),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          icon: const Icon(Icons.save_outlined),
          label: Text(l10n.save),
        ),
      ],
    );
  }
}

/// Removal confirmation that says the history stays. Returns true
/// when the person was actually removed from the roster.
Future<bool> confirmRemovePerson(BuildContext context, Player player) async {
  final l10n = AppLocalizations.of(context);
  final provider = context.read<PlayerProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final dialogL10n = AppLocalizations.of(dialogContext);
      return AlertDialog(
        title: Text(dialogL10n.removePersonTitle(player.name)),
        content: Text(
          player.isOwner
              ? dialogL10n.removePersonOwnerBody(player.name)
              : dialogL10n.removePersonBody(player.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogL10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogL10n.removePerson),
          ),
        ],
      );
    },
  );
  if (confirmed != true) return false;
  try {
    await provider.deletePlayer(player.id);
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.deleteError)));
    return false;
  }
  messenger.showSnackBar(
    SnackBar(content: Text(l10n.personRemoved(player.name))),
  );
  return true;
}

enum _PersonAction { edit, photo, profile, remove }

/// Long-press / ⋮ actions for a person: edit name, view profile or
/// remove from the roster (history preserved).
Future<void> showPersonActions(BuildContext context, Player player) async {
  final action = await showModalBottomSheet<_PersonAction>(
    context: context,
    builder: (sheetContext) {
      final sheetL10n = AppLocalizations.of(sheetContext);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: PersonAvatar(
                name: player.name,
                avatar: player.avatar,
                radius: 18,
              ),
              title: Text(player.name),
              subtitle: player.isOwner ? Text(sheetL10n.youBadge) : null,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(sheetL10n.editName),
              onTap: () => Navigator.of(sheetContext).pop(_PersonAction.edit),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(sheetL10n.changePhoto),
              onTap: () => Navigator.of(sheetContext).pop(_PersonAction.photo),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(sheetL10n.viewProfile),
              onTap: () =>
                  Navigator.of(sheetContext).pop(_PersonAction.profile),
            ),
            ListTile(
              leading: Icon(
                Icons.person_remove_outlined,
                color: Theme.of(sheetContext).colorScheme.error,
              ),
              title: Text(
                sheetL10n.removePerson,
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
              ),
              onTap: () => Navigator.of(sheetContext).pop(_PersonAction.remove),
            ),
          ],
        ),
      );
    },
  );
  if (!context.mounted || action == null) return;
  switch (action) {
    case _PersonAction.edit:
      await showEditPersonDialog(context, player);
    case _PersonAction.photo:
      await showPersonPhotoPicker(context, player);
    case _PersonAction.profile:
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PersonProfileScreen(playerId: player.id),
        ),
      );
    case _PersonAction.remove:
      await confirmRemovePerson(context, player);
  }
}

/// Roster management: everyone registered, with a one-line summary
/// from finished score matches. Tap opens the profile.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final _newPerson = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PlayerProvider>().loadPlayers();
      context.read<ScoreProvider>().loadActive();
    });
  }

  @override
  void dispose() {
    _newPerson.dispose();
    super.dispose();
  }

  Future<void> _addPerson() async {
    final name = _newPerson.text.trim();
    if (name.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<PlayerProvider>().addPlayer(name);
      _newPerson.clear();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final players = context.watch<PlayerProvider>().players;
    final history = context.watch<ScoreProvider>().history;
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.people)),
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 32),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newPerson,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _addPerson(),
                          decoration: InputDecoration(
                            labelText: l10n.addPerson,
                            prefixIcon: const Icon(Icons.person_add_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        icon: const Icon(Icons.add),
                        tooltip: l10n.addPerson,
                        onPressed: _addPerson,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (players.isEmpty)
                    Text(
                      l10n.noPlayersYet,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    )
                  else
                    for (final player in players)
                      _personTile(context, player, history),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _personTile(
    BuildContext context,
    Player player,
    List<ScoreSessionDetail> history,
  ) {
    final l10n = AppLocalizations.of(context);
    final stats = PlayerStatsCalculator.forPlayer(player.id, history);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Tooltip(
          message: l10n.changePhoto,
          child: PersonAvatar(
            name: player.name,
            avatar: player.avatar,
            onTap: () => showPersonPhotoPicker(context, player),
          ),
        ),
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
              _youBadge(context),
            ],
          ],
        ),
        subtitle: Text(
          stats.hasMatches
              ? l10n.personMatchesWins(stats.matches, stats.wins)
              : l10n.personNoMatches,
        ),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert),
          tooltip: l10n.personOptions,
          onPressed: () => showPersonActions(context, player),
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PersonProfileScreen(playerId: player.id),
          ),
        ),
        onLongPress: () => showPersonActions(context, player),
      ),
    );
  }
}

/// One person's profile: editable name, "sou eu", removal, numbers
/// from finished matches, per-game breakdown and match history.
class PersonProfileScreen extends StatefulWidget {
  final String playerId;

  const PersonProfileScreen({super.key, required this.playerId});

  @override
  State<PersonProfileScreen> createState() => _PersonProfileScreenState();
}

class _PersonProfileScreenState extends State<PersonProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PlayerProvider>().loadPlayers();
      context.read<ScoreProvider>().loadActive();
    });
  }

  Future<void> _openHistoryMatch(ScoreSession session) async {
    final score = context.read<ScoreProvider>();
    await score.open(session.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ScoreScreen(readOnly: true),
      ),
    );
    // The read-only board borrowed ScoreProvider.detail; give it
    // back so an underlying wizard does not turn into that board.
    score.clearDetail();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final players = context.watch<PlayerProvider>().players;
    final player = players.where((p) => p.id == widget.playerId).firstOrNull;
    final hPad = MediaQuery.sizeOf(context).width < 400 ? 16.0 : 24.0;

    if (player == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.people)),
        body: PaperBackground(
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.personNoMatches),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(l10n.goBack),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final history = context.watch<ScoreProvider>().history;
    final stats = PlayerStatsCalculator.forPlayer(player.id, history);
    final dateFormat = DateFormat.yMd(l10n.locale.toLanguageTag());

    return Scaffold(
      appBar: AppBar(title: Text(l10n.viewProfile)),
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 32),
                children: [
                  Row(
                    children: [
                      Tooltip(
                        message: l10n.changePhoto,
                        child: PersonAvatar(
                          name: player.name,
                          avatar: player.avatar,
                          radius: 32,
                          onTap: () => showPersonPhotoPicker(context, player),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    player.name,
                                    style: theme.textTheme.headlineSmall,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (player.isOwner) ...[
                                  const SizedBox(width: 8),
                                  _youBadge(context),
                                ],
                              ],
                            ),
                            if (stats.hasMatches)
                              Text(
                                l10n.personMatchesWins(
                                  stats.matches,
                                  stats.wins,
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: l10n.editName,
                        onPressed: () => showEditPersonDialog(context, player),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: SwitchListTile(
                      title: Text(l10n.thisIsMe),
                      subtitle: Text(l10n.thisIsMeDesc),
                      value: player.isOwner,
                      onChanged: (value) async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await context.read<PlayerProvider>().setOwner(
                            player,
                            value,
                          );
                        } catch (_) {
                          messenger.showSnackBar(
                            SnackBar(content: Text(l10n.saveError)),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!stats.hasMatches)
                    ThemeContainer(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.scoreboard_outlined,
                            color: theme.colorScheme.secondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(l10n.profileEmpty)),
                        ],
                      ),
                    )
                  else ...[
                    _statsGrid(context, stats),
                    const SizedBox(height: 24),
                    Text(
                      l10n.profileByGame,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final game in stats.byGame)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.casino_outlined),
                          title: Text(game.title),
                          subtitle: Text(
                            l10n.profileGameLine(
                              game.matches,
                              game.wins,
                              game.bestScore,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.profileHistory,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final entry in stats.history)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(
                              entry.placement == null
                                  ? '–'
                                  : '${entry.placement}',
                            ),
                          ),
                          title: Text(entry.session.gameTitle),
                          subtitle: Text(
                            [
                              dateFormat.format(entry.date),
                              if (entry.placement != null)
                                l10n.placementLabel(entry.placement!),
                              l10n.pointsLabel(entry.total),
                            ].join(' · '),
                          ),
                          trailing: entry.won
                              ? Icon(
                                  Icons.emoji_events,
                                  color: theme.colorScheme.tertiary,
                                )
                              : const Icon(Icons.chevron_right),
                          onTap: () => _openHistoryMatch(entry.session),
                        ),
                      ),
                  ],
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.person_remove_outlined),
                    label: Text(l10n.removePerson),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                      side: BorderSide(color: theme.colorScheme.error),
                    ),
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      final removed = await confirmRemovePerson(
                        context,
                        player,
                      );
                      if (removed && mounted) navigator.maybePop();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statsGrid(BuildContext context, PlayerStats stats) {
    final l10n = AppLocalizations.of(context);
    final winRate = stats.winRate;
    final average = stats.averageScore;
    final items = <(String, String)>[
      (l10n.profileMatches, '${stats.matches}'),
      (l10n.wins, '${stats.wins}'),
      (
        l10n.profileWinRate,
        winRate == null ? '–' : '${(winRate * 100).round()}%',
      ),
      (l10n.profilePodiums, '${stats.podiums}'),
      (l10n.profileBestScore, '${stats.bestScore ?? 0}'),
      (
        l10n.profileAverage,
        average == null
            ? '–'
            : average == average.roundToDouble()
            ? '${average.round()}'
            : average.toStringAsFixed(1),
      ),
      (l10n.profileStreak, '${stats.currentWinStreak}'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 360 ? 2 : 3;
        final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, value) in items)
              SizedBox(
                width: width,
                child: ThemeContainer(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
