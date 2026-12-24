import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:boardpocket/data/services/tutorial_video_service.dart';

String _htmlWithRenderers(
  List<Map<String, Object?>> renderers, {
  String key = 'videoRenderer',
  String marker = 'var ytInitialData',
}) {
  final data = {
    'contents': [
      for (final renderer in renderers) {key: renderer},
    ],
  };
  return '<html><script>$marker = ${jsonEncode(data)};</script></html>';
}

Map<String, Object?> _simplerRenderer(
  String id,
  String title, {
  String channel = 'Canal',
  String duration = '1:00',
}) => {
  'videoId': id,
  'title': {
    'runs': [
      {'text': title},
    ],
  },
  'ownerText': {
    'runs': [
      {'text': channel},
    ],
  },
  'lengthText': {'simpleText': duration},
};

void main() {
  group('TutorialVideo', () {
    test('exposes thumbnail and watch URL and compares by value', () {
      const video = TutorialVideo(
        id: 'abc123',
        title: 'Como jogar',
        channel: 'Canal',
        duration: '8:24',
      );
      expect(video.thumbnailUrl, 'https://i.ytimg.com/vi/abc123/mqdefault.jpg');
      expect(
        video.watchUri,
        Uri.parse('https://www.youtube.com/watch?v=abc123'),
      );
      expect(
        video,
        const TutorialVideo(
          id: 'abc123',
          title: 'Como jogar',
          channel: 'Canal',
          duration: '8:24',
        ),
      );
      expect(
        video.hashCode,
        const TutorialVideo(
          id: 'abc123',
          title: 'Como jogar',
          channel: 'Canal',
          duration: '8:24',
        ).hashCode,
      );
      expect(
        video,
        isNot(
          const TutorialVideo(
            id: 'abc123',
            title: 'Outro',
            channel: 'Canal',
            duration: '8:24',
          ),
        ),
      );
      expect(
        const TutorialVideoException('boom').toString(),
        'TutorialVideoException(boom)',
      );
    });
  });

  group('TutorialVideoService.parseVideos', () {
    test('parses desktop videoRenderer cards and skips unusable ones', () {
      final html = _htmlWithRenderers([
        {
          'videoId': 'vid1',
          'title': {
            'runs': [
              {'text': 'How to play Catan'},
            ],
          },
          'ownerText': {
            'runs': [
              {'text': 'Channel One'},
            ],
          },
          'lengthText': {'simpleText': '8:24'},
        },
        {
          'videoId': 'vid1',
          'title': {'simpleText': 'Duplicate should be skipped'},
        },
        {
          'navigationEndpoint': {
            'watchEndpoint': {'videoId': 'vid2'},
          },
          'headline': {
            'runs': [
              {'text': 'Fallback title'},
            ],
          },
          'shortBylineText': {'simpleText': 'Channel Two'},
        },
        {'videoId': 'missing-title'},
        {
          'title': {'simpleText': 'missing id'},
        },
        {'videoId': 123, 'title': 'Non-string id'},
        {'videoId': 'plain-title', 'title': 'Plain title'},
        {
          'videoId': 'empty-title',
          'title': {'simpleText': '   '},
        },
        {
          'videoId': 'noduration',
          'title': {'content': 'Content title'},
        },
      ]);

      final videos = TutorialVideoService.parseVideos(html);

      expect(videos, hasLength(4));
      expect(videos[0].id, 'vid1');
      expect(videos[0].title, 'How to play Catan');
      expect(videos[0].channel, 'Channel One');
      expect(videos[0].duration, '8:24');
      expect(videos[1].id, 'vid2');
      expect(videos[1].title, 'Fallback title');
      expect(videos[1].channel, 'Channel Two');
      expect(videos[1].duration, '');
      expect(videos[2].title, 'Plain title');
      expect(videos[2].channel, '');
      expect(videos[3].title, 'Content title');
      expect(videos[3].duration, '');
    });

    test('parses mobile videoWithContextRenderer pages', () {
      final html = _htmlWithRenderers([
        {
          'videoId': 'mob1',
          'headline': {
            'runs': [
              {'text': 'Mobile headline'},
            ],
          },
          'longBylineText': {
            'runs': [
              {'text': 'Mobile channel'},
            ],
          },
          'lengthText': {'simpleText': '10:01'},
        },
      ], key: 'videoWithContextRenderer');

      final videos = TutorialVideoService.parseVideos(html);
      expect(videos.single.id, 'mob1');
      expect(videos.single.title, 'Mobile headline');
      expect(videos.single.channel, 'Mobile channel');
      expect(videos.single.duration, '10:01');
    });

    test('handles JS-escaped string payloads from the mobile page', () {
      final data = {
        'contents': [
          {
            'videoWithContextRenderer': {
              'videoId': 'escaped1',
              'headline': {
                'runs': [
                  {'text': 'Catan tutorial'},
                ],
              },
              'ownerText': {'simpleText': 'Canal'},
            },
          },
        ],
      };
      final encoded = jsonEncode(data).codeUnits
          .map((code) => '\\x${code.toRadixString(16).padLeft(2, '0')}')
          .join();
      final html = "<script>var ytInitialData = '$encoded';</script>";

      final videos = TutorialVideoService.parseVideos(html);
      expect(videos.single.id, 'escaped1');
      expect(videos.single.title, 'Catan tutorial');
      expect(videos.single.channel, 'Canal');
    });

    test('decodes JS escapes and HTML entities', () {
      final rawJs =
          r'''{\x22videoRenderer\x22:{\x22videoId\x22:\x22esc1\x22,\x22title\x22:{\x22runs\x22:[{\x22text\x22:\x22A\u0042\u{43}\x44\\nCaf\xe9 &amp; Cia\x22}]},\x22ownerText\x22:{\x22runs\x22:[{\x22text\x22:\x22Rock &#39;n&#x27; Roll &quot;TV&quot; &lt;3&gt; a&nbsp;b&#x1F600; &bogus;\x22}]},\x22lengthText\x22:{\x22simpleText\x22:\x22\x31\x3a\x30\x30\x22}}}''';
      final videos = TutorialVideoService.parseVideos(
        "<script>var ytInitialData = '$rawJs';</script>",
      );

      expect(videos.single.title, 'ABCD\nCafé & Cia');
      expect(videos.single.channel, 'Rock \'n\' Roll "TV" <3> a b😀 &bogus;');
      expect(videos.single.duration, '1:00');
    });

    test('understands JSON.parse wrappers and window assignments', () {
      final json = jsonEncode({
        'contents': [
          {
            'videoRenderer': {
              'videoId': 'wrapped1',
              'title': {'simpleText': 'Wrapped'},
            },
          },
        ],
      });

      expect(
        TutorialVideoService.parseVideos(
          "<script>window['ytInitialData'] = JSON.parse('$json');</script>",
        ).single.id,
        'wrapped1',
      );
      expect(
        TutorialVideoService.parseVideos(
          '<script>window.ytInitialData = $json;</script>',
        ).single.id,
        'wrapped1',
      );
    });

    test('respects the limit and ignores non-positive limits', () {
      final html = _htmlWithRenderers([
        _simplerRenderer('a', 'First'),
        _simplerRenderer('b', 'Second'),
        _simplerRenderer('c', 'Third'),
      ]);

      expect(
        TutorialVideoService.parseVideos(html, limit: 2).map((v) => v.id),
        ['a', 'b'],
      );
      expect(TutorialVideoService.parseVideos(html, limit: 0), isEmpty);
      expect(TutorialVideoService.parseVideos(html, limit: -1), isEmpty);
    });

    test('returns no videos for missing or malformed data', () {
      expect(TutorialVideoService.parseVideos(''), isEmpty);
      expect(TutorialVideoService.parseVideos('<html></html>'), isEmpty);
      expect(
        TutorialVideoService.parseVideos(
          '<script>var ytInitialData = {broken;</script>',
        ),
        isEmpty,
      );
      expect(
        TutorialVideoService.parseVideos(
          "<script>var ytInitialData = 'unterminated;</script>",
        ),
        isEmpty,
      );
      expect(
        TutorialVideoService.parseVideos(
          "<script>var ytInitialData = 'unterminated\\';</script>",
        ),
        isEmpty,
      );
      expect(
        TutorialVideoService.parseVideos(
          '<script>var ytInitialData = null;</script>',
        ),
        isEmpty,
      );
      expect(
        TutorialVideoService.parseVideos(
          "<script>var ytInitialData = JSON.parse('not json');</script>",
        ),
        isEmpty,
      );
      expect(
        TutorialVideoService.parseVideos(
          '<script>var ytInitialData = {</script>',
        ),
        isEmpty,
      );
      expect(
        TutorialVideoService.parseVideos('<script>var ytInitialData ='),
        isEmpty,
      );
      expect(
        TutorialVideoService.parseVideos(
          '<script>var ytInitialData = {"videoRenderer":"not a map"};</script>',
        ),
        isEmpty,
      );
    });
  });

  group('TutorialVideoService.searchVideos', () {
    test('requests localized results and parses them', () async {
      late http.Request captured;
      final service = TutorialVideoService(
        client: MockClient((request) async {
          captured = request;
          return http.Response.bytes(
            utf8.encode(
              _htmlWithRenderers([
                _simplerRenderer('abc', 'Catan tutorial', channel: 'Canal PT'),
              ]),
            ),
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      );

      final videos = await service.searchVideos('Catan', 'pt', limit: 3);

      expect(captured.method, 'GET');
      expect(captured.url.host, 'www.youtube.com');
      expect(captured.url.path, '/results');
      expect(captured.url.queryParameters['hl'], 'pt-BR');
      expect(
        captured.url.queryParameters['search_query'],
        'Catan tutorial como jogar',
      );
      expect(captured.headers['Accept-Language'], startsWith('pt-BR'));
      expect(captured.headers['User-Agent'], contains('Mozilla/5.0'));
      expect(captured.headers['Cookie'], contains('CONSENT'));
      expect(videos.single.id, 'abc');
      expect(videos.single.title, 'Catan tutorial');
    });

    test('returns no videos for an empty title without a request', () async {
      var requested = false;
      final service = TutorialVideoService(
        client: MockClient((_) async {
          requested = true;
          return http.Response('', 200);
        }),
      );

      expect(await service.searchVideos('   ', 'en'), isEmpty);
      expect(requested, isFalse);
    });

    test('throws when YouTube answers with an error status', () async {
      final service = TutorialVideoService(
        client: MockClient((_) async => http.Response('unavailable', 503)),
      );

      await expectLater(
        service.searchVideos('Catan', 'en'),
        throwsA(
          isA<TutorialVideoException>().having(
            (error) => error.reason,
            'reason',
            'HTTP 503',
          ),
        ),
      );
    });

    test('throws when the request fails', () async {
      final service = TutorialVideoService(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );

      await expectLater(
        service.searchVideos('Catan', 'en'),
        throwsA(
          isA<TutorialVideoException>().having(
            (error) => error.reason,
            'reason',
            startsWith('network:'),
          ),
        ),
      );
    });

    test('throws when YouTube returns no videos', () async {
      final service = TutorialVideoService(
        client: MockClient((_) async => http.Response('<html></html>', 200)),
      );

      await expectLater(
        service.searchVideos('Catan', 'en'),
        throwsA(
          isA<TutorialVideoException>().having(
            (error) => error.reason,
            'reason',
            'no videos found',
          ),
        ),
      );
    });

    test('throws a timeout when YouTube takes too long', () async {
      final pending = Completer<http.Response>();
      final service = TutorialVideoService(
        client: MockClient((_) => pending.future),
        timeout: const Duration(milliseconds: 10),
      );

      await expectLater(
        service.searchVideos('Catan', 'en'),
        throwsA(
          isA<TutorialVideoException>().having(
            (error) => error.reason,
            'reason',
            'timeout',
          ),
        ),
      );
    });
  });
}
