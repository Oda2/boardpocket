import '../models/mesa_models.dart';

/// Builds the shareable invite for a scheduled match: an `.ics`
/// calendar file (Google Calendar, iPhone, Outlook) and a plain
/// text version for WhatsApp. Pure functions, no platform calls.
class CalendarInviteService {
  const CalendarInviteService();

  static String _utc(DateTime value) {
    final u = value.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year}${two(u.month)}${two(u.day)}T'
        '${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
  }

  static String _escape(String value) => value
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\n', '\\n');

  /// RFC 5545 calendar with one VEVENT. Lines end CRLF as the spec
  /// (and iOS) expects.
  String buildIcs(
    ScheduledMatch match, {
    required String title,
    String? description,
    DateTime? stamp,
  }) {
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//BoardPocket//Scheduled Match//EN',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'BEGIN:VEVENT',
      'UID:${match.id}@boardpocket',
      'DTSTAMP:${_utc(stamp ?? DateTime.now())}',
      'DTSTART:${_utc(match.scheduledAt)}',
      'DTEND:${_utc(match.endsAt)}',
      'SUMMARY:${_escape(title)}',
      if (match.location != null && match.location!.trim().isNotEmpty)
        'LOCATION:${_escape(match.location!.trim())}',
      if (description != null && description.trim().isNotEmpty)
        'DESCRIPTION:${_escape(description.trim())}',
      'BEGIN:VALARM',
      'TRIGGER:-PT1H',
      'ACTION:DISPLAY',
      'DESCRIPTION:${_escape(title)}',
      'END:VALARM',
      'END:VEVENT',
      'END:VCALENDAR',
    ];
    return '${lines.join('\r\n')}\r\n';
  }

  String icsFileName(ScheduledMatch match) {
    final slug = match.gameTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return 'boardpocket-${slug.isEmpty ? 'partida' : slug}.ics';
  }

  /// Direct WhatsApp share link (opens the app when installed).
  Uri whatsappUri(String text) => Uri.https('wa.me', '/', {'text': text});

  /// Direct Telegram share link (opens the app when installed).
  Uri telegramUri(String text) =>
      Uri.https('t.me', '/share/url', {'url': text, 'text': text});

  /// Plain-text invite (WhatsApp etc). Labels come localized from
  /// the caller so this stays language-agnostic.
  String buildShareText(
    ScheduledMatch match, {
    required String title,
    required String whenLabel,
    required String whenText,
    String? whereLabel,
    String? whoLabel,
  }) {
    final buffer = StringBuffer()
      ..writeln('🎲 $title')
      ..writeln('$whenLabel: $whenText');
    if (match.location != null && match.location!.trim().isNotEmpty) {
      buffer.writeln('${whereLabel ?? ''}: ${match.location!.trim()}');
    }
    if (match.playerNames.isNotEmpty) {
      buffer.writeln('${whoLabel ?? ''}: ${match.playerNames.join(', ')}');
    }
    if (match.notes != null && match.notes!.trim().isNotEmpty) {
      buffer.writeln(match.notes!.trim());
    }
    return buffer.toString().trim();
  }
}
