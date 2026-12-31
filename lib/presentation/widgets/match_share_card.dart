import 'dart:math' as math;

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/components/components.dart';
import '../../core/i18n/i18n.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/match_share_service.dart';

/// Logical size of the 9:16 share surfaces; captured at 3x for the
/// photo (1080x1920) and 2x for reel frames (720x1280).
const Size kMatchShareLogicalSize = Size(360, 640);

/// Timeline constants shared by the reel preview and the frame exporter.
class MatchReelTimeline {
  static const Duration duration = Duration(milliseconds: 5200);

  /// 30fps keeps the reel smooth both in the captured MP4 and in the
  /// web/desktop GIF fallback.
  static const int fps = 30;
  static const int frameCount = 156;

  static double seconds(double progress) =>
      progress.clamp(0.0, 1.0) * duration.inMilliseconds / 1000;
}

/// Simple 9:16 Instagram-style result card with the BoardPocket frame:
/// winner photo, game played, score and final standings.
class MatchShareCard extends StatelessWidget {
  final MatchShareData data;
  final MatchMedia media;

  const MatchShareCard({super.key, required this.data, required this.media});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final winner = data.winners.isEmpty
        ? (data.standings.isEmpty ? null : data.standings.first)
        : data.winners.first;
    final subtitle = <String>[
      if (data.roundCount > 0) l10n.scoreShareRounds(data.roundCount),
      if (data.margin != null) l10n.scoreShareMargin(data.margin!),
    ].join(' · ');
    return Theme(
      data: AppTheme.lightTheme,
      child: SizedBox(
        width: kMatchShareLogicalSize.width,
        height: kMatchShareLogicalSize.height,
        child: _MatchShareFrame(
          dateLabel: l10n.formatDate(data.playedAt),
          child: Column(
            children: [
              _WinnerPortrait(
                entry: winner,
                media: media,
                label: data.isTie
                    ? l10n.scoreShareChampions
                    : l10n.scoreShareChampion,
              ),
              const SizedBox(height: 4),
              Text(
                data.isTie ? data.winnerName : (winner?.name ?? ''),
                key: const ValueKey('match-share-card-winner'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.fraunces(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textLight,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              _WinnerScore(score: data.topScore),
              if (data.randomWinner) ...[
                const SizedBox(height: 4),
                const _RandomWinnerBadge(
                  key: ValueKey('match-share-random-winner'),
                ),
              ],
              const SizedBox(height: 8),
              _GameStrip(
                title: data.gameTitle,
                subtitle: subtitle,
                media: media,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _StandingsBlock(data: data, media: media, maxRows: 4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One frame of the animated vertical reel; [progress] is 0..1 so the
/// exact same widget renders both the live preview and exported frames.
class MatchReelFrame extends StatelessWidget {
  final MatchShareData data;
  final MatchMedia media;
  final double progress;

  const MatchReelFrame({
    super.key,
    required this.data,
    required this.media,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = progress.clamp(0.0, 1.0);
    final t = MatchReelTimeline.seconds(p);
    final winner = data.winners.isEmpty
        ? (data.standings.isEmpty ? null : data.standings.first)
        : data.winners.first;
    final subtitle = <String>[
      if (data.roundCount > 0) l10n.scoreShareRounds(data.roundCount),
      if (data.margin != null) l10n.scoreShareMargin(data.margin!),
    ].join(' · ');
    final countProgress = Curves.easeOutCubic.transform(_range(t, 1.05, 2.05));
    final shownScore = (data.topScore * countProgress).round();
    final visibleRows = data.standings.take(4).toList();

    return Theme(
      data: AppTheme.lightTheme,
      child: SizedBox(
        width: kMatchShareLogicalSize.width,
        height: kMatchShareLogicalSize.height,
        child: _MatchShareFrame(
          dateLabel: l10n.formatDate(data.playedAt),
          child: ClipRect(
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _ConfettiPainter(progress: p)),
                  ),
                ),
                Column(
                  children: [
                    _Reveal(
                      t: t,
                      start: 0,
                      end: 0.45,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.sports_esports_rounded,
                            size: 13,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              l10n.scoreShareKicker.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    _Reveal(
                      t: t,
                      start: 0.25,
                      end: 1.1,
                      scaleFrom: 0.55,
                      bounce: true,
                      child: _WinnerPortrait(
                        entry: winner,
                        media: media,
                        label: data.isTie
                            ? l10n.scoreShareChampions
                            : l10n.scoreShareChampion,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _Reveal(
                      t: t,
                      start: 0.9,
                      end: 1.35,
                      offset: const Offset(0, 12),
                      child: Text(
                        data.isTie ? data.winnerName : (winner?.name ?? ''),
                        key: const ValueKey('match-reel-winner'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.fraunces(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight,
                          height: 1.05,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    _Reveal(
                      t: t,
                      start: 1.0,
                      end: 1.35,
                      child: _WinnerScore(
                        score: shownScore,
                        key: const ValueKey('match-reel-score'),
                      ),
                    ),
                    if (data.randomWinner) ...[
                      const SizedBox(height: 4),
                      _Reveal(
                        t: t,
                        start: 1.25,
                        end: 1.6,
                        scaleFrom: 0.85,
                        child: const _RandomWinnerBadge(
                          key: ValueKey('match-reel-random-winner'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _Reveal(
                      t: t,
                      start: 1.8,
                      end: 2.3,
                      offset: const Offset(-18, 0),
                      child: _GameStrip(
                        title: data.gameTitle,
                        subtitle: subtitle,
                        media: media,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _Reveal(
                      t: t,
                      start: 2.2,
                      end: 2.55,
                      child: _SectionHeading(
                        label: l10n.scoreShareFinalStandings,
                        extra: data.standings.length > 4
                            ? l10n.scoreShareMorePlayers(
                                data.standings.length - 4,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Column(
                        children: [
                          for (var i = 0; i < visibleRows.length; i++)
                            _Reveal(
                              t: t,
                              start: 2.4 + i * 0.16,
                              end: 2.75 + i * 0.16,
                              offset: const Offset(18, 0),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: _StandingRow(
                                  entry: visibleRows[i],
                                  media: media,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    _Reveal(
                      t: t,
                      start: 3.55,
                      end: 4.15,
                      scaleFrom: 0.9,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.tertiaryContainerLight,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.mustard.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color: AppColors.mustardDark,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                l10n.scoreShareVideoCta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.onTertiaryContainerLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MatchShareFrame extends StatelessWidget {
  final String dateLabel;
  final Widget child;

  const _MatchShareFrame({required this.dateLabel, required this.child});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.petrol, Color(0xFF1F3E42)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _FrameDotsPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              decoration: BoxDecoration(
                color: AppColors.backgroundLight,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.mustard, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(child: BrandLogo()),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Text(
                          dateLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondaryLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: child),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.casino_outlined,
                        size: 12,
                        color: AppColors.textSecondaryLight,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.scoreShareFooter,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondaryLight,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RandomWinnerBadge extends StatelessWidget {
  const _RandomWinnerBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.tertiaryContainerLight,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.mustard, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.casino_outlined,
            size: 13,
            color: AppColors.mustardDark,
          ),
          const SizedBox(width: 4),
          Text(
            l10n.scoreShareRandomWinner,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.onTertiaryContainerLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _WinnerPortrait extends StatelessWidget {
  final MatchShareEntry? entry;
  final MatchMedia media;
  final String label;

  const _WinnerPortrait({
    required this.entry,
    required this.media,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 158,
      height: 140,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: 120,
            height: 120,
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.mustard],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: AppColors.surfaceLight,
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: _MatchAvatar(entry: entry, media: media, size: 106),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 8,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                shape: BoxShape.circle,
                border: Border.all(color: RankingCrown.gold, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(6),
              child: const RankingCrown(placement: 1, size: 18),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.surfaceLight, width: 2),
                ),
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchAvatar extends StatelessWidget {
  final MatchShareEntry? entry;
  final MatchMedia media;
  final double size;

  const _MatchAvatar({
    required this.entry,
    required this.media,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = entry == null ? null : media.avatarFor(entry!);
    final value = entry?.avatar?.trim() ?? '';
    final name = entry?.name.trim() ?? '';
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        key: const ValueKey('match-share-avatar-photo'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, _, _) => _FallbackAvatar(
          name: name,
          emoji: isEmojiAvatarValue(value) ? value : null,
          size: size,
        ),
      );
    }
    return _FallbackAvatar(
      name: name,
      emoji: isEmojiAvatarValue(value) ? value : null,
      size: size,
    );
  }
}

class _FallbackAvatar extends StatelessWidget {
  final String name;
  final String? emoji;
  final double size;

  const _FallbackAvatar({required this.name, this.emoji, required this.size});

  @override
  Widget build(BuildContext context) {
    const backgrounds = [
      AppColors.primaryContainerLight,
      AppColors.secondaryContainerLight,
      AppColors.tertiaryContainerLight,
      AppColors.errorContainerLight,
    ];
    const foregrounds = [
      AppColors.onPrimaryContainerLight,
      AppColors.onSecondaryContainerLight,
      AppColors.onTertiaryContainerLight,
      AppColors.onErrorContainerLight,
    ];
    final trimmed = name.trim();
    final index = trimmed.isEmpty
        ? 0
        : trimmed.codeUnits.fold<int>(0, (sum, unit) => sum + unit) %
              backgrounds.length;
    final label = emoji != null
        ? emoji!
        : trimmed.isEmpty
        ? '?'
        : trimmed.runes.first.toChar().toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: backgrounds[index],
      child: Text(
        label,
        style: TextStyle(
          fontSize: emoji != null ? size * 0.55 : size * 0.42,
          fontWeight: FontWeight.w800,
          color: foregrounds[index],
        ),
      ),
    );
  }
}

class _WinnerScore extends StatelessWidget {
  final int score;

  const _WinnerScore({super.key, required this.score});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$score',
          style: GoogleFonts.fraunces(
            fontSize: 38,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
            height: 1.0,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          l10n.scoreSharePointsLabel,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondaryLight,
          ),
        ),
      ],
    );
  }
}

class _GameStrip extends StatelessWidget {
  final String title;
  final String subtitle;
  final MatchMedia media;

  const _GameStrip({
    required this.title,
    required this.subtitle,
    required this.media,
  });

  @override
  Widget build(BuildContext context) {
    final cover = media.coverBytes;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 38,
              height: 48,
              child: cover != null && cover.isNotEmpty
                  ? Image.memory(
                      cover,
                      key: const ValueKey('match-share-game-cover'),
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => const _CoverFallback(),
                    )
                  : const _CoverFallback(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textLight,
                    height: 1.15,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.tertiaryContainerLight,
            AppColors.primaryContainerLight,
          ],
        ),
      ),
      child: const Icon(
        Icons.casino_outlined,
        size: 20,
        color: AppColors.petrol,
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String label;
  final String? extra;

  const _SectionHeading({required this.label, this.extra});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.textSecondaryLight,
            ),
          ),
        ),
        if (extra != null)
          Text(
            extra!,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondaryLight,
            ),
          ),
      ],
    );
  }
}

class _StandingsBlock extends StatelessWidget {
  final MatchShareData data;
  final MatchMedia media;
  final int maxRows;

  const _StandingsBlock({
    required this.data,
    required this.media,
    required this.maxRows,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = data.standings.take(maxRows).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(
          label: l10n.scoreShareFinalStandings,
          extra: data.standings.length > maxRows
              ? l10n.scoreShareMorePlayers(data.standings.length - maxRows)
              : null,
        ),
        const SizedBox(height: 4),
        for (final entry in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _StandingRow(entry: entry, media: media),
          ),
      ],
    );
  }
}

class _StandingRow extends StatelessWidget {
  final MatchShareEntry entry;
  final MatchMedia media;

  const _StandingRow({required this.entry, required this.media});

  @override
  Widget build(BuildContext context) {
    final scheme = AppTheme.lightTheme.colorScheme;
    final highlighted = entry.isWinner;
    return Container(
      height: 29,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: highlighted
            ? AppColors.primaryContainerLight
            : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted
              ? AppColors.primary.withValues(alpha: 0.45)
              : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: entry.placement == 1
                  ? RankingCrown.gold
                  : entry.placement == 2
                  ? RankingCrown.silver
                  : entry.placement == 3
                  ? RankingCrown.bronze
                  : scheme.surfaceContainerHighest,
            ),
            child: Text(
              '${entry.placement}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                height: 1,
                color: entry.placement >= 1 && entry.placement <= 2
                    ? const Color(0xFF3B2B00)
                    : entry.placement == 3
                    ? Colors.white
                    : AppColors.textLight,
              ),
            ),
          ),
          const SizedBox(width: 6),
          ClipOval(
            child: SizedBox(
              width: 20,
              height: 20,
              child: _MatchAvatar(entry: entry, media: media, size: 20),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
                color: AppColors.textLight,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${entry.score}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: highlighted ? AppColors.primary : AppColors.textLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _Reveal extends StatelessWidget {
  final double t;
  final double start;
  final double end;
  final double scaleFrom;
  final bool bounce;
  final Offset offset;
  final Widget child;

  const _Reveal({
    required this.t,
    required this.start,
    required this.end,
    required this.child,
    this.scaleFrom = 1,
    this.bounce = false,
    this.offset = Offset.zero,
  });

  @override
  Widget build(BuildContext context) {
    final raw = _range(t, start, end);
    if (raw <= 0) return Opacity(opacity: 0, child: child);
    final eased = bounce
        ? Curves.easeOutBack.transform(raw)
        : Curves.easeOutCubic.transform(raw);
    final opacity = Curves.easeOut.transform(raw).clamp(0.0, 1.0);
    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(offset.dx * (1 - eased), offset.dy * (1 - eased)),
        child: Transform.scale(
          scale: scaleFrom + (1 - scaleFrom) * eased,
          child: child,
        ),
      ),
    );
  }
}

class _FrameDotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const colors = [
      AppColors.mustard,
      AppColors.primary,
      AppColors.sage,
      AppColors.wine,
    ];
    const points = [
      Offset(18, 18),
      Offset(342, 18),
      Offset(18, 622),
      Offset(342, 622),
    ];
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(
        points[i],
        3.2,
        Paint()..color = colors[i % colors.length],
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConfettiPainter extends CustomPainter {
  final double progress;

  const _ConfettiPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final t = MatchReelTimeline.seconds(progress);
    const colors = [
      AppColors.primary,
      AppColors.mustard,
      AppColors.sageDark,
      AppColors.petrol,
      AppColors.wine,
    ];
    final center = Offset(size.width / 2, math.min(150.0, size.height * 0.3));
    for (var i = 0; i < 26; i++) {
      final start = 0.85 + (i % 5) * 0.07;
      final local = _range(t, start, start + 1.5);
      if (local <= 0 || local >= 1) continue;
      final angle = i * 2.39996;
      final distance = 34 + 205 * Curves.easeOutCubic.transform(local);
      final pos = Offset(
        (center.dx + math.cos(angle) * distance).clamp(0.0, size.width),
        (center.dy + math.sin(angle) * distance * 0.82 + 28 * local * local)
            .clamp(0.0, size.height),
      );
      final opacity = (1 - local).clamp(0.0, 1.0) * 0.85;
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: opacity);
      if (i % 3 == 0) {
        canvas.drawCircle(pos, 2.4 + (i % 2), paint);
      } else {
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(angle + local * 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: 5.5 + (i % 3),
              height: 3.2 + (i % 2),
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

double _range(double value, double start, double end) {
  if (end <= start) return value >= end ? 1 : 0;
  return ((value - start) / (end - start)).clamp(0.0, 1.0);
}

extension on int {
  String toChar() => String.fromCharCode(this);
}
