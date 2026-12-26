import 'score_rules.dart';

/// Kind of a card recognized from a photo of a Flip 7 line.
enum RecognizedCardKind { number, modifier, multiplier }

/// One card mapped from OCR text to its scoring token.
class RecognizedCard {
  final RecognizedCardKind kind;

  /// Number card value (0-12), signed modifier (+2..+10 / -2..-10),
  /// or 2 for x2.
  final int value;

  /// Original OCR fragment, kept for diagnostics/tests.
  final String raw;

  const RecognizedCard({
    required this.kind,
    required this.value,
    required this.raw,
  });

  /// Token accepted by [ScoreRules.scoreCards].
  String get token => switch (kind) {
    RecognizedCardKind.number => '$value',
    RecognizedCardKind.modifier => value < 0 ? '$value' : '+$value',
    RecognizedCardKind.multiplier => 'x2',
  };

  /// Per-card points suggestion; x2 has no fixed points (it doubles).
  int? get points => kind == RecognizedCardKind.multiplier ? null : value;
}

/// Result of reading a card photo: mapped cards plus the suggested round
/// score computed with the same rules used by the Score Keeper.
class CardRecognitionResult {
  final List<RecognizedCard> cards;

  const CardRecognitionResult({required this.cards});

  bool get isEmpty => cards.isEmpty;

  /// Comma-separated declaration ready to put in the player's card field.
  String get declaration => cards.map((card) => card.token).join(', ');

  /// Flip 7 score; null when no card was recognized.
  CardScore? get score => isEmpty ? null : ScoreRules.scoreCards(declaration);

  /// Plain sum for generic numbered-card games: no bust, no bonus.
  int? get simplePoints =>
      isEmpty ? null : ScoreRules.simpleCardSum(declaration);

  CardRecognitionResult without(int index) => CardRecognitionResult(
    cards: List.unmodifiable([
      for (var i = 0; i < cards.length; i++)
        if (i != index) cards[i],
    ]),
  );
}

/// One OCR block with its bounding box (image pixels), when the
/// platform recognizer provides geometry. Corner indices printed
/// twice on the same card (top-left + bottom-right) arrive as two
/// small diagonal blocks with the same value; geometry lets the
/// parser count that card once instead of inventing a bust.
class RecognizedTextBlock {
  final String text;
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;

  const RecognizedTextBlock(
    this.text, {
    this.left,
    this.top,
    this.right,
    this.bottom,
  });

  bool get hasGeometry =>
      left != null && top != null && right != null && bottom != null;

  double get _width => (right ?? 0) - (left ?? 0);
  double get _height => (bottom ?? 0) - (top ?? 0);

  /// True when [other] looks like the opposite corner index of the
  /// same card: similar small size, diagonally offset (no overlap
  /// on either axis), within a plausible card span. Two separate
  /// cards side by side overlap vertically, stacked cards overlap
  /// horizontally, so neither is merged. The confirmation dialog
  /// stays editable for any remaining ambiguity.
  bool isOppositeCornerOf(RecognizedTextBlock other) {
    if (!hasGeometry || !other.hasGeometry) return false;
    final xDisjoint = right! <= other.left! || other.right! <= left!;
    final yDisjoint = bottom! <= other.top! || other.bottom! <= top!;
    if (!xDisjoint || !yDisjoint) return false;
    final w = _width > other._width ? _width : other._width;
    final h = _height > other._height ? _height : other._height;
    if (w <= 0 || h <= 0) return false;
    final dx = ((left! + right!) / 2 - (other.left! + other.right!) / 2).abs();
    final dy = ((top! + bottom!) / 2 - (other.top! + other.bottom!) / 2).abs();
    // Corner indices sit roughly one card apart, not across the table.
    return dx <= w * 12 && dy <= h * 16;
  }
}

/// ML Kit-free parser so recognition can be unit-tested and tuned
/// independently from the platform plugin. It understands Flip 7 card
/// faces with both the number and its written name ("12 TWELVE"),
/// modifiers (+2/+4/+6/+8/+10 and the red -2/-4/-6/-8/-10) and
/// the x2 card.
class CardRecognitionParser {
  /// OCR recognizes numbered cards from 0 to 100 (not just Flip 7's
  /// 0-13 range), so other enumerated card games work with the same
  /// scanner. Adjust these bounds if a game uses a different range.
  static const int minCardNumber = 0;
  static const int maxCardNumber = 100;

  static const Map<String, int> _numberWords = {
    'zero': 0,
    'one': 1,
    'um': 1,
    'uma': 1,
    'uno': 1,
    'un': 1,
    'two': 2,
    'dois': 2,
    'duas': 2,
    'dos': 2,
    'three': 3,
    'tres': 3,
    'four': 4,
    'quatro': 4,
    'cuatro': 4,
    'five': 5,
    'cinco': 5,
    'six': 6,
    'seis': 6,
    'seven': 7,
    'sete': 7,
    'siete': 7,
    'eight': 8,
    'oito': 8,
    'ocho': 8,
    'nine': 9,
    'nove': 9,
    'nueve': 9,
    'ten': 10,
    'dez': 10,
    'diez': 10,
    'eleven': 11,
    'onze': 11,
    'once': 11,
    'twelve': 12,
    'doze': 12,
    'doce': 12,
    'thirteen': 13,
    'treze': 13,
    'trece': 13,
  };

  static final RegExp _flip7Phrase = RegExp(
    r'\b(?:flip\s*7|virar\s*7|flip7)\b',
    caseSensitive: false,
  );
  static final RegExp _modifierPattern = RegExp(r'\+\s*(10|[2468])(?!\d)');
  // Red negative modifiers. The sign may arrive after the number
  // when the card lies upside down on the table ("8 -" for -8), and
  // OCR may emit a unicode minus/en dash instead of '-'.
  static final RegExp _negativeModifierPattern = RegExp(
    r'(?<![\d+])[-\u2212\u2013\u2014]\s*(10|[2468])(?!\d)',
  );
  static final RegExp _trailingNegativePattern = RegExp(
    r'(?<![\d+])(10|[2468])\s+[-\u2212\u2013\u2014](?!\s*\d)',
  );
  static final RegExp _multiplierPattern = RegExp(
    r'(?<![a-z0-9])(?:[x×]\s*2|2\s*[x×])(?![0-9])',
    caseSensitive: false,
  );
  static final RegExp _numberPattern = RegExp(r'(?<![\d+\-])\b\d+\b(?![\d])');
  static final RegExp _wordPattern = RegExp(
    r'\b(?:' +
        (_numberWords.keys.toList()
              ..sort((a, b) => b.length.compareTo(a.length)))
            .join('|') +
        r')\b',
    caseSensitive: false,
  );

  /// Parses OCR blocks (one block per card/line) into mapped cards.
  static CardRecognitionResult parse(List<String> blocks) =>
      parseBlocks([for (final block in blocks) RecognizedTextBlock(block)]);

  /// Geometry-aware parse: a lone number block that is the opposite
  /// corner index of an already-counted card with the same value is
  /// skipped, so one physical card never reads as a duplicate/bust.
  static CardRecognitionResult parseBlocks(List<RecognizedTextBlock> blocks) {
    final cards = <RecognizedCard>[];
    final countedCorners = <(int, RecognizedTextBlock)>[];
    for (final block in blocks) {
      final before = cards.length;
      _parseBlock(block.text, cards);
      final added = cards.sublist(before);
      final loneNumber =
          added.length == 1 &&
          added.single.kind == RecognizedCardKind.number &&
          block.hasGeometry;
      if (loneNumber) {
        final value = added.single.value;
        final isCorner = countedCorners.any(
          (entry) => entry.$1 == value && entry.$2.isOppositeCornerOf(block),
        );
        if (isCorner) {
          cards.removeLast();
          continue;
        }
        countedCorners.add((value, block));
      }
    }
    return CardRecognitionResult(cards: List.unmodifiable(cards));
  }

  /// Convenience for plain recognized text: parses as one block.
  static CardRecognitionResult parseText(String text) => parse([text]);

  static void _parseBlock(String raw, List<RecognizedCard> out) {
    if (raw.trim().isEmpty) return;
    final normalized = _normalize(raw);
    final masked = List<String>.from(normalized.split(''));
    final items = <({int index, RecognizedCard card})>[];

    void mask(int start, int end) {
      for (var i = start; i < end && i < masked.length; i++) {
        masked[i] = ' ';
      }
    }

    String maskedString() => masked.join();

    // The "FLIP 7" title/bonus text must not be read as a number card 7.
    for (final match in _flip7Phrase.allMatches(normalized)) {
      mask(match.start, match.end);
    }
    for (final match in _multiplierPattern.allMatches(maskedString())) {
      items.add((
        index: match.start,
        card: RecognizedCard(
          kind: RecognizedCardKind.multiplier,
          value: 2,
          raw: match.group(0)!,
        ),
      ));
      mask(match.start, match.end);
    }
    for (final match in _modifierPattern.allMatches(maskedString())) {
      items.add((
        index: match.start,
        card: RecognizedCard(
          kind: RecognizedCardKind.modifier,
          value: int.parse(match.group(1)!),
          raw: match.group(0)!,
        ),
      ));
      mask(match.start, match.end);
    }
    for (final pattern in [
      _negativeModifierPattern,
      _trailingNegativePattern,
    ]) {
      for (final match in pattern.allMatches(maskedString())) {
        items.add((
          index: match.start,
          card: RecognizedCard(
            kind: RecognizedCardKind.modifier,
            value: -int.parse(match.group(1)!),
            raw: match.group(0)!,
          ),
        ));
        mask(match.start, match.end);
      }
    }

    final afterModifiers = maskedString();
    final numericCounts = <int, int>{};
    for (final match in _numberPattern.allMatches(afterModifiers)) {
      final value = int.parse(match.group(0)!);
      if (value < minCardNumber || value > maxCardNumber) continue;
      numericCounts[value] = (numericCounts[value] ?? 0) + 1;
      items.add((
        index: match.start,
        card: RecognizedCard(
          kind: RecognizedCardKind.number,
          value: value,
          raw: match.group(0)!,
        ),
      ));
    }

    // A card shows both "12" and "TWELVE": count the numeric form and
    // ignore the matching word in the same block so a card is never
    // counted twice (which would look like a bust).
    final remainingCounts = Map<int, int>.from(numericCounts);
    for (final match in _wordPattern.allMatches(afterModifiers)) {
      final word = match.group(0)!;
      final value = _numberWords[word];
      if (value == null) continue;
      final remaining = remainingCounts[value] ?? 0;
      if (remaining > 0) {
        remainingCounts[value] = remaining - 1;
        continue;
      }
      items.add((
        index: match.start,
        card: RecognizedCard(
          kind: RecognizedCardKind.number,
          value: value,
          raw: word,
        ),
      ));
    }

    items.sort((a, b) => a.index.compareTo(b.index));
    for (final item in items) {
      out.add(item.card);
    }
  }

  /// Lowercases and strips common accents while preserving length so
  /// regex match indexes can still mask the original text.
  static String _normalize(String input) {
    const accents = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ó': 'o',
      'ò': 'o',
      'ô': 'o',
      'õ': 'o',
      'ö': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
    };
    final buffer = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final replacement = accents[char] ?? char;
      if (replacement == '\n' || replacement == '\r' || replacement == '\t') {
        buffer.write(' ');
      } else {
        buffer.write(replacement);
      }
    }
    return buffer.toString();
  }
}

/// Platform text recognizer abstraction. The ML Kit implementation is
/// selected through a conditional export so web builds never import
/// dart:io/plugin code.
abstract class CardTextRecognizer {
  bool get isSupported;

  /// Returns OCR text blocks (with geometry when available) from
  /// the image at [imagePath].
  Future<List<RecognizedTextBlock>> recognizeBlocks(String imagePath);
}

class CardRecognitionException implements Exception {
  const CardRecognitionException(this.message);
  final String message;

  @override
  String toString() => 'CardRecognitionException: $message';
}

/// Returned on platforms where ML Kit text recognition is unavailable.
class UnsupportedCardTextRecognizer implements CardTextRecognizer {
  const UnsupportedCardTextRecognizer();

  @override
  bool get isSupported => false;

  @override
  Future<List<RecognizedTextBlock>> recognizeBlocks(String imagePath) async {
    throw const CardRecognitionException(
      'Text recognition is not supported on this platform',
    );
  }
}
