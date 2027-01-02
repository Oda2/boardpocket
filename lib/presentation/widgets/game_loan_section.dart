import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../providers/game_provider.dart';
import '../providers/player_provider.dart';
import 'detail_action_button.dart';

/// Loan ("Emprestado") + exit ("Já tive") management on the game
/// detail: lend with date/borrower/description, one-tap return,
/// register sold/donated, bring it back to the collection, with
/// both histories preserved — and every history record editable
/// and removable (with confirmation).
class GameLoanSection extends StatefulWidget {
  final Game game;
  final MesaRepository? repository;
  final VoidCallback? onChanged;
  const GameLoanSection({
    super.key,
    required this.game,
    this.repository,
    this.onChanged,
  });

  @override
  State<GameLoanSection> createState() => _GameLoanSectionState();
}

class _GameLoanSectionState extends State<GameLoanSection> {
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

  Future<DateTime?> _pickDate(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );

  List<Player> _players() {
    try {
      return context.read<PlayerProvider>().players;
    } catch (_) {
      return const [];
    }
  }

  /// Shared sheet chrome: safe area + scroll so the save button is
  /// always visible/clickable (print 1 Jan 2027).
  Widget _sheet({required String title, required List<Widget> children}) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          24 +
              MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _dateTile({
    required String label,
    required DateTime date,
    required ValueChanged<DateTime> onPicked,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(_date(date)),
      trailing: const Icon(Icons.calendar_month_outlined),
      onTap: () async {
        final picked = await _pickDate(date);
        if (picked != null) onPicked(picked);
      },
    );
  }

  /// Lend a game, or correct an existing loan record when
  /// [existing] is given (borrower, loan/return dates, description).
  Future<void> _loanSheet(AppLocalizations l10n, {GameLoan? existing}) async {
    final players = _players();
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
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => _sheet(
          title: existing == null ? l10n.loanLend : l10n.loanEdit,
          children: [
            if (players.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final player in players)
                    ChoiceChip(
                      key: ValueKey('loan-borrower-${player.id}'),
                      label: Text(player.name),
                      selected: playerId == player.id,
                      onSelected: (selected) => setSheetState(() {
                        playerId = selected ? player.id : null;
                        if (selected) nameController.text = player.name;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const ValueKey('loan-borrower-field'),
              controller: nameController,
              decoration: InputDecoration(
                labelText: l10n.loanBorrower,
                hintText: l10n.loanBorrowerHint,
              ),
              onChanged: (_) => setSheetState(() => playerId = null),
            ),
            const SizedBox(height: 12),
            _dateTile(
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
                _dateTile(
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
            const SizedBox(height: 20),
            SizedBox(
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
          ],
        ),
      ),
    );
    if (saved != true) return;
    final description = descController.text.trim().isEmpty
        ? null
        : descController.text.trim();
    if (existing == null) {
      await _repo.addLoan(
        GameLoan(
          id: MesaRepository.newId('loan'),
          gameId: widget.game.id,
          borrowerName: nameController.text.trim(),
          borrowerPlayerId: playerId,
          loanedAt: date,
          description: description,
          createdAt: DateTime.now(),
        ),
      );
    } else {
      await _repo.updateLoan(
        existing.copyWith(
          borrowerName: nameController.text.trim(),
          borrowerPlayerId: playerId,
          loanedAt: date,
          returnedAt: returned ? returnDate : null,
          description: description,
        ),
      );
    }
    await _refresh();
  }

  /// Register an exit, or correct an existing exit record.
  Future<void> _exitSheet(AppLocalizations l10n, {GameExit? existing}) async {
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
        builder: (context, setSheetState) => _sheet(
          title: existing == null ? l10n.formerRegisterExit : l10n.formerEdit,
          children: [
            Text(
              l10n.formerNote,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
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
            _dateTile(
              label: l10n.formerDate,
              date: date,
              onPicked: (picked) => setSheetState(() => date = picked),
            ),
            TextField(
              key: const ValueKey('former-amount-field'),
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: l10n.formerAmount),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('former-description-field'),
              controller: descController,
              decoration: InputDecoration(labelText: l10n.loanDescription),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('former-save'),
                onPressed: () => Navigator.of(sheetContext).pop(true),
                child: Text(l10n.formerSave),
              ),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final amount = double.tryParse(
      amountController.text.trim().replaceAll('.', '').replaceAll(',', '.'),
    );
    final description = descController.text.trim().isEmpty
        ? null
        : descController.text.trim();
    if (existing != null) {
      await _repo.updateExit(
        existing.copyWith(
          kind: kind,
          exitedAt: date,
          amountCents: amount == null ? null : (amount * 100).round(),
          description: description,
        ),
      );
      await _refresh();
      return;
    }
    await _repo.addExit(
      GameExit(
        id: MesaRepository.newId('exit'),
        gameId: widget.game.id,
        kind: kind,
        exitedAt: date,
        amountCents: amount == null ? null : (amount * 100).round(),
        description: description,
        createdAt: DateTime.now(),
      ),
    );
    // Out of the shelf, history preserved.
    if (!mounted) return;
    await context.read<GameProvider>().updateGame(
      widget.game.copyWith(
        isOwned: false,
        isFormer: true,
        updatedAt: DateTime.now(),
      ),
    );
    await _refresh();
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
          const SizedBox(height: 12),
          DetailActionButton(
            key: const ValueKey('former-back'),
            label: l10n.formerBack,
            icon: Icons.undo_rounded,
            primary: true,
            onPressed: _backToCollection,
          ),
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
            const SizedBox(height: 12),
            DetailActionButton(
              key: const ValueKey('loan-return'),
              label: l10n.loanReturn,
              icon: Icons.inbox_outlined,
              primary: true,
              onPressed: () async {
                await _repo.returnLoan(loan);
                await _refresh();
              },
            ),
          ] else ...[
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
