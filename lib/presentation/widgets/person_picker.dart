import 'package:material_ui/material_ui.dart';

import '../../core/components/person_avatar.dart';
import '../../core/i18n/i18n.dart';
import '../../data/models/player.dart';
import 'selection_tile.dart';

/// Result of picking a person: either a registered [playerId] or a
/// free-form [name] typed by the user (id null).
class PersonSelection {
  final String? playerId;
  final String name;

  const PersonSelection({this.playerId, required this.name});
}

/// Searchable combo field for picking a registered person. Tapping
/// opens a bottom sheet with the full registry list and a search
/// field, instead of a chip wall (which got unusable with many
/// people or on narrow phones).
class PersonPickerField extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final IconData leadingIcon;
  final Key? valueKey;
  final Key? clearKey;

  const PersonPickerField({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.onTap,
    this.onClear,
    this.leadingIcon = Icons.search,
    this.valueKey,
    this.clearKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasValue = value != null && value!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(leadingIcon, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      hasValue ? value!.trim() : hint,
                      key: valueKey,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: hasValue
                            ? theme.colorScheme.onSurface
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (hasValue && onClear != null)
                    IconButton(
                      key: clearKey,
                      tooltip: MaterialLocalizations.of(context)
                          .deleteButtonTooltip,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: onClear,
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
}

/// Opens the searchable person picker. Returns null when dismissed.
Future<PersonSelection?> showPersonPickerSheet(
  BuildContext context, {
  required String title,
  required List<Player> players,
  required String searchHint,
  String? initialName,
  String? initialPlayerId,
  String keyPrefix = 'person',
  Key? searchFieldKey,
  Key Function(Player player)? optionKeyBuilder,
  Key? freeOptionKey,
  String? freeNameHint,
}) {
  return showModalBottomSheet<PersonSelection>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _PersonPickerSheet(
      title: title,
      players: players,
      searchHint: searchHint,
      initialName: initialName,
      initialPlayerId: initialPlayerId,
      keyPrefix: keyPrefix,
      searchFieldKey: searchFieldKey,
      optionKeyBuilder: optionKeyBuilder,
      freeOptionKey: freeOptionKey,
      freeNameHint: freeNameHint,
    ),
  );
}

class _PersonPickerSheet extends StatefulWidget {
  final String title;
  final List<Player> players;
  final String searchHint;
  final String? initialName;
  final String? initialPlayerId;
  final String keyPrefix;
  final Key? searchFieldKey;
  final Key Function(Player player)? optionKeyBuilder;
  final Key? freeOptionKey;
  final String? freeNameHint;

  const _PersonPickerSheet({
    required this.title,
    required this.players,
    required this.searchHint,
    required this.initialName,
    required this.initialPlayerId,
    required this.keyPrefix,
    required this.searchFieldKey,
    required this.optionKeyBuilder,
    required this.freeOptionKey,
    required this.freeNameHint,
  });

  @override
  State<_PersonPickerSheet> createState() => _PersonPickerSheetState();
}

class _PersonPickerSheetState extends State<_PersonPickerSheet> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _isSelected(Player player) {
    if (widget.initialPlayerId != null) {
      return player.id == widget.initialPlayerId;
    }
    final name = widget.initialName?.trim().toLowerCase() ?? '';
    return name.isNotEmpty && player.name.trim().toLowerCase() == name;
  }

  void _pickTyped(String raw) {
    final name = raw.trim();
    if (name.isEmpty) return;
    final exact = widget.players
        .where((p) => p.name.trim().toLowerCase() == name.toLowerCase())
        .firstOrNull;
    Navigator.of(context).pop(
      exact != null
          ? PersonSelection(playerId: exact.id, name: exact.name)
          : PersonSelection(name: name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = _query.text.trim();
    final needle = query.toLowerCase();
    final visible = [
      for (final player in widget.players)
        if (needle.isEmpty || player.name.toLowerCase().contains(needle))
          player,
    ];
    final exactMatch =
        query.isNotEmpty &&
        widget.players.any((p) => p.name.trim().toLowerCase() == needle);
    final showFreeOption = query.isNotEmpty && !exactMatch;
    final media = MediaQuery.of(context);
    final available = media.size.height - media.viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SizedBox(
          height: (available * 0.7).clamp(220.0, media.size.height),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: Text(
                  widget.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: TextField(
                  key:
                      widget.searchFieldKey ??
                      ValueKey('${widget.keyPrefix}-search-field'),
                  controller: _query,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: _pickTyped,
                  decoration: InputDecoration(
                    hintText: widget.searchHint,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            key: ValueKey('${widget.keyPrefix}-search-clear'),
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _query.clear()),
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: [
                    if (showFreeOption)
                      SelectionTile(
                        key:
                            widget.freeOptionKey ??
                            ValueKey('${widget.keyPrefix}-free'),
                        index: 0,
                        leading: const Icon(Icons.person_outline),
                        title: Text(l10n.personUseName(query)),
                        subtitle: widget.freeNameHint == null
                            ? null
                            : Text(widget.freeNameHint!),
                        onTap: () =>
                            Navigator.of(context)
                                .pop(PersonSelection(name: query)),
                      ),
                    for (final (index, player) in visible.indexed)
                      SelectionTile(
                        key:
                            widget.optionKeyBuilder?.call(player) ??
                            ValueKey('${widget.keyPrefix}-${player.id}'),
                        index: index + (showFreeOption ? 1 : 0),
                        selected: _isSelected(player),
                        leading: PersonAvatar(
                          name: player.name,
                          avatar: player.avatar,
                          radius: 16,
                        ),
                        title: Text(player.name),
                        trailing: _isSelected(player)
                            ? const Icon(Icons.check, size: 20)
                            : null,
                        onTap: () => Navigator.of(context).pop(
                          PersonSelection(
                            playerId: player.id,
                            name: player.name,
                          ),
                        ),
                      ),
                    if (visible.isEmpty && !showFreeOption)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          l10n.personNoPlayers,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
