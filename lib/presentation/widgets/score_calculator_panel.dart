import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/i18n.dart';
import '../../data/services/score_calculator.dart';

/// Inline calculator shown under a player's points field in the round
/// entry sheet.
///
/// Basic mode (the default) only inserts `+`/`-` and `%`, and keeps a
/// running sequence across `=` presses (`1+1=2`, then `+1=3`, ...).
/// Advanced mode unlocks `×`, `÷`, parentheses and free-form formulas
/// with the four operations plus percentage, still previewed live.
class ScoreCalculatorPanel extends StatefulWidget {
  /// Player id used to build stable widget keys for tests.
  final String playerId;

  /// Initial expression (usually the current points field content).
  final String initialExpression;

  /// Called with the rounded result when the user taps "Use result".
  final ValueChanged<int> onApply;

  /// Closes the calculator panel without changing the points field.
  final VoidCallback onClose;

  const ScoreCalculatorPanel({
    super.key,
    required this.playerId,
    required this.onApply,
    required this.onClose,
    this.initialExpression = '',
  });

  @override
  State<ScoreCalculatorPanel> createState() => _ScoreCalculatorPanelState();
}

enum _KeyKind { digit, action, operator, equals }

class _ScoreCalculatorPanelState extends State<ScoreCalculatorPanel> {
  static final _basicInput = RegExp(r'^[0-9+\-−–%.,\s]*$');
  static final _advancedInput = RegExp(r'^[0-9+\-−–*xX×÷/%().,\s]*$');
  static final _standalonePercent = RegExp(r'^[+\-−–]?\d+(?:[.,]\d+)?\s*%$');

  late final TextEditingController _controller = TextEditingController(
    text: widget.initialExpression.trim(),
  );

  ScoreCalculatorMode _mode = ScoreCalculatorMode.basic;
  String? _history;
  String? _chainBase;
  bool _justEvaluated = false;

  bool get _advanced => _mode == ScoreCalculatorMode.advanced;

  bool get _isStandalonePercent =>
      _standalonePercent.hasMatch(_controller.text.trim());

  int? get _result => _isStandalonePercent
      ? null
      : ScoreCalculator.evaluate(_controller.text, mode: _mode);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _isOperator(String char) =>
      char == '+' || char == '-' || char == '×' || char == '÷';

  void _setText(String value) {
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    setState(() {});
  }

  void _setMode(ScoreCalculatorMode mode) {
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      _justEvaluated = false;
    });
  }

  void _onTextChanged(String value) {
    setState(() {
      if (_justEvaluated) {
        _justEvaluated = false;
        final base = _chainBase;
        final continues =
            base != null &&
            value.startsWith(base) &&
            value.length == base.length + 1 &&
            _isOperator(value[value.length - 1]);
        if (!continues) {
          _history = null;
          _chainBase = null;
        }
      } else if (_chainBase != null &&
          _history != null &&
          !value.startsWith(_chainBase!)) {
        _history = null;
        _chainBase = null;
      }
    });
  }

  void _insert(String token) {
    var text = _controller.text;
    final advancedOnly = token == '×' || token == '÷';
    if (advancedOnly && !_advanced) return;

    final isOperator = _isOperator(token);
    if (_justEvaluated) {
      if (isOperator || token == '%') {
        _justEvaluated = false;
      } else {
        text = '';
        _history = null;
        _chainBase = null;
        _justEvaluated = false;
      }
    }

    if (isOperator) {
      if (text.isEmpty) {
        if (token == '-') _setText('-');
        return;
      }
      final last = text[text.length - 1];
      if (_isOperator(last)) {
        if (text == '-' && token != '-') return;
        if (token == '-' && (last == '×' || last == '÷')) {
          _setText('$text-');
          return;
        }
        _setText('${text.substring(0, text.length - 1)}$token');
        return;
      }
      if (last == '(') {
        if (token == '-') _setText('$text-');
        return;
      }
      if (last == '.' || last == ',') return;
      _setText('$text$token');
      return;
    }

    if (token == '(') {
      if (!_advanced) return;
      final last = text.isEmpty ? '' : text[text.length - 1];
      if (last.isNotEmpty &&
          (RegExp(r'[0-9)]').hasMatch(last) || last == '%')) {
        _setText('$text×(');
      } else {
        _setText('$text(');
      }
      return;
    }

    if (token == ')') {
      if (!_advanced) return;
      if (text.isEmpty) return;
      final last = text[text.length - 1];
      if (!(RegExp(r'[0-9)]').hasMatch(last) || last == '%')) return;
      var open = 0;
      for (final char in text.split('')) {
        if (char == '(') open++;
        if (char == ')') open--;
      }
      if (open <= 0) return;
      _setText('$text)');
      return;
    }

    if (token == '%') {
      if (text.isEmpty) return;
      final last = text[text.length - 1];
      if (last == '%') return;
      if (!(RegExp(r'[0-9)]').hasMatch(last))) return;
      _setText('$text%');
      return;
    }

    if (token == '.') {
      if (text.isEmpty) {
        _setText('0.');
        return;
      }
      final last = text[text.length - 1];
      if (last == '.' || last == ',') return;
      if (last == ')' || last == '%') return;
      final segment = text.split(RegExp(r'[+\-−–*×÷xX/(),%\s]')).last;
      if (segment.contains('.') || segment.contains(',')) return;
      if (_isOperator(last) || last == '(') {
        _setText('${text}0.');
        return;
      }
      _setText('$text.');
      return;
    }

    _setText('$text$token');
  }

  void _backspace() {
    final text = _controller.text;
    if (text.isEmpty) return;
    if (_justEvaluated) {
      _justEvaluated = false;
      _history = null;
      _chainBase = null;
    } else if (_chainBase != null && text.length <= _chainBase!.length) {
      _history = null;
      _chainBase = null;
    }
    _setText(text.substring(0, text.length - 1));
  }

  void _clear() {
    _history = null;
    _chainBase = null;
    _justEvaluated = false;
    _setText('');
  }

  void _equals() {
    final expression = _controller.text.trim();
    final result = _result;
    if (result == null) return;
    if (_justEvaluated && expression == _chainBase) return;
    final base = _chainBase;
    if (base != null &&
        _history != null &&
        expression != base &&
        expression.startsWith(base)) {
      final suffix = expression.substring(base.length);
      _history = '$_history$suffix = $result';
    } else {
      _history = '$expression = $result';
    }
    _chainBase = '$result';
    _justEvaluated = true;
    _setText('$result');
  }

  void _apply() {
    final result = _result;
    if (result == null) return;
    widget.onApply(result);
  }

  Future<void> _showHelp() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          key: const ValueKey('score-calculator-help-dialog'),
          icon: Icon(
            Icons.calculate_outlined,
            color: theme.colorScheme.primary,
          ),
          title: Text(
            l10n.scoreCalculatorHelpTitle,
            textAlign: TextAlign.center,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _helpSection(
                  theme,
                  l10n.scoreCalculatorHelpBasicTitle,
                  l10n.scoreCalculatorHelpBasic,
                ),
                const SizedBox(height: 12),
                _helpSection(
                  theme,
                  l10n.scoreCalculatorHelpAdvancedTitle,
                  l10n.scoreCalculatorHelpAdvanced,
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.scoreCalculatorHelpPercentTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.scoreCalculatorHelpPercentIntro,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: .45,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.scoreCalculatorHelpPercentMultiply,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.scoreCalculatorHelpPercentAdd,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.scoreCalculatorHelpPercentSubtract,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.scoreCalculatorHelpPercentAlone,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              key: const ValueKey('score-calculator-help-close'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.scoreCalculatorHelpClose),
            ),
          ],
        );
      },
    );
  }

  Widget _helpSection(ThemeData theme, String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(body, style: theme.textTheme.bodyMedium),
      ],
    );
  }

  Color _keyBackground(ThemeData theme, _KeyKind kind) => switch (kind) {
    _KeyKind.digit => theme.colorScheme.surface,
    _KeyKind.action => theme.colorScheme.surfaceContainerHighest.withValues(
      alpha: .65,
    ),
    _KeyKind.operator => theme.colorScheme.secondaryContainer.withValues(
      alpha: .8,
    ),
    _KeyKind.equals => theme.colorScheme.primary,
  };

  Color _keyForeground(ThemeData theme, _KeyKind kind) => switch (kind) {
    _KeyKind.digit => theme.colorScheme.onSurface,
    _KeyKind.action => theme.colorScheme.onSurfaceVariant,
    _KeyKind.operator => theme.colorScheme.onSecondaryContainer,
    _KeyKind.equals => theme.colorScheme.onPrimary,
  };

  Color _keyBorder(ThemeData theme, _KeyKind kind) => switch (kind) {
    _KeyKind.digit => theme.colorScheme.outlineVariant,
    _KeyKind.action => theme.colorScheme.outlineVariant.withValues(alpha: .6),
    _KeyKind.operator => theme.colorScheme.secondary.withValues(alpha: .35),
    _KeyKind.equals => theme.colorScheme.primary,
  };

  Widget _keyButton(
    String id,
    Widget child,
    VoidCallback onPressed, {
    String? tooltip,
    _KeyKind kind = _KeyKind.digit,
  }) {
    final theme = Theme.of(context);
    final button = OutlinedButton(
      key: ValueKey('score-calculator-key-${widget.playerId}-$id'),
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: _keyForeground(theme, kind),
        backgroundColor: _keyBackground(theme, kind),
        side: BorderSide(color: _keyBorder(theme, kind)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: child,
    );
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: tooltip == null
            ? button
            : Tooltip(message: tooltip, child: button),
      ),
    );
  }

  Widget _digitKey(String digit) => _keyButton(
    digit,
    Text(digit, style: const TextStyle(fontWeight: FontWeight.w700)),
    () => _insert(digit),
  );

  Widget _operatorKey(String id, String symbol, String token) => _keyButton(
    id,
    Text(symbol, style: const TextStyle(fontWeight: FontWeight.w700)),
    () => _insert(token),
    kind: _KeyKind.operator,
  );

  Widget _iconKey(
    String id,
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
  ) => _keyButton(
    id,
    Icon(icon, size: 18),
    onPressed,
    tooltip: tooltip,
    kind: _KeyKind.action,
  );

  List<Widget> _keypadRows(AppLocalizations l10n) {
    final equals = _keyButton(
      'equals',
      const Text('=', style: TextStyle(fontWeight: FontWeight.w800)),
      _equals,
      kind: _KeyKind.equals,
    );
    final clear = _keyButton(
      'clear',
      const Text('C', style: TextStyle(fontWeight: FontWeight.w700)),
      _clear,
      tooltip: l10n.scoreCalculatorClear,
      kind: _KeyKind.action,
    );
    final backspace = _iconKey(
      'backspace',
      Icons.backspace_outlined,
      l10n.scoreCalculatorBackspace,
      _backspace,
    );
    if (!_advanced) {
      return [
        Row(children: [_digitKey('7'), _digitKey('8'), _digitKey('9'), clear]),
        Row(
          children: [_digitKey('4'), _digitKey('5'), _digitKey('6'), backspace],
        ),
        Row(
          children: [
            _digitKey('1'),
            _digitKey('2'),
            _digitKey('3'),
            _operatorKey('subtract', '−', '-'),
          ],
        ),
        Row(
          children: [
            _digitKey('0'),
            _keyButton(
              'dot',
              const Text('.', style: TextStyle(fontWeight: FontWeight.w700)),
              () => _insert('.'),
            ),
            _operatorKey('percent', '%', '%'),
            _operatorKey('add', '+', '+'),
          ],
        ),
        Row(children: [equals]),
      ];
    }
    return [
      Row(children: [_digitKey('7'), _digitKey('8'), _digitKey('9'), clear]),
      Row(
        children: [_digitKey('4'), _digitKey('5'), _digitKey('6'), backspace],
      ),
      Row(
        children: [
          _digitKey('1'),
          _digitKey('2'),
          _digitKey('3'),
          _operatorKey('divide', '÷', '÷'),
        ],
      ),
      Row(
        children: [
          _digitKey('0'),
          _keyButton(
            'dot',
            const Text('.', style: TextStyle(fontWeight: FontWeight.w700)),
            () => _insert('.'),
          ),
          _operatorKey('percent', '%', '%'),
          _operatorKey('multiply', '×', '×'),
        ],
      ),
      Row(
        children: [
          _operatorKey('open', '(', '('),
          _operatorKey('close', ')', ')'),
          _operatorKey('add', '+', '+'),
          _operatorKey('subtract', '−', '-'),
        ],
      ),
      Row(children: [equals]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final raw = _controller.text.trim();
    final standalonePercent = _isStandalonePercent;
    final result = _result;
    final invalid = raw.isNotEmpty && !standalonePercent && result == null;
    final message = raw.isEmpty
        ? '='
        : standalonePercent
        ? l10n.scoreCalculatorPercentHint
        : invalid
        ? l10n.scoreCalculatorInvalid
        : l10n.scoreCalculatorResult(result!);
    final messageColor = invalid
        ? theme.colorScheme.error
        : standalonePercent
        ? theme.colorScheme.secondary
        : theme.colorScheme.primary;
    return Container(
      key: ValueKey('score-calculator-panel-${widget.playerId}'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .32),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.calculate_outlined,
                  size: 20,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.scoreCalculatorTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('score-calculator-help-${widget.playerId}'),
                tooltip: l10n.scoreCalculatorHelp,
                onPressed: _showHelp,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                style: IconButton.styleFrom(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                ),
                iconSize: 20,
                icon: const Icon(Icons.help_outline_rounded),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: ValueKey('score-calculator-close-${widget.playerId}'),
                tooltip: l10n.scoreCalculatorClose,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                iconSize: 20,
                onPressed: widget.onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<ScoreCalculatorMode>(
            expandedInsets: EdgeInsets.zero,
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: ScoreCalculatorMode.basic,
                icon: const Icon(Icons.calculate_outlined, size: 16),
                label: Text(
                  l10n.scoreCalculatorBasic,
                  key: ValueKey('score-calculator-basic-${widget.playerId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ButtonSegment(
                value: ScoreCalculatorMode.advanced,
                icon: const Icon(Icons.functions, size: 16),
                label: Text(
                  l10n.scoreCalculatorAdvanced,
                  key: ValueKey('score-calculator-advanced-${widget.playerId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            selected: {_mode},
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: WidgetStatePropertyAll(
                theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            onSelectionChanged: (selection) => _setMode(selection.first),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.lightbulb_outline,
                size: 14,
                color: theme.colorScheme.secondary,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _advanced
                      ? l10n.scoreCalculatorAdvancedHint
                      : l10n.scoreCalculatorBasicHint,
                  key: ValueKey(
                    'score-calculator-mode-hint-${widget.playerId}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: ValueKey('score-calculator-expression-${widget.playerId}'),
            controller: _controller,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            onChanged: _onTextChanged,
            inputFormatters: [
              TextInputFormatter.withFunction(
                (oldValue, newValue) =>
                    (_advanced ? _advancedInput : _basicInput).hasMatch(
                      newValue.text,
                    )
                    ? newValue
                    : oldValue,
              ),
            ],
            decoration: InputDecoration(
              labelText: l10n.scoreCalculatorFormula,
              hintText: _advanced
                  ? l10n.scoreCalculatorHintAdvanced
                  : l10n.scoreCalculatorHintBasic,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: theme.colorScheme.secondary,
                  width: 2,
                ),
              ),
            ),
          ),
          if (_history != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: .65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _history!,
                key: ValueKey('score-calculator-history-${widget.playerId}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final resultText = Text(
                  message,
                  key: ValueKey('score-calculator-result-${widget.playerId}'),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: messageColor,
                    fontWeight: FontWeight.w800,
                  ),
                );
                final applyButton = FilledButton(
                  key: ValueKey('score-calculator-apply-${widget.playerId}'),
                  onPressed: result == null ? null : _apply,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: Text(
                    l10n.scoreCalculatorApply,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
                if (constraints.maxWidth < 230) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      resultText,
                      const SizedBox(height: 6),
                      applyButton,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: resultText),
                    const SizedBox(width: 8),
                    applyButton,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          ..._keypadRows(l10n),
        ],
      ),
    );
  }
}
