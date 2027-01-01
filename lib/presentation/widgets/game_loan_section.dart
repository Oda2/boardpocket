import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/i18n.dart';
import '../../data/models/models.dart';
import '../../data/repositories/mesa_repository.dart';
import '../providers/game_provider.dart';
import '../providers/player_provider.dart';

/// Loan ("Emprestado") + exit ("Já tive") management on the game
/// detail: lend with date/borrower/description, one-tap return,
/// register sold/donated, bring it back to the collection, with
/// both histories preserved.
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

  Future<void> _lend(AppLocalizations l10n) async {
    final players = _players();
    final nameController = TextEditingController();
    final descController = TextEditingController();
    var date = DateTime.now();
    String? playerId;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              8,
              24,
              // Gesture-nav safe area + keyboard: the save button was
              // clipped at the bottom edge (print 1 Jan 2027).
              24 +
                  MediaQuery.viewInsetsOf(context).bottom +
                  MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.loanLend,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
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
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.loanDate),
                  subtitle: Text(_date(date)),
                  trailing: const Icon(Icons.calendar_month_outlined),
                  onTap: () async {
                    final picked = await _pickDate(date);
                    if (picked != null) setSheetState(() => date = picked);
                  },
                ),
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
        ),
      ),
    );
    if (saved != true) return;
    await _repo.addLoan(
      GameLoan(
        id: MesaRepository.newId('loan'),
        gameId: widget.game.id,
        borrowerName: nameController.text.trim(),
        borrowerPlayerId: playerId,
        loanedAt: date,
        description: descController.text.trim().isEmpty
            ? null
            : descController.text.trim(),
        createdAt: DateTime.now(),
      ),
    );
    await _refresh();
  }

  List<Player> _players() {
    try {
      return context.read<PlayerProvider>().players;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _registerExit(AppLocalizations l10n) async {
    var kind = 'sold';
    var date = DateTime.now();
    final amountController = TextEditingController();
    final descController = TextEditingController();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              8,
              24,
              // Gesture-nav safe area + keyboard: the save button was
              // clipped at the bottom edge (print 1 Jan 2027).
              24 +
                  MediaQuery.viewInsetsOf(context).bottom +
                  MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.formerRegisterExit,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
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
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.formerDate),
                  subtitle: Text(_date(date)),
                  trailing: const Icon(Icons.calendar_month_outlined),
                  onTap: () async {
                    final picked = await _pickDate(date);
                    if (picked != null) setSheetState(() => date = picked);
                  },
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
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final amount = double.tryParse(
      amountController.text.trim().replaceAll('.', '').replaceAll(',', '.'),
    );
    await _repo.addExit(
      GameExit(
        id: MesaRepository.newId('exit'),
        gameId: widget.game.id,
        kind: kind,
        exitedAt: date,
        amountCents: amount == null ? null : (amount * 100).round(),
        description: descController.text.trim().isEmpty
            ? null
            : descController.text.trim(),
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
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history_outlined),
            title: Text(l10n.formerCategory),
            subtitle: Text(
              l10n.formerSince(
                _kindLabel(l10n, exit.kind),
                _date(exit.exitedAt),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('former-back'),
              onPressed: _backToCollection,
              icon: const Icon(Icons.undo_rounded),
              label: Text(l10n.formerBack),
            ),
          ),
        ] else if (widget.game.isOwned) ...[
          if (loan != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.outbox_outlined),
              title: Text(l10n.loanCategory),
              subtitle: Text(
                [
                  l10n.loanActiveSince(loan.borrowerName, _date(loan.loanedAt)),
                  if ((loan.description ?? '').isNotEmpty) loan.description!,
                ].join('\n'),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('loan-return'),
                onPressed: () async {
                  await _repo.returnLoan(loan);
                  await _refresh();
                },
                icon: const Icon(Icons.inbox_outlined),
                label: Text(l10n.loanReturn),
              ),
            ),
          ] else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('loan-lend'),
                  onPressed: () => _lend(l10n),
                  icon: const Icon(Icons.outbox_outlined, size: 18),
                  label: Text(l10n.loanLend),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('former-register'),
                  onPressed: () => _registerExit(l10n),
                  icon: const Icon(Icons.history_outlined, size: 18),
                  label: Text(l10n.formerRegisterExit),
                ),
              ],
            ),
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
                  item.isActive
                      ? l10n.loanActiveSince(
                          item.borrowerName,
                          _date(item.loanedAt),
                        )
                      : l10n.loanReturnedOn(_date(item.returnedAt!)),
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
              ),
          ]),
        ],
      ],
    );
  }
}
