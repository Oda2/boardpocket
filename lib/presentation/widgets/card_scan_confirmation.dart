import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/components/images/adaptive_image.dart';
import '../../core/i18n/i18n.dart';
import '../../data/services/card_recognition.dart';
import '../../data/services/score_rules.dart';

/// Result chosen in the full-screen card confirmation: the edited card
/// declaration plus the selected/custom formula.
class CardScanConfirmationResult {
  final CardRecognitionResult result;
  final CardFormulaOption option;

  const CardScanConfirmationResult({
    required this.result,
    required this.option,
  });
}

enum _CardType { number, positive, negative, multiply, divide, lucky }

_CardType _typeOf(RecognizedCard card) => switch (card.kind) {
  RecognizedCardKind.number => card.lucky ? _CardType.lucky : _CardType.number,
  RecognizedCardKind.modifier =>
    card.value < 0 ? _CardType.negative : _CardType.positive,
  RecognizedCardKind.multiplier => _CardType.multiply,
  RecognizedCardKind.divider => _CardType.divide,
};

String _typeId(_CardType type) => switch (type) {
  _CardType.number => 'number',
  _CardType.positive => 'positive',
  _CardType.negative => 'negative',
  _CardType.multiply => 'multiply',
  _CardType.divide => 'divide',
  _CardType.lucky => 'lucky',
};

IconData _typeIcon(_CardType type) => switch (type) {
  _CardType.number => Icons.style_outlined,
  _CardType.positive => Icons.add_circle_outline,
  _CardType.negative => Icons.remove_circle_outline,
  _CardType.multiply => Icons.auto_awesome_outlined,
  _CardType.divide => Icons.percent_outlined,
  _CardType.lucky => Icons.star_outline,
};

/// Full-screen confirmation of a card photo: the photo itself, every
/// recognized card with editable value/type, and the formula (presets,
/// free expression, quick arithmetic and round-down) used to score it.
class CardScanConfirmationScreen extends StatefulWidget {
  final CardRecognitionResult result;
  final String? imagePath;
  final bool flipSeven;

  const CardScanConfirmationScreen({
    super.key,
    required this.result,
    required this.flipSeven,
    this.imagePath,
  });

  @override
  State<CardScanConfirmationScreen> createState() =>
      _CardScanConfirmationScreenState();
}

class _CardScanConfirmationScreenState
    extends State<CardScanConfirmationScreen> {
  late CardRecognitionResult _result;
  late final TextEditingController _formulaController;
  late final TextEditingController _quickValueController;
  int _selectedFormula = 0;
  bool _customFormula = false;
  bool _roundDown = false;

  int get _maxNumber => widget.flipSeven ? 13 : 100;

  List<CardFormulaOption> _options() =>
      _result.formulaOptions(flipSeven: widget.flipSeven);

  static bool _hasDivision(String expression) =>
      expression.contains('÷') || expression.contains('/');

  @override
  void initState() {
    super.initState();
    _result = widget.result;
    final options = _options();
    final initial = options.isEmpty ? null : options.first;
    _formulaController = TextEditingController(text: initial?.expression ?? '');
    _quickValueController = TextEditingController(text: '2');
    _roundDown = initial?.roundDown ?? false;
  }

  @override
  void dispose() {
    _formulaController.dispose();
    _quickValueController.dispose();
    super.dispose();
  }

  void _syncControllerToOptions() {
    final options = _options();
    if (options.isEmpty) {
      _formulaController.text = '';
      _selectedFormula = 0;
      _roundDown = false;
      return;
    }
    if (_selectedFormula >= options.length) _selectedFormula = 0;
    _formulaController.text = options[_selectedFormula].expression;
    _roundDown = options[_selectedFormula].roundDown;
  }

  void _afterCardMutation() {
    _customFormula = false;
    _selectedFormula = 0;
    _syncControllerToOptions();
  }

  void _updateCards(List<RecognizedCard> cards) {
    _result = CardRecognitionResult(cards: List.unmodifiable(cards));
    _afterCardMutation();
  }

  void _removeCard(int index) {
    setState(() {
      _updateCards([
        for (var i = 0; i < _result.cards.length; i++)
          if (i != index) _result.cards[i],
      ]);
    });
  }

  RecognizedCard _cardForType(RecognizedCard current, _CardType type) {
    final magnitude = current.value.abs();
    return switch (type) {
      _CardType.number => RecognizedCard(
        kind: RecognizedCardKind.number,
        value: magnitude.clamp(0, _maxNumber),
        raw: current.raw,
      ),
      _CardType.positive => RecognizedCard(
        kind: RecognizedCardKind.modifier,
        value: magnitude == 0
            ? 1
            : magnitude.clamp(1, ScoreRules.maxOperatorValue),
        raw: current.raw,
      ),
      _CardType.negative => RecognizedCard(
        kind: RecognizedCardKind.modifier,
        value: magnitude == 0
            ? -1
            : -magnitude.clamp(1, ScoreRules.maxOperatorValue),
        raw: current.raw,
      ),
      _CardType.multiply => RecognizedCard(
        kind: RecognizedCardKind.multiplier,
        value: magnitude.clamp(2, ScoreRules.maxOperatorValue),
        raw: current.raw,
      ),
      _CardType.divide => RecognizedCard(
        kind: RecognizedCardKind.divider,
        value: magnitude.clamp(2, ScoreRules.maxOperatorValue),
        raw: current.raw,
      ),
      _CardType.lucky => RecognizedCard(
        kind: RecognizedCardKind.number,
        value: 13,
        raw: current.raw,
        lucky: true,
      ),
    };
  }

  void _changeKind(int index, _CardType type) {
    setState(() {
      final cards = List<RecognizedCard>.from(_result.cards);
      cards[index] = _cardForType(cards[index], type);
      _updateCards(cards);
    });
  }

  void _adjustValue(int index, int delta) {
    setState(() {
      final cards = List<RecognizedCard>.from(_result.cards);
      final card = cards[index];
      final RecognizedCard next;
      switch (card.kind) {
        case RecognizedCardKind.number:
          final value = (card.value + delta).clamp(0, _maxNumber);
          next = RecognizedCard(
            kind: RecognizedCardKind.number,
            value: value,
            raw: card.raw,
            lucky: card.lucky && value == 13,
          );
        case RecognizedCardKind.modifier:
          final sign = card.value < 0 ? -1 : 1;
          final magnitude = card.value.abs();
          final updated = (magnitude + delta * sign).clamp(
            1,
            ScoreRules.maxOperatorValue,
          );
          next = RecognizedCard(
            kind: RecognizedCardKind.modifier,
            value: sign * updated,
            raw: card.raw,
          );
        case RecognizedCardKind.multiplier:
          next = RecognizedCard(
            kind: RecognizedCardKind.multiplier,
            value: (card.value + delta).clamp(2, ScoreRules.maxOperatorValue),
            raw: card.raw,
          );
        case RecognizedCardKind.divider:
          next = RecognizedCard(
            kind: RecognizedCardKind.divider,
            value: (card.value + delta).clamp(2, ScoreRules.maxOperatorValue),
            raw: card.raw,
          );
      }
      cards[index] = next;
      _updateCards(cards);
    });
  }

  Future<void> _openAddCardDialog() async {
    final card = await showDialog<RecognizedCard>(
      context: context,
      builder: (_) => _AddCardDialog(flipSeven: widget.flipSeven),
    );
    if (card == null || !mounted) return;
    setState(() {
      _updateCards([..._result.cards, card]);
    });
  }

  bool _cardsAreValid() {
    if (_result.cards.isEmpty) return true;
    if (widget.flipSeven) {
      return ScoreRules.scoreCards(_result.declaration) != null;
    }
    return ScoreRules.simpleCardSum(_result.declaration) != null;
  }

  CardFormulaOption? _effectiveOption(List<CardFormulaOption> options) {
    if (!_cardsAreValid()) return null;
    if (_customFormula) {
      final expression = _formulaController.text.trim();
      final points = ScoreRules.evaluateFormula(
        expression,
        roundDown: _roundDown,
      );
      if (points == null) return null;
      return CardFormulaOption(
        formula: CardFormula.standard,
        roundDown: _hasDivision(expression) && _roundDown,
        points: points,
        expression: expression,
        customFormula: expression,
      );
    }
    if (options.isEmpty) return null;
    return options[_selectedFormula.clamp(0, options.length - 1)];
  }

  String _currentExpression(List<CardFormulaOption> options) {
    if (_customFormula) return _formulaController.text.trim();
    if (options.isEmpty) return '';
    return options[_selectedFormula.clamp(0, options.length - 1)].expression;
  }

  int? get _quickValue {
    final value = int.tryParse(_quickValueController.text.trim());
    if (value == null || value < 1 || value > 9999) return null;
    return value;
  }

  void _applyQuick(String operator) {
    final value = _quickValue;
    if (value == null) return;
    final base = _currentExpression(_options()).trim();
    if (base.isEmpty) return;
    final next = '($base) $operator $value';
    setState(() {
      _formulaController.text = next;
      _formulaController.selection = TextSelection.collapsed(
        offset: next.length,
      );
      _customFormula = true;
    });
  }

  void _resetFormula() {
    setState(() {
      _customFormula = false;
      _selectedFormula = 0;
      _syncControllerToOptions();
    });
  }

  void _apply(List<CardFormulaOption> options) {
    final effective = _effectiveOption(options);
    if (effective == null) return;
    Navigator.of(context)
        .pop(CardScanConfirmationResult(result: _result, option: effective));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final score = _result.score;
    final busted = widget.flipSeven && score != null && score.bust;
    final options = _options();
    final selectedIndex = options.isEmpty
        ? 0
        : _selectedFormula.clamp(0, options.length - 1);
    final effective = _effectiveOption(options);
    final total = effective?.points;
    final currentExpression = _currentExpression(options);
    final customValid =
        !_customFormula ||
        ScoreRules.evaluateFormula(
              _formulaController.text.trim(),
              roundDown: _roundDown,
            ) !=
            null;
    final cardsValid = _cardsAreValid();
    final showFormulaEditor = !busted;
    final canQuick = currentExpression.trim().isNotEmpty && _quickValue != null;

    return Scaffold(
      key: const ValueKey('card-scan-result'),
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('card-scan-close'),
          icon: const Icon(Icons.close),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(l10n.cardScanTitle),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.imagePath != null &&
                      widget.imagePath!.isNotEmpty) ...[
                    _buildPhoto(context, l10n, theme),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    l10n.cardScanCardsTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_result.cards.isEmpty)
                    Container(
                      key: const ValueKey('card-scan-empty'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.cardScanNoCards,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.cardScanManualHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (var i = 0; i < _result.cards.length; i++)
                      _buildCardRow(context, l10n, theme, i),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const ValueKey('card-scan-add'),
                      onPressed: _openAddCardDialog,
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(l10n.cardScanAddCard),
                    ),
                  ),
                  if (busted)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        l10n.scoreCardsBust,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (widget.flipSeven && score != null && score.flipSeven)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        l10n.cardScanFlip7Bonus,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ),
                  if (!cardsValid)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        l10n.scoreCardsInvalid,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  if (showFormulaEditor) ...[
                    const SizedBox(height: 16),
                    _buildFormulaSection(
                      context,
                      l10n,
                      theme,
                      options,
                      selectedIndex,
                      currentExpression,
                      customValid,
                      canQuick,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              top: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (total != null) ...[
                Text(
                  l10n.cardScanTotal(total),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('card-scan-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      key: const ValueKey('card-scan-apply'),
                      onPressed: effective == null
                          ? null
                          : () => _apply(options),
                      child: Text(l10n.cardScanApply),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoto(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final fallback = Center(
      child: Icon(
        Icons.image_outlined,
        size: 42,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    return Container(
      key: const ValueKey('card-scan-photo'),
      height: 180,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AdaptiveImage(
            localPath: widget.imagePath,
            fit: BoxFit.contain,
            placeholder: fallback,
            errorWidget: fallback,
          ),
          Positioned(
            left: 8,
            top: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  l10n.cardScanPhoto,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardRow(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    int index,
  ) {
    final card = _result.cards[index];
    final type = _typeOf(card);
    final label = card.points == null
        ? card.kind == RecognizedCardKind.divider
              ? l10n.cardScanDivide('÷${card.value}')
              : l10n.cardScanMultiply('×${card.value}')
        : l10n.cardScanCardPoints(card.token, card.points!);
    return Container(
      key: ValueKey('card-scan-card-$index'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(6, 4, 2, 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          PopupMenuButton<_CardType>(
            key: ValueKey('card-scan-kind-$index'),
            tooltip: l10n.cardScanChangeType,
            onSelected: (value) => _changeKind(index, value),
            itemBuilder: (_) => [
              for (final option in _CardType.values)
                PopupMenuItem<_CardType>(
                  key: ValueKey('card-scan-kind-$index-${_typeId(option)}'),
                  value: option,
                  child: Row(
                    children: [
                      Icon(_typeIcon(option), size: 18),
                      const SizedBox(width: 8),
                      Flexible(child: Text(l10n.cardScanKind(_typeId(option)))),
                      if (option == type) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.check, size: 16),
                      ],
                    ],
                  ),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _typeIcon(type),
                size: 18,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          IconButton(
            key: ValueKey('card-scan-dec-$index'),
            tooltip: l10n.cardScanDecreaseValue,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: const Icon(Icons.remove, size: 18),
            onPressed: () => _adjustValue(index, -1),
          ),
          IconButton(
            key: ValueKey('card-scan-inc-$index'),
            tooltip: l10n.cardScanIncreaseValue,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: const Icon(Icons.add, size: 18),
            onPressed: () => _adjustValue(index, 1),
          ),
          IconButton(
            key: ValueKey('card-scan-remove-$index'),
            tooltip: l10n.cardScanRemoveCard,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => _removeCard(index),
          ),
        ],
      ),
    );
  }

  Widget _buildFormulaSection(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    List<CardFormulaOption> options,
    int selectedIndex,
    String currentExpression,
    bool customValid,
    bool canQuick,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.cardScanFormulaTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (options.length > 1) ...[
            const SizedBox(height: 4),
            Material(
              type: MaterialType.transparency,
              child: RadioGroup<int>(
                groupValue: _customFormula ? -1 : selectedIndex,
                onChanged: (value) {
                  final index = (value ?? 0).clamp(0, options.length - 1);
                  setState(() {
                    _selectedFormula = index;
                    _customFormula = false;
                    _roundDown = options[index].roundDown;
                    _formulaController.text = options[index].expression;
                  });
                },
                child: Column(
                  children: [
                    for (var i = 0; i < options.length; i++)
                      RadioListTile<int>(
                        key: ValueKey('card-scan-formula-$i'),
                        value: i,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${l10n.cardScanFormulaName(switch (options[i].formula) {
                            CardFormula.standard => 'standard',
                            CardFormula.modifiersFirst => 'modifiers_first',
                            CardFormula.everything => 'everything',
                          })}${_hasDivision(options[i].expression) ? ' (${options[i].roundDown ? l10n.cardScanRoundDown : l10n.cardScanRoundUp})' : ''}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        subtitle: Text(
                          '${options[i].expression} = ${options[i].points}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('card-scan-formula-field'),
            controller: _formulaController,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() => _customFormula = true),
            decoration: InputDecoration(
              labelText: l10n.cardScanCustomFormula,
              hintText: l10n.cardScanCustomHint,
              errorText: customValid ? null : l10n.cardScanCustomInvalid,
            ),
          ),
          if (_hasDivision(currentExpression))
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                key: const ValueKey('card-scan-round-down'),
                value: _roundDown,
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  l10n.cardScanRoundDown,
                  style: theme.textTheme.bodyMedium,
                ),
                onChanged: (value) => setState(() {
                  _roundDown = value ?? false;
                  _customFormula = true;
                }),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            l10n.cardScanQuickTitle,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 68,
                child: TextField(
                  key: const ValueKey('card-scan-quick-value'),
                  controller: _quickValueController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.cardScanCardValue,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _quickButton(
                      'add',
                      '+',
                      l10n.cardScanQuickAdd,
                      canQuick ? () => _applyQuick('+') : null,
                    ),
                    _quickButton(
                      'subtract',
                      '−',
                      l10n.cardScanQuickSubtract,
                      canQuick ? () => _applyQuick('-') : null,
                    ),
                    _quickButton(
                      'multiply',
                      '×',
                      l10n.cardScanQuickMultiply,
                      canQuick ? () => _applyQuick('×') : null,
                    ),
                    _quickButton(
                      'divide',
                      '÷',
                      l10n.cardScanQuickDivide,
                      canQuick ? () => _applyQuick('÷') : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_customFormula && options.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('card-scan-reset-formula'),
                onPressed: _resetFormula,
                child: Text(l10n.cardScanResetFormula),
              ),
            ),
        ],
      ),
    );
  }

  Widget _quickButton(
    String id,
    String symbol,
    String tooltip,
    VoidCallback? onPressed,
  ) {
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        key: ValueKey('card-scan-quick-$id'),
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(42, 40),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(symbol),
      ),
    );
  }
}

class _AddCardDialog extends StatefulWidget {
  final bool flipSeven;

  const _AddCardDialog({required this.flipSeven});

  @override
  State<_AddCardDialog> createState() => _AddCardDialogState();
}

class _AddCardDialogState extends State<_AddCardDialog> {
  final _valueController = TextEditingController();
  _CardType _type = _CardType.number;

  int get _maxNumber => widget.flipSeven ? 13 : 100;

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  RecognizedCard? _buildCard() {
    if (_type == _CardType.lucky) {
      return const RecognizedCard(
        kind: RecognizedCardKind.number,
        value: 13,
        raw: '13!',
        lucky: true,
      );
    }
    final value = int.tryParse(_valueController.text.trim());
    if (value == null) return null;
    return switch (_type) {
      _CardType.number =>
        value <= _maxNumber
            ? RecognizedCard(
                kind: RecognizedCardKind.number,
                value: value,
                raw: '$value',
              )
            : null,
      _CardType.positive =>
        value >= 1 && value <= ScoreRules.maxOperatorValue
            ? RecognizedCard(
                kind: RecognizedCardKind.modifier,
                value: value,
                raw: '+$value',
              )
            : null,
      _CardType.negative =>
        value >= 1 && value <= ScoreRules.maxOperatorValue
            ? RecognizedCard(
                kind: RecognizedCardKind.modifier,
                value: -value,
                raw: '-$value',
              )
            : null,
      _CardType.multiply =>
        value >= 2 && value <= ScoreRules.maxOperatorValue
            ? RecognizedCard(
                kind: RecognizedCardKind.multiplier,
                value: value,
                raw: 'x$value',
              )
            : null,
      _CardType.divide =>
        value >= 2 && value <= ScoreRules.maxOperatorValue
            ? RecognizedCard(
                kind: RecognizedCardKind.divider,
                value: value,
                raw: '÷$value',
              )
            : null,
      _CardType.lucky => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final card = _buildCard();
    return AlertDialog(
      key: const ValueKey('card-scan-add-dialog'),
      title: Text(l10n.cardScanAddCard),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.cardScanCardType, style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final type in _CardType.values)
                  ChoiceChip(
                    key: ValueKey('card-scan-add-type-${_typeId(type)}'),
                    label: Text(l10n.cardScanKind(_typeId(type))),
                    avatar: Icon(_typeIcon(type), size: 16),
                    selected: _type == type,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_type == _CardType.lucky)
              Text(
                '13!',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              TextField(
                key: const ValueKey('card-scan-add-value'),
                controller: _valueController,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (card != null) Navigator.of(context).pop(card);
                },
                decoration: InputDecoration(
                  labelText: l10n.cardScanCardValue,
                  hintText: switch (_type) {
                    _CardType.number => '0-$_maxNumber',
                    _CardType.multiply || _CardType.divide => '2-100',
                    _ => '1-100',
                  },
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
          key: const ValueKey('card-scan-add-confirm'),
          onPressed: card == null
              ? null
              : () => Navigator.of(context).pop(card),
          child: Text(l10n.cardScanAdd),
        ),
      ],
    );
  }
}
