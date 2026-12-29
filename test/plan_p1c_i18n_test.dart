import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// P1-37..P1-42: i18n strings, system locale, date helpers,
/// play-time/player-range labels, category labels, and critical
/// string/placeholder asserts (not just "non-empty"/key parity).
void main() {
  final en = AppLocalizations(const Locale('en'));
  final pt = AppLocalizations(const Locale('pt'));
  final es = AppLocalizations(const Locale('es'));
  final all = {'en': en, 'pt': pt, 'es': es};

  group('P1-37 strings corrigidas', () {
    test('abas nos três idiomas, sem inglês vazando em pt/es', () {
      expect(
        [en.tabCollection, en.tabScore, en.tabRandomizer, en.tabSettings],
        ['Collection', 'Score', 'Randomizer', 'Settings'],
      );
      expect(
        [pt.tabCollection, pt.tabScore, pt.tabRandomizer, pt.tabSettings],
        ['Coleção', 'Placar', 'Sorteador', 'Ajustes'],
      );
      expect(
        [es.tabCollection, es.tabScore, es.tabRandomizer, es.tabSettings],
        ['Colección', 'Marcador', 'Sorteo', 'Ajustes'],
      );
      // A aba e o título da tela dizem a mesma coisa.
      for (final l10n in all.values) {
        expect(l10n.scoreKeeper.contains(l10n.tabScore), isTrue);
        expect(l10n.tabWishlist, l10n.wishlist);
      }
      expect(pt.tabRandomizer, pt.randomizer);
    });

    test('open_source é a fonte da imagem, não "origem"', () {
      expect(en.openSource, 'Open source');
      expect(pt.openSource, 'Abrir fonte');
      expect(es.openSource, 'Abrir fuente');
    });
  });

  group('P1-42 placeholders e strings críticas', () {
    test('placeholders idênticos entre locales, chave a chave', () {
      Set<String> placeholders(String value) =>
          RegExp(r'\{(\w+)\}')
              .allMatches(value)
              .map((m) => m.group(1)!)
              .toSet();

      final reference = AppLocalizations.valuesFor(const Locale('en'));
      expect(reference, isNotEmpty);
      for (final code in ['pt', 'es']) {
        final values = AppLocalizations.valuesFor(Locale(code));
        expect(values.keys.toSet(), reference.keys.toSet(), reason: code);
        for (final entry in reference.entries) {
          expect(
            placeholders(values[entry.key]!),
            placeholders(entry.value),
            reason: '$code/${entry.key}',
          );
          expect(values[entry.key], isNotEmpty, reason: '$code/${entry.key}');
        }
      }
    });

    test('métodos parametrizados substituem tudo, nos três idiomas', () {
      for (final entry in all.entries) {
        final l10n = entry.value;
        final outputs = <String>[
          l10n.deleteNamedConfirm('Catan'),
          l10n.importConfirmBody(games: 3, plays: 9, wishlist: 2, players: 4),
          l10n.catalogAdded('Catan'),
          l10n.catalogAddSelected(1),
          l10n.catalogAddSelected(5),
          l10n.catalogAddedMany(1),
          l10n.catalogAddedMany(5),
          l10n.sessionResultBody('1h30'),
          l10n.aiDesc('Catan'),
          l10n.aiPrompt('Catan'),
          l10n.addedOn('21/12/2026'),
          l10n.removeDie(20),
          l10n.rankingGameSubtitle(9, 56),
          l10n.coverSearchRelaxed('dixit'),
          l10n.shareCardTitleOf('Renato'),
          l10n.targetPriceValue(r'R$ 100,00'),
          l10n.shareText(3, 9, 4),
          l10n.barcodeFound('Catan'),
          l10n.barcodeNotFound('789'),
          l10n.collectionCounter(1, 1),
          l10n.collectionCounter(12, 47),
          l10n.gamesCount(2),
          l10n.playsCount(2),
          l10n.winsCount(2),
          l10n.winsPercent(56),
          l10n.playedAgo(
            DateTime(2026, 12, 16, 12),
            now: DateTime(2026, 12, 21, 12),
          ),
        ];
        for (final output in outputs) {
          expect(output, isNot(contains('{')), reason: '${entry.key}: $output');
          expect(
            output,
            isNot(contains('Missing translation')),
            reason: '${entry.key}: $output',
          );
        }
        expect(l10n.deleteNamedConfirm('Catan'), contains('Catan'));
        expect(l10n.aiDesc('Catan'), contains('Catan'));
        expect(l10n.aiPrompt('Catan'), contains('Catan'));
        expect(l10n.barcodeNotFound('789'), contains('789'));
        expect(l10n.removeDie(20), contains('20'));
      }
    });

    test('strings críticas exatas em pt/es (singular e plural)', () {
      expect(pt.collectionCounter(1, 1), '1 jogo • 1 partida');
      expect(pt.collectionCounter(12, 47), '12 jogos • 47 partidas');
      expect(es.collectionCounter(1, 1), '1 juego • 1 partida');
      expect(pt.catalogAddSelected(1), 'Adicionar 1 jogo');
      expect(pt.catalogAddSelected(3), 'Adicionar 3 jogos');
      expect(pt.rankingGameSubtitle(1, 100), '1 partida • 100% de vitórias');
      expect(es.rankingGameSubtitle(9, 56), '9 partidas • 56% de victorias');
      expect(pt.shareCardTitleOf('Renato'), 'Coleção de Renato');
      expect(pt.targetPriceValue(r'R$ 100,00'), 'Alvo: R\$ 100,00');
      expect(pt.addedOn('21/12/2026'), 'Adicionado em 21/12/2026');
      expect(
        pt.importConfirmBody(games: 3, plays: 9, wishlist: 2, players: 4),
        contains('3 jogos, 9 partidas, 2 itens na wishlist e 4 jogadores'),
      );
    });
  });

  group('P1-38 locale do sistema sem preferência salva', () {
    test('resolveLanguage: salva > sistema (ordem) > en', () {
      String resolve(String? saved, List<Locale> system) =>
          SettingsRepository.resolveLanguage(
            saved: saved,
            systemLocales: system,
          );

      expect(resolve(null, [const Locale('pt', 'BR')]), 'pt');
      expect(resolve(null, [const Locale('es', 'MX')]), 'es');
      expect(resolve(null, [const Locale('fr'), const Locale('es')]), 'es');
      expect(resolve(null, [const Locale('fr'), const Locale('de')]), 'en');
      expect(resolve(null, const []), 'en');
      // Preferência salva vence o sistema e é normalizada.
      expect(resolve('es', [const Locale('pt', 'BR')]), 'es');
      expect(resolve('pt-BR', [const Locale('en')]), 'pt');
      expect(resolve('PT_br', const []), 'pt');
      // Salva não suportada cai para o sistema, não força locale.
      expect(resolve('fr', [const Locale('pt', 'BR')]), 'pt');
      expect(resolve('', [const Locale('es')]), 'es');
    });

    test('getLanguage usa o sistema e não persiste a escolha', () async {
      SharedPreferences.setMockInitialValues({});
      final repository = SettingsRepository(
        systemLocales: () => [const Locale('pt', 'BR')],
      );
      expect(await repository.getLanguage(), 'pt');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('language'), isFalse);
    });

    test('getLanguage respeita a preferência salva', () async {
      SharedPreferences.setMockInitialValues({'language': 'es'});
      final repository = SettingsRepository(
        systemLocales: () => [const Locale('pt', 'BR')],
      );
      expect(await repository.getLanguage(), 'es');
    });

    test('setLanguage normaliza o código salvo', () async {
      SharedPreferences.setMockInitialValues({});
      final repository = SettingsRepository(systemLocales: () => const []);
      await repository.setLanguage('pt-BR');
      expect(await repository.getLanguage(), 'pt');
    });
  });

  group('P1-39 datas pelo helper', () {
    final date = DateTime(2026, 12, 21, 9, 30); // segunda-feira

    test('fallback sem intl inicializado: ordem numérica do locale', () {
      // Este teste roda antes de initializeDateFormatting neste
      // arquivo: é o caminho do splash/testes sem delegates.
      expect(pt.formatDate(date), '21/12/2026');
      expect(es.formatDate(date), '21/12/2026');
      expect(en.formatDate(date), '12/21/2026');
      expect(pt.formatDateTime(date), '21/12/2026 09:30');
      expect(es.formatDateTime(date), '21/12/2026 09:30');
      expect(en.formatDateTime(date), '12/21/2026 9:30 AM');
      expect(
        en.formatDateTime(DateTime(2026, 12, 21, 21, 5)),
        '12/21/2026 9:05 PM',
      );
      expect(pt.weekdayName(DateTime(2026, 12, 19)), 'Sábado');
      expect(pt.monthAbbreviation(date), 'DEZ');
      expect(es.monthAbbreviation(date), 'DIC');
      expect(en.monthAbbreviation(date), 'DEC');
    });

    test('com intl inicializado: data média localizada', () async {
      await initializeDateFormatting();
      expect(pt.formatDate(date), '21 de dez. de 2026');
      expect(en.formatDate(date), 'Dec 21, 2026');
      expect(es.formatDate(date), '21 dic 2026');
      expect(pt.formatDateTime(date), '21/12/2026 09:30');
      expect(en.formatDateTime(date), '12/21/2026 9:30 AM');
      expect(pt.weekdayName(DateTime(2026, 12, 19)), 'Sábado');
      expect(pt.weekdayName(date), 'Segunda-feira');
      expect(es.weekdayName(date), 'Lunes');
      expect(en.weekdayName(date), 'Monday');
      expect(pt.monthAbbreviation(date), 'DEZ');
      expect(es.monthAbbreviation(date), 'DIC');
    });
  });

  group('P1-40 displayPlayTime', () {
    test('canônico, faixas e unidades', () {
      expect(pt.displayPlayTime('60m'), '60 min');
      expect(pt.displayPlayTime('480m'), '480 min');
      expect(pt.displayPlayTime('60'), '60 min');
      expect(pt.displayPlayTime('30 minutes'), '30 min');
      expect(pt.displayPlayTime('45-60 minutes'), '45-60 min');
      expect(pt.displayPlayTime('45 - 60 min'), '45-60 min');
      expect(pt.displayPlayTime('20–40 min'), '20-40 min');
      expect(pt.displayPlayTime('90 minutos'), '90 min');
      expect(pt.displayPlayTime('1-2 h'), '1-2 h');
      expect(pt.displayPlayTime('2 hours'), '2 h');
      expect(pt.displayPlayTime('1h30'), '1h30');
      expect(pt.displayPlayTime('240+ min'), '240+ min');
      expect(en.displayPlayTime('60m'), '60 min');
    });

    test('decimal com separador do locale', () {
      expect(pt.displayPlayTime('3.5-7 hours'), '3,5-7 h');
      expect(es.displayPlayTime('1.5 h'), '1,5 h');
      expect(en.displayPlayTime('3,5-7 hours'), '3.5-7 h');
    });

    test('qualificadores localizados e notas removidas', () {
      expect(pt.displayPlayTime('10 minutes per player'), '10 min por jogador');
      expect(es.displayPlayTime('10 minutes per player'), '10 min por jugador');
      expect(en.displayPlayTime('10 minutes per player'), '10 min per player');
      expect(pt.displayPlayTime('60 minutes per session'), '60 min por sessão');
      expect(pt.displayPlayTime('Under 30 min'), '< 30 min');
      expect(pt.displayPlayTime('até 30 min'), '< 30 min');
      expect(pt.displayPlayTime('60-1200 min (campaign)'), '60-1200 min');
    });

    test('desconhecidos são omitidos, sem vazar inglês', () {
      for (final raw in [
        null,
        '',
        '  ',
        'Unknown',
        'Not specified in the supplied rulebooks',
        'Not stated in the source rulebook',
        'Scenario dependent; Long 1710 can take twice as long',
        '0m',
        '0 min',
        'about an hour',
      ]) {
        expect(pt.displayPlayTime(raw), '', reason: '$raw');
      }
    });
  });

  group('P1-40 playerRangeLabel', () {
    test('singular, faixa e aberto', () {
      expect(pt.playerRangeLabel('1'), '1 jogador');
      expect(pt.playerRangeLabel('2'), '2 jogadores');
      expect(pt.playerRangeLabel('3-4'), '3-4 jogadores');
      expect(pt.playerRangeLabel('3–4'), '3-4 jogadores');
      expect(pt.playerRangeLabel('2 a 4'), '2-4 jogadores');
      expect(en.playerRangeLabel('2 a 4'), '2-4 players');
      expect(en.playerRangeLabel('2 to 4'), '2-4 players');
      expect(pt.playerRangeLabel('2+'), '2+ jogadores');
      expect(pt.playerRangeLabel('1+'), '1+ jogadores');
      expect(pt.playerRangeLabel('4-20+'), '4-20+ jogadores');
      expect(es.playerRangeLabel('1'), '1 jugador');
      expect(es.playerRangeLabel('3-4'), '3-4 jugadores');
    });

    test('até N, sentinela aberta e normalização', () {
      expect(pt.playerRangeLabel('até 4'), 'Até 4 jogadores');
      expect(pt.playerRangeLabel('até 1'), 'Até 1 jogador');
      expect(en.playerRangeLabel('up to 4'), 'Up to 4 players');
      expect(es.playerRangeLabel('hasta 4'), 'Hasta 4 jugadores');
      expect(pt.playerRangeLabel('0-4'), 'Até 4 jogadores');
      // Catálogo grava máximo aberto como 99/100.
      expect(pt.playerRangeLabel('2-99'), '2+ jogadores');
      expect(pt.playerRangeLabel('1-100'), '1+ jogadores');
      expect(pt.playerRangeLabel('4-2'), '2-4 jogadores');
      expect(pt.playerRangeLabel('2-2'), '2 jogadores');
      expect(pt.playerRangeLabel('1-1'), '1 jogador');
    });

    test('notas/unidade já presente não duplicam nem vazam', () {
      expect(pt.playerRangeLabel('1-8 (best with 4-6)'), '1-8 jogadores');
      expect(
        pt.playerRangeLabel('2 (standard duel; optional team mode)'),
        '2 jogadores',
      );
      expect(pt.playerRangeLabel('3-4 jogadores'), '3-4 jogadores');
      expect(en.playerRangeLabel('2-4 teams'), '2-4 players');
    });

    test('desconhecidos são omitidos', () {
      for (final raw in ['', '  ', 'Unknown', 'N/A', '-', '0', 'many']) {
        expect(pt.playerRangeLabel(raw), '', reason: raw);
      }
    });
  });

  group('P1-41 categoryLabel', () {
    test('conhecidas localizadas em pt/es/en', () {
      expect(pt.categoryLabel('Strategy'), 'Estratégia');
      expect(pt.categoryLabel('Party'), 'Festa');
      expect(pt.categoryLabel('Euro'), 'Euro');
      expect(pt.categoryLabel('Solo'), 'Solo');
      expect(pt.categoryLabel('Co-op'), 'Cooperativo');
      expect(pt.categoryLabel('Abstract'), 'Abstrato');
      expect(pt.categoryLabel('Family'), 'Família');
      expect(es.categoryLabel('Strategy'), 'Estrategia');
      expect(es.categoryLabel('Party'), 'Fiesta');
      expect(es.categoryLabel('Abstract'), 'Abstracto');
      expect(en.categoryLabel('Co-op'), 'Co-op');
    });

    test('caixa/acento/idioma gravado não vazam o valor cru', () {
      expect(pt.categoryLabel('strategy'), 'Estratégia');
      expect(pt.categoryLabel(' STRATEGY '), 'Estratégia');
      expect(pt.categoryLabel('Estratégia'), 'Estratégia');
      expect(en.categoryLabel('Estratégia'), 'Strategy');
      expect(en.categoryLabel('Familia'), 'Family');
      expect(pt.categoryLabel('coop'), 'Cooperativo');
      expect(pt.categoryLabel('Cooperative'), 'Cooperativo');
      expect(es.categoryLabel('Festa'), 'Fiesta');
    });

    test('vazia/placeholder vira "sem categoria" localizada', () {
      expect(pt.categoryLabel(''), 'Sem categoria');
      expect(pt.categoryLabel('  '), 'Sem categoria');
      expect(pt.categoryLabel('Unknown'), 'Sem categoria');
      expect(en.categoryLabel(''), 'No category');
      expect(es.categoryLabel(''), 'Sin categoría');
    });

    test('customizada legível, sem reescrever o que o usuário digitou', () {
      expect(pt.categoryLabel('Custom'), 'Custom');
      expect(pt.categoryLabel('custom'), 'Custom');
      expect(pt.categoryLabel('deck_building'), 'Deck building');
      expect(pt.categoryLabel('Sci-Fi'), 'Sci-Fi');
      // Chip de filtro passa o rótulo localizado pelo mesmo builder.
      expect(pt.categoryLabel('Todos'), 'Todos');
      expect(pt.categoryLabel('All'), 'Todos');
      expect(en.categoryLabel('Todos'), 'All');
    });
  });
}
