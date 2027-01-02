import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../providers/game_provider.dart';
import '../../core/components/person_avatar.dart';
import '../providers/player_provider.dart';
import 'keyboard_aware_sheet.dart';
import 'detail_action_button.dart';
import 'selection_tile.dart';

/// Loan ("Emprestado") + exit ("Já tive") management on the game
/// detail: lend with date/borrower/description, one-tap return,
/// register sold/donated, bring it back to the collection, with
/// both histories preserved — and every history record editable
/// and removable (with confirmation).
class GameLoanSection extends StatefulWidget {
  final Game game;
  final MesaRepository? repository;
  final VoidCallback? onChanged;

  /// When false, only status + history render; the actions live
  /// in the detail overflow menu (print 2 Jan 2027).
  final bool showActions;
  const GameLoanSection({
    super.key,
    required this.game,
    this.repository,
    this.onChanged,
    this.showActions = true,
  });

  @override
  State<GameLoanSection> createState() => GameLoanSectionState();
}

class GameLoanSectionState extends State<GameLoanSection> {
  late final MesaRepository _repo = widget.repository ?? MesaRepository();
  List<GameLoan> _loans = const [];
  List<GameExit> _exits = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final loans = await _repo.loans(gameId: widget.game.id);
      final exits = await _repo.exits(gameId: widget.game.id);
      if (!mounted) return;
      setState(() {
        _loans = loans;
        _exits = exits;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  GameLoan? get _activeLoan {
    for (final loan in _loans) {
      if (loan.isActive) return loan;
    }
    return null;
  }

  GameExit? get _activeExit {
    for (final exit in _exits) {
      if (exit.isActive) return exit;
    }
    return null;
  }

  bool get hasActiveLoan => _activeLoan != null;
  bool get hasActiveExit => _activeExit != null;

  Future<void> lend() => _loanSheet(AppLocalizations.of(context));
  Future<void> registerExit() => _exitSheet(AppLocalizations.of(context));
  Future<void> returnActiveLoan() async {
    final loan = _activeLoan;
    if (loan == null) return;
    await _repo.returnLoan(loan);
    await _refresh();
  }

  Future<void> backToCollection() => _backToCollection();

  String _date(DateTime value) =>
      DateFormat.yMd(Localizations.localeOf(context).toString()).format(value);

  Future<void> _refresh() async {
    await _load();
    widget.onChanged?.call();
    if (mounted) {
      try {
        await context.read<GameProvider>().loadGames();
      } catch (_) {}
    }
  }

  Future<void> _loanSheet(AppLocalizations l10n, {GameLoan? existing}) async {
    final saved = await showGameLoanSheet(
      context,
      game: widget.game,
      repository: _repo,
      existing: existing,
    );
    if (saved) await _refresh();
  }

  Future<void> _exitSheet(AppLocalizations l10n, {GameExit? existing}) async {
    final saved = await showGameExitSheet(
      context,
      game: widget.game,
      repository: _repo,
      existing: existing,
    );
    if (saved) await _refresh();
  }

  Future<void> _backToCollection() async {
    final exit = _activeExit;
    if (exit != null) await _repo.markExitReturned(exit);
    if (!mounted) return;
    await context.read<GameProvider>().updateGame(
      widget.game.copyWith(
        isOwned: true,
        isFormer: false,
        updatedAt: DateTime.now(),
      ),
    );
    await _refresh();
  }

  Future<bool> _confirmDelete({
    required String title,
    required String body,
    required String deleteLabel,
    required AppLocalizations l10n,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('history-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(deleteLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _deleteLoan(AppLocalizations l10n, GameLoan loan) async {
    final confirmed = await _confirmDelete(
      title: l10n.loanDeleteTitle,
      body: l10n.loanDeleteBody,
      deleteLabel: l10n.loanDelete,
      l10n: l10n,
    );
    if (!confirmed) return;
    await _repo.deleteLoan(loan.id);
    await _refresh();
  }

  Future<void> _deleteExit(AppLocalizations l10n, GameExit exit) async {
    final confirmed = await _confirmDelete(
      title: l10n.formerDeleteTitle,
      body: l10n.formerDeleteBody,
      deleteLabel: l10n.formerDelete,
      l10n: l10n,
    );
    if (!confirmed) return;
    await _repo.deleteExit(exit.id);
    await _refresh();
  }

  String _kindLabel(AppLocalizations l10n, String kind) => switch (kind) {
    'donated' => l10n.formerKindDonated,
    'other' => l10n.formerKindOther,
    _ => l10n.formerKindSold,
  };

  /// History on a solid card: bare ListTiles over the illustrated
  /// background were washed out / hard to read (print 1 Jan 2027).
  Widget _historyCard(String title, List<Widget> children) {
    return Card(
      key: ValueKey('history-card-$title'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _recordMenu({
    required String idPrefix,
    required String editLabel,
    required String deleteLabel,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return PopupMenuButton<String>(
      key: ValueKey('$idPrefix-menu'),
      icon: const Icon(Icons.more_vert, size: 20),
      onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'edit',
          child: ListTile(
            key: ValueKey('$idPrefix-edit'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.edit_outlined, size: 18),
            title: Text(editLabel),
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: ListTile(
            key: ValueKey('$idPrefix-delete'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.delete_outline,
              size: 18,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(deleteLabel),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_loaded) return const SizedBox.shrink();
    final loan = _activeLoan;
    final exit = _activeExit;
    return Column(
      key: const ValueKey('game-loan-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (exit != null) ...[
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.history_outlined),
              title: Text(l10n.formerCategory),
              subtitle: Text(
                l10n.formerSince(
                  _kindLabel(l10n, exit.kind),
                  _date(exit.exitedAt),
                ),
              ),
            ),
          ),
          if (widget.showActions) ...[
            const SizedBox(height: 12),
            DetailActionButton(
              key: const ValueKey('former-back'),
              label: l10n.formerBack,
              icon: Icons.undo_rounded,
              primary: true,
              onPressed: _backToCollection,
            ),
          ],
        ] else if (widget.game.isOwned) ...[
          if (loan != null) ...[
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.outbox_outlined),
                title: Text(l10n.loanCategory),
                subtitle: Text(
                  [
                    l10n.loanActiveSince(
                      loan.borrowerName,
                      _date(loan.loanedAt),
                    ),
                    if ((loan.description ?? '').isNotEmpty) loan.description!,
                  ].join('\n'),
                ),
              ),
            ),
            if (widget.showActions) ...[
              const SizedBox(height: 12),
              DetailActionButton(
                key: const ValueKey('loan-return'),
                label: l10n.loanReturn,
                icon: Icons.inbox_outlined,
                primary: true,
                onPressed: returnActiveLoan,
              ),
            ],
          ] else if (widget.showActions) ...[
            DetailActionButton(
              key: const ValueKey('loan-lend'),
              label: l10n.loanLend,
              icon: Icons.outbox_outlined,
              onPressed: () => _loanSheet(l10n),
            ),
            const SizedBox(height: 12),
            DetailActionButton(
              key: const ValueKey('former-register'),
              label: l10n.formerRegisterExit,
              icon: Icons.history_outlined,
              onPressed: () => _exitSheet(l10n),
            ),
          ],
        ],
        if (_loans.isNotEmpty) ...[
          const SizedBox(height: 16),
          _historyCard(l10n.loanHistory, [
            for (final item in _loans)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  item.isActive ? Icons.outbox_outlined : Icons.inbox_outlined,
                  size: 18,
                ),
                title: Text(item.borrowerName),
                subtitle: Text(
                  [
                    item.isActive
                        ? l10n.loanActiveSince(
                            item.borrowerName,
                            _date(item.loanedAt),
                          )
                        : l10n.loanReturnedOn(_date(item.returnedAt!)),
                    if ((item.description ?? '').isNotEmpty) item.description!,
                  ].join('\n'),
                ),
                trailing: _recordMenu(
                  idPrefix: 'loan-record-${item.id}',
                  editLabel: l10n.loanEdit,
                  deleteLabel: l10n.loanDelete,
                  onEdit: () => _loanSheet(l10n, existing: item),
                  onDelete: () => _deleteLoan(l10n, item),
                ),
              ),
          ]),
        ],
        if (_exits.isNotEmpty) ...[
          const SizedBox(height: 16),
          _historyCard(l10n.formerHistory, [
            for (final item in _exits)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history_outlined, size: 18),
                title: Text(_kindLabel(l10n, item.kind)),
                subtitle: Text(
                  [
                    _date(item.exitedAt),
                    if (item.amountCents != null)
                      NumberFormat.simpleCurrency(
                        locale: Localizations.localeOf(context).toString(),
                      ).format(item.amountCents! / 100),
                    if ((item.description ?? '').isNotEmpty) item.description!,
                  ].join(' · '),
                ),
                trailing: _recordMenu(
                  idPrefix: 'exit-record-${item.id}',
                  editLabel: l10n.formerEdit,
                  deleteLabel: l10n.formerDelete,
                  onEdit: () => _exitSheet(l10n, existing: item),
                  onDelete: () => _deleteExit(l10n, item),
                ),
              ),
          ]),
        ],
      ],
    );
  }
}

List<Player> _playersOf(BuildContext context) {
  try {
    return context.read<PlayerProvider>().players;
  } catch (_) {
    return const [];
  }
}

Widget _loanDateTile(
  BuildContext context, {
  required String label,
  required DateTime date,
  required ValueChanged<DateTime> onPicked,
}) {
  final locale = Localizations.localeOf(context).toString();
  return ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(DateFormat.yMd(locale).format(date)),
    trailing: const Icon(Icons.calendar_month_outlined),
    onTap: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(2000),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      );
      if (picked != null) onPicked(picked);
    },
  );
}

/// Lend a game, or correct an existing loan record when
/// [existing] is given (borrower, loan/return dates, description).
Future<bool> showGameLoanSheet(
  BuildContext context, {
  required Game game,
  MesaRepository? repository,
  GameLoan? existing,
}) async {
  final l10n = AppLocalizations.of(context);
  final repo = repository ?? MesaRepository();
  final players = _playersOf(context);
  final nameController = TextEditingController(
    text: existing?.borrowerName ?? '',
  );
  final descController = TextEditingController(
    text: existing?.description ?? '',
  );
  var date = existing?.loanedAt ?? DateTime.now();
  var returned = existing != null && !existing.isActive;
  var returnDate = existing?.returnedAt ?? DateTime.now();
  String? playerId = existing?.borrowerPlayerId;
  final nameFocus = FocusNode();
  var searching = false;
  nameFocus.addListener(() {
    // Rebuild handled by the sheet's StatefulBuilder below via
    // onFocusChange on the field; listener only tracks state.
    searching = nameFocus.hasFocus;
  });
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheetState) {
        final query = nameController.text.trim().toLowerCase();
        final matches = [
          for (final player in players)
            if (query.isEmpty || player.name.toLowerCase().contains(query))
              player,
        ].take(5).toList();
        final selected = playerId == null
            ? null
            : players.where((player) => player.id == playerId).firstOrNull;
        return KeyboardAwareSheet(
          title: existing == null ? l10n.loanLend : l10n.loanEdit,
          footer: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('loan-save'),
              onPressed: () {
                if (nameController.text.trim().isEmpty) return;
                Navigator.of(sheetContext).pop(true);
              },
              child: Text(l10n.loanSave),
            ),
          ),
          children: [
            TextField(
              key: const ValueKey('loan-borrower-field'),
              controller: nameController,
              focusNode: nameFocus,
              decoration: InputDecoration(
                labelText: l10n.loanBorrower,
                hintText: l10n.loanBorrowerSearchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: nameController.text.isEmpty
                    ? null
                    : IconButton(
                        key: const ValueKey('loan-borrower-clear'),
                        icon: const Icon(Icons.clear),
                        onPressed: () => setSheetState(() {
                          nameController.clear();
                          playerId = null;
                        }),
                      ),
              ),
              onTap: () => setSheetState(() => searching = true),
              onChanged: (_) => setSheetState(() {
                playerId = null;
                searching = true;
              }),
            ),
            if (selected != null)
              SelectionTile(
                key: const ValueKey('loan-borrower-selected'),
                index: 0,
                selected: true,
                rounded: true,
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: PersonAvatar(
                  name: selected.name,
                  avatar: selected.avatar,
                  radius: 16,
                ),
                title: Text(selected.name),
                trailing: const Icon(Icons.check_circle_outline, size: 20),
              )
            else if (searching && players.isNotEmpty) ...[
              const SizedBox(height: 4),
              if (matches.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.loanBorrowerFreeName,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                for (final (index, player) in matches.indexed)
                  SelectionTile(
                    key: ValueKey('loan-borrower-${player.id}'),
                    index: index,
                    rounded: true,
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: PersonAvatar(
                      name: player.name,
                      avatar: player.avatar,
                      radius: 16,
                    ),
                    title: Text(player.name),
                    onTap: () => setSheetState(() {
                      playerId = player.id;
                      nameController.text = player.name;
                      searching = false;
                      nameFocus.unfocus();
                    }),
                  ),
            ],
            const SizedBox(height: 12),
            _loanDateTile(
              context,
              label: l10n.loanDate,
              date: date,
              onPicked: (picked) => setSheetState(() => date = picked),
            ),
            if (existing != null) ...[
              SwitchListTile(
                key: const ValueKey('loan-returned-toggle'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.loanReturnedToggle),
                value: returned,
                onChanged: (value) => setSheetState(() => returned = value),
              ),
              if (returned)
                _loanDateTile(
                  context,
                  label: l10n.loanReturnDate,
                  date: returnDate,
                  onPicked: (picked) =>
                      setSheetState(() => returnDate = picked),
                ),
            ],
            TextField(
              key: const ValueKey('loan-description-field'),
              controller: descController,
              decoration: InputDecoration(
                labelText: l10n.loanDescription,
                hintText: l10n.loanDescriptionHint,
              ),
            ),
          ],
        );
      },
    ),
  );
  // nameFocus is intentionally not disposed here: disposing
  // while the sheet exit animation rebuilds throws "FocusNode
  // used after being disposed", and a delayed dispose leaves a
  // pending timer behind.
  if (saved != true) return false;
  final description = descController.text.trim().isEmpty
      ? null
      : descController.text.trim();
  if (existing == null) {
    await repo.addLoan(
      GameLoan(
        id: MesaRepository.newId('loan'),
        gameId: game.id,
        borrowerName: nameController.text.trim(),
        borrowerPlayerId: playerId,
        loanedAt: date,
        description: description,
        createdAt: DateTime.now(),
      ),
    );
  } else {
    await repo.updateLoan(
      existing.copyWith(
        borrowerName: nameController.text.trim(),
        borrowerPlayerId: playerId,
        loanedAt: date,
        returnedAt: returned ? returnDate : null,
        description: description,
      ),
    );
  }
  if (context.mounted) {
    try {
      await context.read<GameProvider>().loadGames();
    } catch (_) {}
  }
  return true;
}

/// Register an exit, or correct an existing exit record.
Future<bool> showGameExitSheet(
  BuildContext context, {
  required Game game,
  MesaRepository? repository,
  GameExit? existing,
}) async {
  final l10n = AppLocalizations.of(context);
  final repo = repository ?? MesaRepository();
  var kind = existing?.kind ?? 'sold';
  var date = existing?.exitedAt ?? DateTime.now();
  final amountController = TextEditingController(
    text: existing?.amountCents == null
        ? ''
        : (existing!.amountCents! / 100)
              .toStringAsFixed(2)
              .replaceAll('.', ','),
  );
  final descController = TextEditingController(
    text: existing?.description ?? '',
  );
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheetState) => KeyboardAwareSheet(
        title: existing == null ? l10n.formerRegisterExit : l10n.formerEdit,
        footer: SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey('former-save'),
            onPressed: () => Navigator.of(sheetContext).pop(true),
            child: Text(l10n.formerSave),
          ),
        ),
        children: [
          Text(l10n.formerNote, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          Text(l10n.formerKind),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in [
                ('sold', l10n.formerKindSold),
                ('donated', l10n.formerKindDonated),
                ('other', l10n.formerKindOther),
              ])
                ChoiceChip(
                  key: ValueKey('former-kind-$value'),
                  label: Text(label),
                  selected: kind == value,
                  onSelected: (_) => setSheetState(() => kind = value),
                ),
            ],
          ),
          _loanDateTile(
            context,
            label: l10n.formerDate,
            date: date,
            onPicked: (picked) => setSheetState(() => date = picked),
          ),
          TextField(
            key: const ValueKey('former-amount-field'),
            controller: amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.formerAmount),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('former-description-field'),
            controller: descController,
            decoration: InputDecoration(labelText: l10n.loanDescription),
          ),
        ],
      ),
    ),
  );
  if (saved != true || !context.mounted) return false;
  final amount = double.tryParse(
    amountController.text.trim().replaceAll('.', '').replaceAll(',', '.'),
  );
  final description = descController.text.trim().isEmpty
      ? null
      : descController.text.trim();
  if (existing != null) {
    await repo.updateExit(
      existing.copyWith(
        kind: kind,
        exitedAt: date,
        amountCents: amount == null ? null : (amount * 100).round(),
        description: description,
      ),
    );
    if (context.mounted) {
      try {
        await context.read<GameProvider>().loadGames();
      } catch (_) {}
    }
    return true;
  }
  await repo.addExit(
    GameExit(
      id: MesaRepository.newId('exit'),
      gameId: game.id,
      kind: kind,
      exitedAt: date,
      amountCents: amount == null ? null : (amount * 100).round(),
      description: description,
      createdAt: DateTime.now(),
    ),
  );
  // Out of the shelf, history preserved.
  if (!context.mounted) return true;
  await context.read<GameProvider>().updateGame(
    game.copyWith(isOwned: false, isFormer: true, updatedAt: DateTime.now()),
  );
  if (context.mounted) {
    try {
      await context.read<GameProvider>().loadGames();
    } catch (_) {}
  }
  return true;
}
