import 'dart:ui' show Locale;

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/services/ranking_analytics.dart';
import 'package:flutter_test/flutter_test.dart';

Game _game(
  String id, {
  required String title,
  String category = 'Strategy',
  int plays = 0,
  int wins = 0,
  int losses = 0,
  bool isOwned = true,
  DateTime? lastPlayed,
}) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '60m',
  category: category,
  totalPlays: plays,
  wins: wins,
  losses: losses,
  lastPlayed: lastPlayed,
  isOwned: isOwned,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

PlayRecord _record(
  String id,
  String gameId,
  DateTime at, {
  bool won = false,
  bool recorded = true,
  int? durationMs,
}) => PlayRecord(
  id: id,
  gameId: gameId,
  won: won,
  playedAt: at,
  durationMs: durationMs,
  outcomeRecorded: recorded,
);

void main() {
  group('RankingAnalytics', () {
    final now = DateTime(2026, 12, 20, 18);

    test('aggregates totals, history, sessions, streaks and categories', () {
      final games = [
        _game(
          'g1',
          title: 'Catan',
          plays: 4,
          wins: 2,
          losses: 1,
          lastPlayed: DateTime(2026, 12, 20, 0, 30),
        ),
        _game(
          'g2',
          title: 'Wingspan',
          category: 'Família',
          plays: 3,
          wins: 1,
          losses: 1,
          isOwned: false,
          lastPlayed: DateTime(2026, 12, 18, 12),
        ),
        _game('g3', title: 'Azul', category: 'Estratégia'),
      ];
      final records = [
        _record(
          'r1',
          'g1',
          DateTime(2026, 12, 20, 10),
          won: true,
          durationMs: 3600000,
        ),
        _record('r2', 'g1', DateTime(2026, 12, 19, 9), durationMs: 1800000),
        _record('r3', 'g1', DateTime(2026, 12, 18, 8), won: true),
        _record(
          'r4',
          'g1',
          DateTime(2026, 12, 20, 11),
          recorded: false,
          durationMs: 600000,
        ),
        _record(
          'r5',
          'g2',
          DateTime(2026, 12, 18, 12),
          won: true,
          durationMs: 900000,
        ),
        _record('r6', 'g2', DateTime(2026, 12, 17), recorded: false),
        _record('unknown', 'missing', DateTime(2026, 12, 20), won: true),
      ];

      final analytics = RankingAnalytics.compute(
        games: games,
        records: records,
        now: now,
      );

      expect(analytics.totalPlays, 7);
      expect(analytics.totalWins, 3);
      expect(analytics.totalLosses, 2);
      expect(analytics.decidedPlays, 5);
      expect(analytics.winRate, closeTo(60, 0.001));
      expect(analytics.neutralPlays, 2);
      expect(analytics.gamesTotal, 3);
      expect(analytics.gamesPlayed, 2);
      expect(analytics.ownedGames, 2);
      expect(analytics.outsideCollectionGames, 1);
      expect(analytics.averagePlaysPerPlayedGame, 3.5);
      expect(analytics.activeDays, 4);
      expect(analytics.timedPlays, 4);
      expect(analytics.totalPlayTimeMs, 6900000);
      expect(analytics.averagePlayTimeMs, 1725000);
      expect(analytics.lastPlayed, DateTime(2026, 12, 20, 11));
      expect(analytics.currentStreak, 1);
      expect(analytics.currentStreakWon, isTrue);
      expect(analytics.bestWinStreak, 2);

      // Unknown-game history is ignored.
      expect(analytics.records, hasLength(6));

      // Ordered by plays, then title.
      expect(analytics.gameStats.map((stat) => stat.game.id), [
        'g1',
        'g2',
        'g3',
      ]);
      expect(analytics.gameStats.first.neutralPlays, 1);
      expect(analytics.gameStats.first.winRate, closeTo(66.666, 0.01));

      expect(analytics.topGame?.game.id, 'g1');
      expect(analytics.bestWinRateGame?.game.id, 'g1');
      expect(analytics.topCategory?.label, 'Strategy');
      expect(analytics.topCategory?.plays, 4);

      // Locale variants of the same category collapse together.
      expect(analytics.categories.map((category) => category.key), [
        'strategy',
        'family',
      ]);
      expect(analytics.categories.last.label, 'Family');
      expect(analytics.categories.last.gamesCount, 1);
      expect(analytics.categories.last.decidedPlays, 2);
      expect(analytics.categories.last.winRate, 50);
    });

    test('best win rate needs three decided games and breaks ties', () {
      final analytics = RankingAnalytics.compute(
        games: [
          _game('short', title: 'Lucky', plays: 1, wins: 1),
          _game('a', title: 'Alpha', plays: 3, wins: 3),
          _game('b', title: 'Beta', plays: 6, wins: 6),
          _game('c', title: 'Worse', plays: 4, wins: 1, losses: 3),
        ],
        now: now,
      );

      expect(analytics.bestWinRateGame?.game.id, 'b');
      // 11 wins / (11 wins + 3 losses): the one-play game still counts
      // in totals, just not as the best win-rate highlight.
      expect(analytics.winRate, closeTo(11 / 14 * 100, 0.01));
    });

    test('current streak skips neutral plays and can be a loss run', () {
      final analytics = RankingAnalytics.compute(
        games: [_game('g1', title: 'Catan', plays: 6, wins: 2, losses: 4)],
        records: [
          _record('r1', 'g1', DateTime(2026, 12, 10), won: true),
          _record('r2', 'g1', DateTime(2026, 12, 11), won: true),
          _record('r3', 'g1', DateTime(2026, 12, 12)),
          _record('r4', 'g1', DateTime(2026, 12, 13)),
          _record('r5', 'g1', DateTime(2026, 12, 14)),
          _record('r6', 'g1', DateTime(2026, 12, 15), recorded: false),
        ],
        now: now,
      );

      expect(analytics.currentStreak, 3);
      expect(analytics.currentStreakWon, isFalse);
      expect(analytics.bestWinStreak, 2);
      expect(analytics.neutralPlays, 1);
    });

    test('neutral-only history has no decided streak', () {
      final analytics = RankingAnalytics.compute(
        games: [_game('g1', title: 'Catan', plays: 1)],
        records: [_record('r1', 'g1', DateTime(2026, 12, 10), recorded: false)],
        now: now,
      );

      expect(analytics.currentStreak, isNull);
      expect(analytics.currentStreakWon, isNull);
      expect(analytics.bestWinStreak, 0);
      expect(analytics.winRate, 0);
      expect(analytics.neutralPlays, 1);
    });

    test('activityByDay fills the window, oldest first, and filters dates', () {
      final analytics = RankingAnalytics.compute(
        games: [_game('g1', title: 'Catan', plays: 4, wins: 2, losses: 1)],
        records: [
          _record(
            'r1',
            'g1',
            DateTime(2026, 12, 18, 10),
            won: true,
            durationMs: 1000,
          ),
          _record('r2', 'g1', DateTime(2026, 12, 18, 20), durationMs: 2000),
          _record(
            'r3',
            'g1',
            DateTime(2026, 12, 20, 9),
            recorded: false,
            durationMs: 3000,
          ),
          _record('old', 'g1', DateTime(2026, 12, 10), won: true),
          _record('future', 'g1', DateTime(2026, 12, 21), won: true),
        ],
        now: now,
      );

      final days = analytics.activityByDay(days: 3, now: now);
      expect(days, hasLength(3));
      expect(days.map((day) => day.day.day), [18, 19, 20]);
      expect(days[0].plays, 2);
      expect(days[0].wins, 1);
      expect(days[0].losses, 1);
      expect(days[0].decided, 2);
      expect(days[1].plays, 0);
      expect(days[2].plays, 1);
      expect(days[2].neutral, 1);
      expect(days[2].decided, 0);
      expect(analytics.playsInLastDays(3, now: now), 3);
      expect(analytics.activityByDay(days: 0, now: now), isEmpty);
    });

    test('works without history and with an empty collection', () {
      final withoutHistory = RankingAnalytics.compute(
        games: [_game('g1', title: 'Catan', plays: 5, wins: 1, losses: 1)],
        records: [_record('unknown', 'missing', DateTime(2026, 12, 20))],
        now: now,
      );

      expect(withoutHistory.neutralPlays, 0);
      expect(withoutHistory.records, isEmpty);
      expect(withoutHistory.activeDays, 0);
      expect(withoutHistory.timedPlays, 0);
      expect(withoutHistory.totalPlayTimeMs, 0);
      expect(withoutHistory.averagePlayTimeMs, isNull);
      expect(withoutHistory.currentStreak, isNull);
      expect(withoutHistory.bestWinRateGame, isNull);
      expect(withoutHistory.topGame?.game.id, 'g1');
      expect(withoutHistory.topCategory?.plays, 5);
      expect(
        withoutHistory
            .activityByDay(days: 2, now: now)
            .every((day) => day.plays == 0),
        isTrue,
      );

      final empty = RankingAnalytics.compute(games: const [], now: now);
      expect(empty.totalPlays, 0);
      expect(empty.winRate, 0);
      expect(empty.gamesTotal, 0);
      expect(empty.gamesPlayed, 0);
      expect(empty.averagePlaysPerPlayedGame, 0);
      expect(empty.topGame, isNull);
      expect(empty.topCategory, isNull);
      expect(empty.lastPlayed, isNull);
    });

    test('lastPlayed falls back to the newest dated record', () {
      final analytics = RankingAnalytics.compute(
        games: [_game('g1', title: 'Catan', plays: 1, wins: 1)],
        records: [
          _record('r1', 'g1', DateTime(2026, 12, 19, 8), won: true),
          _record('r2', 'g1', DateTime(2026, 12, 20, 8)),
        ],
        now: now,
      );

      expect(analytics.lastPlayed, DateTime(2026, 12, 20, 8));
    });
  });

  group('ranking localization helpers', () {
    test('formatDecimal trims zeros and follows the locale separator', () {
      final en = AppLocalizations(const Locale('en'));
      final pt = AppLocalizations(const Locale('pt'));
      final es = AppLocalizations(const Locale('es'));

      expect(en.formatDecimal(4.0), '4');
      expect(en.formatDecimal(4.5), '4.5');
      expect(pt.formatDecimal(4.5), '4,5');
      expect(pt.formatDecimal(0), '0');
      expect(es.formatDecimal(12.345, fractionDigits: 2), '12,35');
    });

    test('new ranking strings substitute placeholders in every locale', () {
      for (final locale in const [Locale('en'), Locale('pt'), Locale('es')]) {
        final l10n = AppLocalizations(locale);
        final summary = l10n.activitySummary(1, 14);
        final last = l10n.lastPlayedOn('21/12/2026');
        expect(summary, isNot(contains('{')));
        expect(summary, contains('14'));
        expect(last, contains('21/12/2026'));
        expect(l10n.lossesCount(1), isNot(contains('{')));
        expect(l10n.lossesCount(2), isNot(contains('{')));
        expect(l10n.activityLastDays(14), contains('14'));
        for (final value in [
          l10n.performanceOverview,
          l10n.highlights,
          l10n.gamesPlayed,
          l10n.averagePlaysPerGame,
          l10n.neutralPlays,
          l10n.bestWinStreak,
          l10n.currentStreak,
          l10n.playTimeTotal,
          l10n.averageSessionTime,
          l10n.mostPlayedGame,
          l10n.bestWinRateGame,
          l10n.topCategory,
          l10n.categoryBreakdown,
          l10n.activity,
        ]) {
          expect(value, isNotEmpty);
          expect(value, isNot(startsWith('Missing translation')));
        }
      }
    });
  });
}
