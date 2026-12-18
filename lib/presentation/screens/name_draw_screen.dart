import 'dart:math';

import 'package:flutter/material.dart';

import '../../router/router.dart';

import 'package:provider/provider.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../providers/providers.dart';

class NameDrawScreen extends StatefulWidget {
  const NameDrawScreen({super.key});

  @override
  State<NameDrawScreen> createState() => _NameDrawScreenState();
}

class _NameDrawScreenState extends State<NameDrawScreen>
    with TickerProviderStateMixin {
  final _nameController = TextEditingController();
  String? _winner;
  bool _isDrawing = false;
  int _drawGeneration = 0;
  final Random _random = Random();
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PlayerProvider>().loadPlayers();
    });
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
  }

  void _addPlayer() {
    if (_nameController.text.isNotEmpty) {
      context.read<PlayerProvider>().addPlayer(_nameController.text);
      _nameController.clear();
    }
  }

  void _drawWinner() {
    if (context.read<PlayerProvider>().players.isEmpty || _isDrawing) return;

    final generation = ++_drawGeneration;
    setState(() {
      _isDrawing = true;
      _winner = null;
    });

    int count = 0;
    Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 100));
      // Screen may be gone, a newer draw may have started, or every
      // player may have been deleted mid-draw.
      if (!mounted || generation != _drawGeneration) return false;
      final players = context.read<PlayerProvider>().players;
      if (players.isEmpty) return false;
      setState(() => _winner = players[count % players.length].name);
      count++;
      return count < 20;
    }).then((_) {
      if (!mounted || generation != _drawGeneration) return;
      final players = context.read<PlayerProvider>().players;
      setState(() {
        _isDrawing = false;
        _winner = players.isEmpty
            ? null
            : players[_random.nextInt(players.length)].name;
      });
      if (_winner != null) _animationController.forward(from: 0);
    });
  }

  void _dismissWinner() {
    if (_isDrawing) return;
    setState(() => _winner = null);
  }

  @override
  void dispose() {
    _drawGeneration++; // invalidate any in-flight draw
    _nameController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final playerProvider = context.watch<PlayerProvider>();
    final players = playerProvider.players;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildHeader(l10n, isDark),
                _buildInput(l10n),
                _buildPlayersList(l10n, players, isDark),
                const Spacer(),
                _buildDrawButton(l10n, isDark, players),
                const SizedBox(height: 100),
              ],
            ),
            if (_winner != null) _buildWinnerOverlay(l10n, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.nameDraw,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.randomlySelectPlayer,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          IconActionButton(
            icon: Icons.close,
            isDark: isDark,
            onTap: () => context.popOrGo(),
          ),
        ],
      ),
    );
  }

  Widget _buildInput(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: TextFieldInput(
              controller: _nameController,
              hint: l10n.enterPlayerName,
              icon: Icons.person_add,
              onChanged: (_) {},
            ),
          ),
          const SizedBox(width: 12),
          IconActionButton(icon: Icons.add, isDark: false, onTap: _addPlayer),
        ],
      ),
    );
  }

  Widget _buildPlayersList(AppLocalizations l10n, List players, bool isDark) {
    if (players.isEmpty) {
      return Expanded(
        child: EmptyState(
          icon: Icons.group_add,
          title: l10n.noPlayersYet,
          subtitle: l10n.addPlayersToStart,
        ),
      );
    }

    return Expanded(
      child: ListView.builder(
        padding: const EdgeInsets.all(24),
        itemCount: players.length,
        itemBuilder: (context, index) {
          final player = players[index];
          return _buildPlayerItem(player, isDark);
        },
      ),
    );
  }

  Widget _buildPlayerItem(dynamic player, bool isDark) {
    return ThemeContainer(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primary.withValues(alpha: 0.2),
            child: Text(
              player.name[0].toUpperCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              player.name,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          IconActionButton(
            icon: Icons.delete_outline,
            isDark: isDark,
            tooltip: AppLocalizations.of(context).delete,
            onTap: () async {
              final confirmed = await showConfirmDeleteDialog(
                context,
                name: player.name,
              );
              if (!confirmed || !context.mounted) return;
              try {
                await context.read<PlayerProvider>().deletePlayer(player.id);
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppLocalizations.of(context).deleteError),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDrawButton(AppLocalizations l10n, bool isDark, List players) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        width: double.infinity,
        child: AppButton(
          label: players.isEmpty ? l10n.addPlayers : l10n.drawWinner,
          icon: Icons.casino,
          onPressed: players.isEmpty ? null : _drawWinner,
        ),
      ),
    );
  }

  Widget _buildWinnerOverlay(AppLocalizations l10n, bool isDark) {
    return GestureDetector(
      // The overlay used to trap the user: no way to dismiss it.
      onTap: _dismissWinner,
      child: Container(
        color: Colors.black.withValues(alpha: 0.7),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedResultCard(
                    title: _winner,
                    subtitle: l10n.winnerSelected,
                    isAnimating: _isDrawing,
                  ),
                  if (!_isDrawing) ...[
                    const SizedBox(height: 16),
                    Text(
                      l10n.tapToClose,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: Colors.white70),
                    ),
                  ],
                ],
              ),
            ),
            if (!_isDrawing)
              Positioned(
                top: 16,
                right: 16,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  tooltip: l10n.tapToClose,
                  onPressed: _dismissWinner,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
