import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/services/shake_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../providers/providers.dart';

/// Lets the user pick which dice to roll (d4, d6, d8, d10, d12, d20, d100)
/// and see every individual result plus the total. On phones the dice can
/// also be agitated by shaking the device and are released when it stops.
class DiceRollerScreen extends StatefulWidget {
  /// Test seam: injects fake acceleration samples without the plugin.
  final ShakeSource? shakeSource;

  const DiceRollerScreen({super.key, this.shakeSource});

  @override
  State<DiceRollerScreen> createState() => _DiceRollerScreenState();
}

class _DiceRollerScreenState extends State<DiceRollerScreen> {
  late final DiceProvider _dice;
  late final ShakeDetector _detector;
  final ValueNotifier<double> _excitation = ValueNotifier<double>(0);

  StreamSubscription<ShakeVector>? _shakeSub;
  Timer? _quietTimer;
  bool _sensorAvailable = false;
  bool _shaking = false;

  @override
  void initState() {
    super.initState();
    _dice = context.read<DiceProvider>();
    _detector = const ShakeDetector();
    _startShakeSensor();
  }

  void _startShakeSensor() {
    final source = widget.shakeSource ?? const DeviceShakeSource();
    if (!source.isSupported) return;
    _sensorAvailable = true;
    try {
      _shakeSub = source.events.listen(
        _onShakeSample,
        onError: (_) {
          if (!mounted) return;
          setState(() => _sensorAvailable = false);
        },
        cancelOnError: true,
      );
    } catch (_) {
      _sensorAvailable = false;
    }
  }

  void _onShakeSample(ShakeVector sample) {
    if (!_detector.isShake(sample)) return;
    if (_shaking) {
      if (!_dice.isShaking) {
        _resetShake();
        return;
      }
    } else {
      if (!_dice.beginShake()) return;
      _shaking = true;
    }
    _excitation.value = _detector.intensityOf(sample);
    _quietTimer?.cancel();
    _quietTimer = Timer(_detector.quietPeriod, _onQuiet);
  }

  void _onQuiet() {
    _quietTimer = null;
    if (!_shaking) return;
    _shaking = false;
    _excitation.value = 0;
    if (_dice.isShaking) {
      _dice.endShake();
    }
  }

  void _resetShake() {
    _quietTimer?.cancel();
    _quietTimer = null;
    _shaking = false;
    _excitation.value = 0;
  }

  @override
  void dispose() {
    _resetShake();
    _shakeSub?.cancel();
    if (_dice.isShaking) _dice.cancelShake();
    _excitation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dice = context.watch<DiceProvider>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              AppHeaderWithBack(
                title: l10n.diceRoller,
                subtitle: l10n.diceRollerDesc,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSelector(context, l10n, dice),
                      const SizedBox(height: 24),
                      _buildPool(context, l10n, dice, isDark),
                      const SizedBox(height: 24),
                      _buildResult(context, l10n, dice, isDark),
                    ],
                  ),
                ),
              ),
              _buildFooter(context, l10n, dice),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelector(
    BuildContext context,
    AppLocalizations l10n,
    DiceProvider dice,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.selectDice,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.selectDiceDesc,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final sides in kDieTypes)
              _DieChip(
                sides: sides,
                count: dice.pool.countOf(sides),
                onAdd: () => context.read<DiceProvider>().addDie(sides),
                onRemove: () => context.read<DiceProvider>().removeDie(sides),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildPool(
    BuildContext context,
    AppLocalizations l10n,
    DiceProvider dice,
    bool isDark,
  ) {
    if (dice.pool.isEmpty) {
      return ThemeContainer(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.touch_app, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.noDiceSelected,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.yourPool,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            TextButton.icon(
              onPressed: () => context.read<DiceProvider>().clearPool(),
              icon: const Icon(Icons.clear_all, size: 18),
              label: Text(l10n.clearAll),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final sides in dice.pool.selectedTypes)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  '${dice.pool.countOf(sides)}x d$sides',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildResult(
    BuildContext context,
    AppLocalizations l10n,
    DiceProvider dice,
    bool isDark,
  ) {
    // While the very first roll is in flight there is no result yet, but the
    // dice should already be tumbling so the wait feels intentional.
    final showTumbleOnly = dice.isRolling && dice.lastRoll.isEmpty;
    if (dice.lastRoll.isEmpty && !showTumbleOnly) {
      return const SizedBox.shrink();
    }

    final placeholder = showTumbleOnly
        ? [
            for (final sides in dice.pool.selectedTypes)
              for (var i = 0; i < dice.pool.countOf(sides); i++)
                DieRoll(sides: sides, value: 1),
          ]
        : dice.lastRoll;

    var dieSeed = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.rollResult,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            if (dice.rollNumber > 0)
              Text(
                '${l10n.roll} #${dice.rollNumber}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ThemeContainer(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final die in placeholder)
                    AnimatedDie(
                      sides: die.sides,
                      value: die.value,
                      isRolling: dice.isRolling,
                      excitation: _excitation,
                      seed: dieSeed++,
                      size: 72,
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Divider(color: Theme.of(context).dividerColor),
              const SizedBox(height: 12),
              Text(l10n.total, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: dice.lastTotal.toDouble()),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOut,
                builder: (context, value, _) => Text(
                  '${value.round()}',
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(
    BuildContext context,
    AppLocalizations l10n,
    DiceProvider dice,
  ) {
    final showShakeHint = _sensorAvailable && dice.pool.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showShakeHint) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.vibration,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    l10n.shakeToRoll,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: dice.isRolling ? l10n.rolling : l10n.rollDice,
              icon: Icons.casino,
              onPressed: dice.canRoll
                  ? () => context.read<DiceProvider>().roll()
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _DieChip extends StatelessWidget {
  final int sides;
  final int count;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  const _DieChip({
    required this.sides,
    required this.count,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final selected = count > 0;
    return InputChip(
      selected: selected,
      label: Text(selected ? 'd$sides x$count' : 'd$sides'),
      backgroundColor: AppColors.primary.withValues(alpha: 0.05),
      selectedColor: AppColors.primary.withValues(alpha: 0.15),
      labelStyle: TextStyle(
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? AppColors.primary : null,
      ),
      side: selected
          ? BorderSide(color: AppColors.primary.withValues(alpha: 0.5))
          : null,
      onSelected: (_) => onAdd(),
      onDeleted: selected ? onRemove : null,
      deleteIcon: const Icon(Icons.remove_circle_outline, size: 18),
      deleteButtonTooltipMessage: AppLocalizations.of(context).removeDie(sides),
    );
  }
}
