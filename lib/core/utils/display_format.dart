/// Single display-format helpers (P2-14).
///
/// Audit of the formats the plan named:
/// - Price: already unique in `price_format.dart` (`formatBrl` /
///   `parsePriceToCents`); every screen goes through it.
/// - Date: already unique in `AppLocalizations.formatDate` /
///   `formatDateTime` (P1-39); no screen hand-builds a date string.
/// - Counters: already unique in `AppLocalizations` (`gamesCount`,
///   `playsCount`, `winsCount`, `collectionCounter`, ...); the one
///   inline singular/plural left (finger picker) moved to
///   `AppLocalizations.fingerCountLabel`.
/// - Duration (clock) and percent were the real remaining
///   duplication: the clock format lived on the `SessionTimer`
///   widget and `'${x.toStringAsFixed(0)}%'` was repeated in the
///   detail and ranking screens. Both live here now;
///   `SessionTimer.format` delegates to [formatClockDuration] so
///   existing call sites keep working.
library;

/// Clock duration as `H:MM:SS`, dropping the hours when there are
/// none (`04:32`, `1:04:32`). Negative durations read as `00:00`.
String formatClockDuration(Duration duration) {
  final d = duration.isNegative ? Duration.zero : duration;
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
}

/// Match-timer label: clock format up to a day, then a compact
/// `Xd` so stray/open matches never blow up a narrow header.
String formatMatchDuration(Duration duration) {
  final d = duration.isNegative ? Duration.zero : duration;
  if (d.inHours >= 24) return '${d.inDays}d';
  return formatClockDuration(d);
}

/// Whole percent label: `66.6` → `67%`, `100` → `100%`. Rounding
/// matches the `toStringAsFixed(0)` the screens used before.
String formatPercent(double percent) => '${percent.toStringAsFixed(0)}%';
