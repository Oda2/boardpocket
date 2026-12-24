import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:boardpocket/data/services/tutorial_search.dart';

void main() {
  group('TutorialSearch.youtube', () {
    test('portuguese searches in pt-BR with a Portuguese query', () {
      final uri = TutorialSearch.youtube('Catan', 'pt');
      expect(uri.host, 'www.youtube.com');
      expect(uri.path, '/results');
      expect(uri.queryParameters['hl'], 'pt-BR');
      expect(uri.queryParameters['search_query'], contains('Catan'));
      expect(uri.queryParameters['search_query'], contains('como jogar'));
    });

    test('english searches in English', () {
      final uri = TutorialSearch.youtube('Catan', 'en');
      expect(uri.queryParameters['hl'], 'en');
      expect(uri.queryParameters['search_query'], contains('Catan'));
      expect(uri.queryParameters['search_query'], contains('how to play'));
    });

    test('spanish searches in Spanish', () {
      final uri = TutorialSearch.youtube('Catan', 'es');
      expect(uri.queryParameters['hl'], 'es');
      expect(uri.queryParameters['search_query'], contains('Catan'));
      expect(uri.queryParameters['search_query'], contains('cómo jugar'));
    });

    test('unknown locale falls back to English', () {
      final uri = TutorialSearch.youtube('Catan', 'xx');
      expect(uri.queryParameters['hl'], 'en');
      expect(uri.queryParameters['search_query'], contains('how to play'));
    });

    test('trims the title and encodes special characters', () {
      final uri = TutorialSearch.youtube('  Jogo da Vida & Cia  ', 'pt');
      expect(
        uri.queryParameters['search_query'],
        startsWith('Jogo da Vida & Cia tutorial'),
      );
      expect(uri.toString(), contains('Jogo+da+Vida+%26+Cia'));
    });
  });

  group('TutorialSearch metadata helpers', () {
    test('maps locales to interface and accept languages', () {
      expect(TutorialSearch.interfaceLanguage('pt'), 'pt-BR');
      expect(TutorialSearch.interfaceLanguage('es'), 'es');
      expect(TutorialSearch.interfaceLanguage('en'), 'en');
      expect(TutorialSearch.interfaceLanguage('xx'), 'en');
      expect(TutorialSearch.acceptLanguage('pt'), startsWith('pt-BR'));
      expect(TutorialSearch.acceptLanguage('es'), startsWith('es-ES'));
      expect(TutorialSearch.acceptLanguage('en'), startsWith('en-US'));
      expect(TutorialSearch.acceptLanguage('xx'), startsWith('en-US'));
    });

    test('builds a watch URL and trims the id', () {
      final uri = TutorialSearch.watch('  abc123  ');
      expect(uri.host, 'www.youtube.com');
      expect(uri.path, '/watch');
      expect(uri.queryParameters['v'], 'abc123');
    });
  });

  group('TutorialSearch.openVideo', () {
    test('opens the video externally', () async {
      final launched = <Uri>[];
      final ok = await TutorialSearch.openVideo(
        'abc123',
        launcher: (uri, mode) async {
          launched.add(uri);
          expect(mode, LaunchMode.externalApplication);
          return true;
        },
      );
      expect(ok, isTrue);
      expect(launched.single, TutorialSearch.watch('abc123'));
    });

    test('does not launch when the video id is empty', () async {
      var called = false;
      final ok = await TutorialSearch.openVideo(
        '   ',
        launcher: (uri, mode) async {
          called = true;
          return true;
        },
      );
      expect(ok, isFalse);
      expect(called, isFalse);
    });
  });

  group('TutorialSearch.open', () {
    test('opens the localized search externally', () async {
      final launched = <Uri>[];
      final ok = await TutorialSearch.open(
        'Catan',
        'pt',
        launcher: (uri, mode) async {
          launched.add(uri);
          expect(mode, LaunchMode.externalApplication);
          return true;
        },
      );
      expect(ok, isTrue);
      expect(launched.single, TutorialSearch.youtube('Catan', 'pt'));
    });

    test('does not launch when the title is empty', () async {
      var called = false;
      final ok = await TutorialSearch.open(
        '   ',
        'en',
        launcher: (uri, mode) async {
          called = true;
          return true;
        },
      );
      expect(ok, isFalse);
      expect(called, isFalse);
    });

    test('falls back to the default launch mode when external fails', () async {
      final modes = <LaunchMode>[];
      final ok = await TutorialSearch.open(
        'Catan',
        'es',
        launcher: (uri, mode) async {
          modes.add(mode);
          return mode == LaunchMode.platformDefault;
        },
      );
      expect(ok, isTrue);
      expect(modes, [
        LaunchMode.externalApplication,
        LaunchMode.platformDefault,
      ]);
    });
  });
}
