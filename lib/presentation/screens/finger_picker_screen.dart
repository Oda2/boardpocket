import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../router/router.dart';
import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';

class FingerData {
  final int id;
  final Offset position;
  final Color color;

  FingerData({required this.id, required this.position, required this.color});

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FingerData && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

class FingerPickerScreen extends StatefulWidget {
  const FingerPickerScreen({super.key});

  @override
  State<FingerPickerScreen> createState() => _FingerPickerScreenState();
}

class _FingerPickerScreenState extends State<FingerPickerScreen>
    with TickerProviderStateMixin {
  late AnimationController _countdownController;
  late AnimationController _pulseController;
  late AnimationController _winnerController;
  int _countdown = 5;
  bool _isSelecting = false;
  final Map<int, Offset> _activePointers = {};
  final List<FingerData> _fingers = [];
  FingerData? _winner;
  final Random _random = Random();
  bool _showControls = true;
  static const int _countdownSeconds = 5;

  @override
  void initState() {
    super.initState();
    _countdownController =
        AnimationController(
          vsync: this,
          duration: Duration(seconds: _countdownSeconds),
        )..addListener(() {
          final elapsed = _countdownController.value * _countdownSeconds;
          final newCountdown = _countdownSeconds - elapsed.ceil();
          if (newCountdown != _countdown)
            setState(
              () => _countdown = newCountdown.clamp(0, _countdownSeconds),
            );
          if (_countdownController.isCompleted && _fingers.isNotEmpty)
            _selectWinner();
        });
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _winnerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }

  void _selectWinner() {
    if (_fingers.isEmpty) return;
    setState(() {
      _isSelecting = false;
      _winner = _fingers[_random.nextInt(_fingers.length)];
    });
    _winnerController.forward();
    HapticFeedback.heavyImpact();
  }

  void _startSelection(AppLocalizations l10n) {
    if (_fingers.length < 2) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.addAtLeastTwoFingers)));
      return;
    }
    setState(() {
      _isSelecting = true;
      _countdown = _countdownSeconds;
      _showControls = false;
      _winner = null;
    });
    _countdownController.forward(from: 0);
  }

  void _handlePointerDown(PointerDownEvent details) {
    if (_isSelecting || _winner != null) return;
    if (_activePointers.containsKey(details.pointer)) return;

    HapticFeedback.lightImpact();
    setState(() {
      _activePointers[details.pointer] = details.localPosition;
      _fingers.add(
        FingerData(
          id: details.pointer,
          position: details.localPosition,
          color: _getFingerColor(_fingers.length),
        ),
      );
    });
  }

  void _handlePointerMove(PointerMoveEvent details) {
    if (_winner != null) return;
    final index = _fingers.indexWhere((f) => f.id == details.pointer);
    if (index == -1) return;

    setState(() {
      _activePointers[details.pointer] = details.localPosition;
      _fingers[index] = FingerData(
        id: details.pointer,
        position: details.localPosition,
        color: _fingers[index].color,
      );
    });
  }

  void _handlePointerEnd(PointerEvent details) {
    if (!_activePointers.containsKey(details.pointer)) return;
    setState(() {
      _activePointers.remove(details.pointer);
      // A finger lifted DURING the countdown leaves the draw — it used
      // to stay in _fingers and could still be picked as the winner.
      // Before Start, tap-to-add intentionally keeps the finger marker
      // after release; once a winner exists the result stays until reset.
      if (_isSelecting && _winner == null) {
        _fingers.removeWhere((f) => f.id == details.pointer);
      }
    });
    // Not enough fingers left to draw from: cancel the countdown.
    if (_isSelecting && _winner == null && _fingers.length < 2) {
      _countdownController.stop();
      _countdownController.reset();
      setState(() {
        _isSelecting = false;
        _countdown = _countdownSeconds;
        _showControls = true;
      });
    }
  }

  void _reset() {
    _countdownController.stop();
    _countdownController.reset();
    _winnerController.reset();
    setState(() {
      _activePointers.clear();
      _fingers.clear();
      _winner = null;
      _isSelecting = false;
      _countdown = _countdownSeconds;
      _showControls = true;
    });
  }

  Color _getFingerColor(int index) => FingerPickerPalette.colorFor(index);

  @override
  void dispose() {
    _countdownController.dispose();
    _pulseController.dispose();
    _winnerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Stack(
            children: [
              FingerPickerCanvas(
                onPointerDown: _handlePointerDown,
                onPointerMove: _handlePointerMove,
                onPointerUp: _handlePointerEnd,
                onPointerCancel: _handlePointerEnd,
                child: Stack(
                  children: [
                    FingerPickerHeader(
                      title: l10n.fingerPicker,
                      subtitle: _fingers.isEmpty
                          ? l10n.tapToAddFingers
                          : '${_fingers.length} ${_fingers.length == 1 ? l10n.finger : l10n.fingers}',
                      winnerLabel: l10n.fingerWinner,
                      selectingLabel: l10n.selecting,
                      isSelecting: _isSelecting,
                      hasWinner: _winner != null,
                    ),
                    ..._fingers.map(
                      (f) => FingerPointer(
                        position: f.position,
                        color: f.color,
                        isSelected: _winner == f,
                      ),
                    ),
                    if (_isSelecting && _winner == null)
                      CountdownOverlay(
                        count: _countdown,
                        label: l10n.seconds,
                        animation: _countdownController,
                      ),
                    if (_winner != null)
                      Center(
                        child: WinnerDisplay(
                          color: _winner!.color,
                          animation: _winnerController,
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        theme.scaffoldBackgroundColor,
                        theme.scaffoldBackgroundColor.withValues(alpha: 0),
                      ],
                    ),
                  ),
                  // Stacked full-width buttons: side by side, the
                  // localized "Jogar Novamente" truncated to
                  // "Jogar Nov..." in the print. Full width never cuts.
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppButton(
                        label: _winner != null
                            ? l10n.playAgainLabel
                            : _showControls
                            ? l10n.start
                            : l10n.cancel,
                        icon: Icons.casino,
                        onPressed: () {
                          if (_winner != null || !_showControls) {
                            _reset();
                          } else {
                            _startSelection(l10n);
                          }
                        },
                      ),
                      if (_winner != null || !_showControls) ...[
                        const SizedBox(height: 12),
                        AppButton(
                          label: l10n.reset,
                          icon: Icons.refresh,
                          isSecondary: true,
                          onPressed: _reset,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 8,
                child: IconButton(
                  icon: Icon(Icons.close, color: theme.colorScheme.onSurface),
                  onPressed: () => context.popOrGo(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
