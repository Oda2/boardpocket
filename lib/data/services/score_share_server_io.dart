import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/score_session.dart';
import 'score_share_server_types.dart';
import 'score_share_snapshot.dart';

/// Hosts a tiny read-only HTTP page on the local network so guests on
/// the same Wi-Fi/hotspot can follow the score in a browser without
/// installing the app or using the internet.
///
/// Routes are scoped by a random token and only expose GET/HEAD:
///   `/s/<token>`            score page
///   `/s/<token>/events`     Server-Sent Events stream (live updates)
///   `/s/<token>/state.json` current snapshot (polling fallback)
class ScoreShareServer {
  /// Optional overrides used by tests; production binds all IPv4
  /// interfaces on an ephemeral port and advertises the best LAN IP.
  final InternetAddress? bindAddress;
  final String? publicHost;
  final int port;

  ScoreShareServer({this.bindAddress, this.publicHost, this.port = 0});

  static bool get isSupported => true;

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _requests;
  Timer? _heartbeat;
  ScoreShareSession? _session;
  String? _token;
  Map<String, Object?> _state = const {};
  Map<String, String> _labels = const {};
  final Set<HttpResponse> _clients = {};

  bool get isRunning => _server != null && _session != null;

  ScoreShareSession? get session => _session;

  Future<ScoreShareSession?> start({
    required ScoreSessionDetail detail,
    required Map<String, String> labels,
  }) async {
    if (isRunning) {
      _labels = Map.unmodifiable(labels);
      update(detail);
      return _session;
    }
    final host = await _resolveHost();
    if (host == null) {
      throw const ScoreShareException(
        'No local network address available for live sharing',
      );
    }
    _labels = Map.unmodifiable(labels);
    _state = buildScoreShareState(detail, _labels);
    final random = Random.secure();
    final tokenBytes = List<int>.generate(16, (_) => random.nextInt(256));
    _token = base64UrlEncode(tokenBytes).replaceAll('=', '');
    final server = await HttpServer.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      port,
      shared: false,
    );
    _server = server;
    _session = ScoreShareSession(
      url: 'http://$host:${server.port}/s/$_token',
      token: _token!,
    );
    _requests = server.listen(
      _handleRequest,
      onError: (_) {},
      cancelOnError: false,
    );
    _heartbeat = Timer.periodic(const Duration(seconds: 15), (_) {
      _broadcast(':\n\n');
    });
    return _session;
  }

  /// Replaces the live snapshot (called when a round is added, undone
  /// or the match finishes) and pushes it to every connected guest.
  void update(ScoreSessionDetail detail) {
    if (_server == null) return;
    _state = buildScoreShareState(detail, _labels);
    _broadcast('data: ${jsonEncode(_state)}\n\n');
  }

  Future<void> stop() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    final clients = _clients.toList();
    _clients.clear();
    for (final response in clients) {
      try {
        await response.close();
      } catch (_) {
        // Guest already disconnected.
      }
    }
    await _requests?.cancel();
    _requests = null;
    final server = _server;
    _server = null;
    _session = null;
    _token = null;
    if (server != null) {
      try {
        await server.close(force: true);
      } catch (_) {
        // Already closed.
      }
    }
  }

  Future<String?> _resolveHost() async {
    if (publicHost != null && publicHost!.trim().isNotEmpty) {
      return publicHost!.trim();
    }
    if (bindAddress != null) return bindAddress!.address;
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final candidates = <({String name, String address, int score})>[];
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.isLoopback || address.isLinkLocal) continue;
          candidates.add((
            name: interface.name,
            address: address.address,
            score: _addressScore(interface.name, address.address),
          ));
        }
      }
      if (candidates.isEmpty) return null;
      candidates.sort((a, b) => b.score.compareTo(a.score));
      return candidates.first.address;
    } catch (_) {
      return null;
    }
  }

  static int _addressScore(String name, String address) {
    var score = 0;
    if (address.startsWith('192.168.')) {
      score += 50;
    } else if (address.startsWith('10.')) {
      score += 40;
    } else if (address.startsWith('172.')) {
      final second = int.tryParse(address.split('.').elementAt(1)) ?? 0;
      if (second >= 16 && second <= 31) score += 40;
    }
    final lower = name.toLowerCase();
    if (lower.contains('wlan') ||
        lower.contains('wifi') ||
        lower.contains('swlan') ||
        lower.contains('ap') ||
        lower.contains('hotspot') ||
        lower == 'en0' ||
        lower == 'en1') {
      score += 10;
    }
    if (lower.contains('rmnet') ||
        lower.contains('ccmni') ||
        lower.contains('tun') ||
        lower.contains('docker') ||
        lower.contains('veth') ||
        lower.contains('br-')) {
      score -= 30;
    }
    return score;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    try {
      if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
        response.headers.set(HttpHeaders.allowHeader, 'GET, HEAD');
        await response.close();
        return;
      }
      final path = request.uri.path;
      if (path == '/favicon.ico') {
        response.statusCode = HttpStatus.noContent;
        await response.close();
        return;
      }
      final base = '/s/$_token';
      if (path == base || path == '$base/') {
        if (request.method == 'HEAD') {
          response.headers.contentType = ContentType.html;
          response.headers.contentLength = _htmlPage().length;
          await response.close();
          return;
        }
        response.headers.contentType = ContentType.html;
        response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        response.headers.set('X-Content-Type-Options', 'nosniff');
        response.headers.set(
          'Content-Security-Policy',
          "default-src 'none'; style-src 'unsafe-inline'; "
              "script-src 'unsafe-inline'; connect-src 'self'",
        );
        response.write(_htmlPage());
        await response.close();
        return;
      }
      if (path == '$base/state.json') {
        response.headers.contentType = ContentType.json;
        response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        response.write(jsonEncode(_state));
        await response.close();
        return;
      }
      if (path == '$base/events') {
        await _serveEvents(request, response);
        return;
      }
      response.statusCode = HttpStatus.notFound;
      response.headers.contentType = ContentType.text;
      response.write('Not found');
      await response.close();
    } catch (_) {
      try {
        await response.close();
      } catch (_) {
        // Connection gone.
      }
    }
  }

  Future<void> _serveEvents(HttpRequest request, HttpResponse response) async {
    response.statusCode = HttpStatus.ok;
    response.headers.set(
      HttpHeaders.contentTypeHeader,
      'text/event-stream; charset=utf-8',
    );
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache, no-store');
    response.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
    response.headers.set('X-Accel-Buffering', 'no');
    response.bufferOutput = false;
    response.write('retry: 1500\n\n');
    response.write('data: ${jsonEncode(_state)}\n\n');
    await response.flush();
    if (request.method == 'HEAD') {
      await response.close();
      return;
    }
    _clients.add(response);
    unawaited(
      response.done
          .whenComplete(() {
            _clients.remove(response);
          })
          .catchError((_) {}),
    );
  }

  void _broadcast(String payload) {
    if (_clients.isEmpty) return;
    for (final response in _clients.toList()) {
      try {
        response.write(payload);
        unawaited(
          response.flush().catchError((_) {
            _clients.remove(response);
          }),
        );
      } catch (_) {
        _clients.remove(response);
      }
    }
  }

  String _htmlPage() {
    final eventPath = jsonEncode('/s/$_token/events');
    final statePath = jsonEncode('/s/$_token/state.json');
    return '''<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#1f2937">
<title>BoardPocket - Placar ao vivo</title>
<style>
:root { color-scheme: light dark; --bg:#f6f4ef; --card:#ffffff; --ink:#1f2937; --muted:#6b7280; --line:#e5e0d8; --accent:#2f6f5e; --accent-bg:#e6f2ee; --warn:#9a6700; --warn-bg:#fff4d6; }
@media (prefers-color-scheme: dark) { :root { --bg:#111827; --card:#1f2937; --ink:#f3f4f6; --muted:#9ca3af; --line:#374151; --accent:#67c2a5; --accent-bg:#173a31; --warn:#f5d76e; --warn-bg:#3b3215; } }
* { box-sizing: border-box; }
body { margin:0; background:var(--bg); color:var(--ink); font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
main { max-width: 720px; margin: 0 auto; padding: 20px 16px 48px; }
header { margin-bottom: 18px; }
h1 { font-size: 1.55rem; line-height:1.2; margin:0 0 8px; overflow-wrap:anywhere; }
.chips { display:flex; flex-wrap:wrap; gap:8px; align-items:center; }
.chip { display:inline-flex; align-items:center; gap:6px; border-radius:999px; padding:4px 10px; font-size:.8rem; font-weight:700; background:var(--accent-bg); color:var(--accent); }
.chip.plain { background:transparent; color:var(--muted); font-weight:600; padding-left:0; }
.chip.warn { background:var(--warn-bg); color:var(--warn); }
.live-dot { width:8px; height:8px; border-radius:50%; background:currentColor; animation:pulse 1.6s infinite; }
@keyframes pulse { 0%,100% { opacity:1; } 50% { opacity:.35; } }
.players { display:flex; flex-direction:column; gap:10px; }
.player { background:var(--card); border:1px solid var(--line); border-radius:16px; padding:14px; display:grid; grid-template-columns:auto 1fr auto; gap:12px; align-items:center; }
.rank { width:32px; height:32px; border-radius:999px; background:var(--accent-bg); color:var(--accent); display:flex; align-items:center; justify-content:center; font-weight:800; }
.rank.gold { background:#f6e2a1; color:#3b2b00; box-shadow:inset 0 0 0 2px #d4a017; }
.rank.silver { background:#e5e7eb; color:#1f2937; box-shadow:inset 0 0 0 2px #9aa5b1; }
.rank.bronze { background:#f0c7a8; color:#3a1d0c; box-shadow:inset 0 0 0 2px #b87333; }
.name { font-weight:700; overflow-wrap:anywhere; }
.meta { color:var(--muted); font-size:.8rem; margin-top:2px; display:flex; gap:8px; flex-wrap:wrap; align-items:center; }
.winner { color:var(--accent); font-weight:700; }
.total { font-size:1.65rem; font-weight:800; font-variant-numeric:tabular-nums; text-align:right; }
.bar { grid-column:1 / -1; height:7px; border-radius:999px; background:var(--line); overflow:hidden; }
.bar > span { display:block; height:100%; background:var(--accent); border-radius:999px; }
.history { margin-top:26px; }
.history h2 { font-size:1rem; margin:0 0 8px; }
.round { background:var(--card); border:1px solid var(--line); border-radius:12px; padding:10px 12px; margin-bottom:8px; font-size:.9rem; }
.round-title { color:var(--muted); font-size:.78rem; font-weight:700; margin-bottom:4px; }
.round-entries { display:flex; flex-wrap:wrap; gap:6px 14px; }
.empty { color:var(--muted); text-align:center; padding:28px 12px; }
footer { margin-top:28px; color:var(--muted); font-size:.75rem; text-align:center; }
</style>
</head>
<body>
<main>
<header>
  <h1 id="title">BoardPocket</h1>
  <div class="chips">
    <span id="status" class="chip"><span class="live-dot"></span><span id="status-text"></span></span>
    <span id="round" class="chip plain"></span>
    <span id="target" class="chip warn" hidden></span>
  </div>
</header>
<section id="players" class="players"></section>
<section id="history" class="history" hidden>
  <h2 id="history-title"></h2>
  <div id="rounds"></div>
</section>
<footer>BoardPocket · <span id="updated"></span></footer>
</main>
<script>
const EVENT_URL = $eventPath;
const STATE_URL = $statePath;
let state = null;
function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined && text !== null) node.textContent = String(text);
  return node;
}
function formatPoints(value) {
  const n = Number(value || 0);
  return n > 0 ? '+' + n : String(n);
}
function render(next) {
  state = next || {};
  const labels = state.labels || {};
  const finished = !!state.finished;
  document.getElementById('title').textContent = state.title || 'BoardPocket';
  const status = document.getElementById('status');
  status.className = finished ? 'chip' : 'chip';
  const dot = status.querySelector('.live-dot');
  if (dot) dot.style.display = finished ? 'none' : '';
  document.getElementById('status-text').textContent = finished ? (labels.finished || 'Finished') : (labels.live || 'Live');
  let roundText = (labels.round || 'Round {round}').replace('{round}', String(state.roundNumber || 1));
  if (!finished && (state.roundsPlayed || 0) === 0) {
    roundText += ' · ' + (labels.waiting || 'Waiting for the first round');
  }
  document.getElementById('round').textContent = roundText;
  const target = document.getElementById('target');
  if (state.target) {
    target.hidden = false;
    target.textContent = (labels.target || 'Target: {target}').replace('{target}', String(state.target));
  } else if (state.targetReached) {
    target.hidden = false;
    target.textContent = labels.targetReached || 'Target reached';
  } else {
    target.hidden = true;
  }
  const players = document.getElementById('players');
  players.textContent = '';
  const list = state.players || [];
  if (list.length === 0) {
    players.appendChild(el('div', 'empty', labels.waiting || 'Waiting for the first round'));
  }
  const hasScores = (state.roundsPlayed || 0) > 0 && list.some(function (p) { return Number(p.total || 0) !== 0; });
  for (const player of list) {
    const card = el('div', 'player');
    const showMedal = (finished || hasScores) && player.placement >= 1 && player.placement <= 3;
    const medalClass = showMedal ? ['', ' gold', ' silver', ' bronze'][player.placement] : '';
    const rank = el('div', 'rank' + medalClass, '#' + (player.placement || ''));
    const info = el('div');
    const name = el('div', 'name', player.name || '');
    info.appendChild(name);
    const meta = el('div', 'meta');
    if (player.winner) meta.appendChild(el('span', 'winner', labels.winner || 'Winner'));
    if ((state.roundsPlayed || 0) > 0 && player.lastRound !== null && player.lastRound !== undefined) {
      meta.appendChild(el('span', '', (labels.lastRound || 'Last round') + ': ' + formatPoints(player.lastRound)));
    }
    if (meta.childNodes.length) info.appendChild(meta);
    const total = el('div', 'total', player.total);
    card.appendChild(rank);
    card.appendChild(info);
    card.appendChild(total);
    if (state.target && state.target > 0) {
      const pct = Math.max(0, Math.min(100, Math.round((Number(player.total || 0) / state.target) * 100)));
      const bar = el('div', 'bar');
      const fill = el('span');
      fill.style.width = pct + '%';
      bar.appendChild(fill);
      card.appendChild(bar);
    }
    players.appendChild(card);
  }
  const history = document.getElementById('history');
  const rounds = state.rounds || [];
  if (rounds.length > 0) {
    history.hidden = false;
    document.getElementById('history-title').textContent = labels.history || 'Round history';
    const container = document.getElementById('rounds');
    container.textContent = '';
    for (let i = rounds.length - 1; i >= 0; i--) {
      const round = rounds[i];
      const box = el('div', 'round');
      const title = (labels.round || 'Round {round}').replace('{round}', String(round.round || (i + 1)));
      box.appendChild(el('div', 'round-title', title));
      const entries = el('div', 'round-entries');
      for (const entry of (round.entries || [])) {
        entries.appendChild(el('span', '', (entry.name || '') + ' ' + formatPoints(entry.points)));
      }
      box.appendChild(entries);
      container.appendChild(box);
    }
  } else {
    history.hidden = true;
  }
  document.getElementById('updated').textContent = new Date().toLocaleTimeString();
}
function load() {
  fetch(STATE_URL, {cache: 'no-store'}).then(function (r) { return r.json(); }).then(render).catch(function () {});
}
render({labels:{},players:[],rounds:[]});
let source = null;
function connect() {
  if (typeof EventSource === 'undefined') {
    load();
    setInterval(load, 2000);
    return;
  }
  if (source) source.close();
  source = new EventSource(EVENT_URL);
  source.onmessage = function (event) {
    try { render(JSON.parse(event.data)); } catch (_) {}
  };
  source.onerror = function () {
    if (source) source.close();
    setTimeout(connect, 1500);
  };
}
connect();
</script>
</body>
</html>
''';
  }
}
