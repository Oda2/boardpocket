import 'score_rules.dart';

/// Kind of a card recognized from a photo of a Flip 7 line.
enum RecognizedCardKind { number, modifier, multiplier, divider }

/// One card mapped from OCR text to its scoring token.
class RecognizedCard {
  final RecognizedCardKind kind;

  /// Number card value (0-13 in Flip 7), signed modifier
  /// (+2..+10 / -2..-10), or 2 for x2.
  final int value;

  /// The Lucky 13 ("Sortudo"): a 13 that may sit beside a plain 13
  /// without busting. Declared as `13!`.
  final bool lucky;

  /// Original OCR fragment, kept for diagnostics/tests.
  final String raw;

  const RecognizedCard({
    required this.kind,
    required this.value,
    required this.raw,
    this.lucky = false,
  });

  /// Token accepted by [ScoreRules.scoreCards].
  String get token => switch (kind) {
    RecognizedCardKind.number => lucky ? '$value!' : '$value',
    RecognizedCardKind.modifier => value < 0 ? '$value' : '+$value',
    RecognizedCardKind.multiplier => 'x$value',
    RecognizedCardKind.divider => '/$value',
  };

  /// Per-card points suggestion; x2 has no fixed points (it doubles).
  int? get points =>
      kind == RecognizedCardKind.multiplier ||
          kind == RecognizedCardKind.divider
      ? null
      : value;
}

/// Result of reading a card photo: mapped cards plus the suggested round
/// score computed with the same rules used by the Score Keeper.
class CardRecognitionResult {
  final List<RecognizedCard> cards;

  const CardRecognitionResult({required this.cards});

  bool get isEmpty => cards.isEmpty;

  /// Whether any operator card (×N, ÷N, +N/-N) was recognized.
  bool get hasOperators => cards.any(
    (card) =>
        card.kind == RecognizedCardKind.modifier ||
        card.kind == RecognizedCardKind.multiplier ||
        card.kind == RecognizedCardKind.divider,
  );

  /// Comma-separated declaration ready to put in the player's card field.
  String get declaration => cards.map((card) => card.token).join(', ');

  /// Flip 7 score; null when no card was recognized.
  CardScore? get score => isEmpty ? null : ScoreRules.scoreCards(declaration);

  /// Plain sum for generic numbered-card games: no bust, no bonus.
  int? get simplePoints =>
      isEmpty ? null : ScoreRules.simpleCardSum(declaration);

  /// Formula presets (order of operations) with results, for the
  /// confirmation dialog; the player picks how x2//2/+N/-N combine.
  List<CardFormulaOption> formulaOptions({bool flipSeven = true}) =>
      ScoreRules.formulaOptions(declaration, flipSeven: flipSeven) ?? const [];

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
  /// Generic numbered-card games recognize 0-100; Flip 7 number
  /// cards only run 0-13, and anything above that in a Flip 7 scan
  /// is a misread (an upside-down 12 read as "39", say), never a
  /// card worth that many points.
  static const int minCardNumber = 0;
  static const int maxCardNumber = 100;
  static const int maxFlip7Number = 13;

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
  // Operator cards accept arbitrary values 1..100 (e.g. +15, -7,
  // x3, ÷3); the declaration parser enforces the bounds and the
  // single multiplier/divider card limits.
  static final RegExp _modifierPattern = RegExp(r'\+\s*(\d{1,3})(?!\d)');
  // Red negative modifiers. The sign may arrive after the number
  // when the card lies upside down on the table ("8 -" for -8), and
  // OCR may emit a unicode minus/en dash instead of '-'. A range
  // ("2 - 13") is not a negative card; that is filtered per match so
  // a card right after another card line ("12 -2") still reads as -2.
  static final RegExp _negativeModifierPattern = RegExp(
    r'(?<![\d+])[-\u2212\u2013\u2014\u2010\u2011\u2012\u2015\uFE63\uFF0D]\s*(\d{1,3})(?!\d)',
  );
  static final RegExp _trailingNegativePattern = RegExp(
    r'(?<![\d+])(\d{1,3})\s+[-\u2212\u2013\u2014\u2010\u2011\u2012\u2015\uFE63\uFF0D](?!\s*\d)(?!\d)',
  );
  // The red negative modifier faces say "Jogue em qualquer jogador"
  // (or the English/Spanish equivalent). When OCR drops the minus
  // sign the value still sits right beside this phrase, so the phrase
  // restores the negative card instead of leaving a random positive
  // number in its place.
  static final RegExp _negativePhrasePattern = RegExp(
    r'\b(?:jogue|joga|descarte|descarta|discard|play)\b[^0-9]{0,60}\b(?:jogador|jogadora|player)\b',
    caseSensitive: false,
  );
  static final RegExp _multiplierPattern = RegExp(
    r'(?<![a-z0-9])(?:[x×]\s*(\d{1,3})|(\d{1,3})\s*[x×])(?![a-z0-9])',
    caseSensitive: false,
  );
  // Red division card: "÷N" (OCR may emit / or the inverted N÷).
  // Cards can be read glued together ("12÷2"), so do not require a
  // non-digit before the symbol; the trailing guard still prevents a
  // leading number from swallowing the divider's value.
  static final RegExp _dividerPattern = RegExp(
    r'(?:[÷/\u2215\u2044]\s*(\d{1,3})|(\d{1,3})\s*[÷/\u2215\u2044])(?![0-9])',
  );
  // Its explanatory line ("+2 a soma das suas cartas de número") is
  // not a +2 modifier; when OCR mangles ÷2 into a stray number
  // ("10", "12") or reads the symbol as "+", this phrase still
  // identifies the division card. Also accepts the written-out
  // Portuguese/Spanish/English instructions.
  static final RegExp _dividerPhrasePattern = RegExp(
    r'(?<!\d)(?:[+\-÷/×x*]\s*)?(?:\d{1,2})?\s*2\s+a\s+soma\s+das\s+suas\s+cartas'
    r'|divid[ae]\s+a\s+soma\s+das\s+suas\s+cartas(?:\s+de\s+numero)?\s+(?:por|em)\s+2'
    r'|(?:[+\-÷/×x*]\s*)?(?:\d{1,2})?\s*2\s+(?:the\s+)?sum\s+of\s+your\s+number\s+cards'
    r'|divide\s+the\s+sum\s+of\s+your\s+number\s+cards\s+by\s+2'
    r'|(?:[+\-÷/×x*]\s*)?(?:\d{1,2})?\s*2\s+(?:la\s+)?suma\s+de\s+tus\s+cartas',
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

  /// Number words read upside down: a card lying inverted on the
  /// table shows DOZE as "EZOD" and TRÊS as "SERT" to the OCR, and
  /// the word is often the only reliable read of that card (its
  /// inverted digits come back as garbage like "39" or a false "8").
  /// Only words of 4+ letters, so short reversals stay noise-free.
  static final Map<String, int> _reversedNumberWords = {
    for (final entry in _numberWords.entries)
      if (entry.key.length >= 4 &&
          !_numberWords.containsKey(entry.key.split('').reversed.join()))
        entry.key.split('').reversed.join(): entry.value,
  };
  static final RegExp _reversedWordPattern = RegExp(
    r'\b(?:' +
        (_reversedNumberWords.keys.toList()
              ..sort((a, b) => b.length.compareTo(a.length)))
            .join('|') +
        r')\b',
    caseSensitive: false,
  );

  /// The Lucky 13 face: "13 SORTUDO / VOCÊ PODE TER OUTRO TREZE".
  static final RegExp _luckyPattern = RegExp(
    r'\b(?:sortudo|lucky)\b',
    caseSensitive: false,
  );
  static final RegExp _anotherThirteenPhrase = RegExp(
    r'\b(?:outro|another|otro)\s+(?:treze|thirteen|trece|13)\b',
    caseSensitive: false,
  );

  /// Parses OCR blocks (one block per card/line) into mapped cards.
  /// [flipSeven] applies the Flip 7 face rules (numbers 0-13,
  /// upside-down words, Lucky 13); generic games keep 0-100.
  static CardRecognitionResult parse(
    List<String> blocks, {
    bool flipSeven = true,
  }) => parseBlocks([
    for (final block in blocks) RecognizedTextBlock(block),
  ], flipSeven: flipSeven);

  /// Geometry-aware parse: a lone number block that is the opposite
  /// corner index of an already-counted card with the same value is
  /// skipped, so one physical card never reads as a duplicate/bust.
  static CardRecognitionResult parseBlocks(
    List<RecognizedTextBlock> blocks, {
    bool flipSeven = true,
  }) {
    final cards = <RecognizedCard>[];
    final countedCorners = <(int, RecognizedTextBlock)>[];
    for (final block in blocks) {
      final before = cards.length;
      _parseBlock(block.text, cards, flipSeven: flipSeven);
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
  static CardRecognitionResult parseText(
    String text, {
    bool flipSeven = true,
  }) => parse([text], flipSeven: flipSeven);

  static void _parseBlock(
    String raw,
    List<RecognizedCard> out, {
    required bool flipSeven,
  }) {
    if (raw.trim().isEmpty) return;
    final normalized = _normalize(raw);
    final masked = List<String>.from(normalized.split(''));
    final items = <({int index, RecognizedCard card})>[];
    final negativePhrases = _negativePhrasePattern
        .allMatches(normalized)
        .map((match) => (start: match.start, end: match.end))
        .toList();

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
    // Lucky 13: the word itself is the card. Its explanatory line
    // ("você pode ter outro treze") must not add a second thirteen,
    // and the big printed 13 on the same face is this same card.
    var luckyInBlock = false;
    if (flipSeven) {
      for (final match in _anotherThirteenPhrase.allMatches(normalized)) {
        mask(match.start, match.end);
      }
      for (final match in _luckyPattern.allMatches(maskedString())) {
        luckyInBlock = true;
        items.add((
          index: match.start,
          card: RecognizedCard(
            kind: RecognizedCardKind.number,
            value: 13,
            raw: match.group(0)!,
            lucky: true,
          ),
        ));
        mask(match.start, match.end);
      }
    }
    var dividerPhraseInBlock = false;
    var dividerPhraseIndex = 0;
    for (final match in _dividerPhrasePattern.allMatches(maskedString())) {
      if (!dividerPhraseInBlock) dividerPhraseIndex = match.start;
      dividerPhraseInBlock = true;
      mask(match.start, match.end);
    }
    var dividerInBlock = false;
    for (final match in _dividerPattern.allMatches(maskedString())) {
      final value = int.parse(match.group(1) ?? match.group(2)!);
      if (value >= 2 && value <= ScoreRules.maxOperatorValue) {
        dividerInBlock = true;
        items.add((
          index: match.start,
          card: RecognizedCard(
            kind: RecognizedCardKind.divider,
            value: value,
            raw: match.group(0)!,
          ),
        ));
      }
      mask(match.start, match.end);
    }
    if (dividerPhraseInBlock && !dividerInBlock) {
      items.add((
        index: dividerPhraseIndex,
        card: const RecognizedCard(
          kind: RecognizedCardKind.divider,
          value: 2,
          raw: '÷2',
        ),
      ));
    }
    for (final match in _multiplierPattern.allMatches(maskedString())) {
      final value = int.parse(match.group(1) ?? match.group(2)!);
      if (value >= 2 && value <= ScoreRules.maxOperatorValue) {
        items.add((
          index: match.start,
          card: RecognizedCard(
            kind: RecognizedCardKind.multiplier,
            value: value,
            raw: match.group(0)!,
          ),
        ));
      }
      mask(match.start, match.end);
    }
    for (final match in _modifierPattern.allMatches(maskedString())) {
      final value = int.parse(match.group(1)!);
      if (value >= 1 && value <= ScoreRules.maxOperatorValue) {
        items.add((
          index: match.start,
          card: RecognizedCard(
            kind: RecognizedCardKind.modifier,
            value: value,
            raw: match.group(0)!,
          ),
        ));
      }
      mask(match.start, match.end);
    }
    var hasSignedNegative = false;
    for (final pattern in [
      _negativeModifierPattern,
      _trailingNegativePattern,
    ]) {
      final text = maskedString();
      for (final match in pattern.allMatches(text)) {
        // "2 - 13" is a range explanation, not a -13 card. A dash
        // glued to a digit after another card ("12 -2") is kept.
        final dash = match.start;
        bool isSpace(int code) =>
            code == 0x20 || code == 0x09 || code == 0x0A || code == 0x0D;
        bool isDigit(int code) => code >= 0x30 && code <= 0x39;
        if (dash >= 2 &&
            isSpace(text.codeUnitAt(dash - 1)) &&
            isDigit(text.codeUnitAt(dash - 2)) &&
            dash + 1 < text.length &&
            isSpace(text.codeUnitAt(dash + 1))) {
          // "12 - 2" right after another card is still the -2 card;
          // only an ascending span like "2 - 13" is a range.
          var leftStart = dash - 2;
          while (leftStart > 0 && isDigit(text.codeUnitAt(leftStart - 1))) {
            leftStart--;
          }
          var rightStart = dash + 1;
          while (rightStart < text.length &&
              isSpace(text.codeUnitAt(rightStart))) {
            rightStart++;
          }
          var rightEnd = rightStart;
          while (rightEnd < text.length && isDigit(text.codeUnitAt(rightEnd))) {
            rightEnd++;
          }
          final left = int.tryParse(text.substring(leftStart, dash - 1));
          final right = int.tryParse(text.substring(rightStart, rightEnd));
          if (left != null && right != null && right > left) continue;
        }
        final value = int.parse(match.group(1)!);
        if (value >= 1 && value <= ScoreRules.maxOperatorValue) {
          hasSignedNegative = true;
          items.add((
            index: match.start,
            card: RecognizedCard(
              kind: RecognizedCardKind.modifier,
              value: -value,
              raw: match.group(0)!,
            ),
          ));
        }
        mask(match.start, match.end);
      }
    }

    final afterModifiers = maskedString();
    final maxNumber = flipSeven ? maxFlip7Number : maxCardNumber;
    final numericItems = <({int index, RecognizedCard card})>[];
    for (final match in _numberPattern.allMatches(afterModifiers)) {
      var value = int.parse(match.group(0)!);
      if (value < minCardNumber) continue;
      if (value > maxNumber) {
        // Above the Flip 7 ceiling the digits are a misread. An
        // upside-down 12 can come back as "21" and is recoverable;
        // anything else ("39") is dropped and the card's written
        // word, when present, speaks for it below.
        final recovered = flipSeven ? _upsideDownValue(match.group(0)!) : null;
        if (recovered == null) continue;
        value = recovered;
      }
      numericItems.add((
        index: match.start,
        card: RecognizedCard(
          kind: RecognizedCardKind.number,
          value: value,
          raw: match.group(0)!,
        ),
      ));
    }
    if (dividerPhraseInBlock) {
      // The ÷2 glyph misread as a number (e.g. "10") on its own
      // face; the phrase already identified the division card.
      if (numericItems.length == 1) numericItems.clear();
    }
    if (luckyInBlock) {
      // The printed 13 beside SORTUDO is the Lucky card itself.
      final printed = numericItems.indexWhere((item) => item.card.value == 13);
      if (printed >= 0) numericItems.removeAt(printed);
    }
    // The minus sign on a red modifier is tiny and often dropped, but
    // its "Jogue em qualquer jogador" line survives. Recover the
    // nearest signless value as that negative card so OCR does not
    // turn -2 into a plain number 2. Only when no explicit negative
    // was read and the value is right beside the phrase.
    if (!hasSignedNegative && negativePhrases.isNotEmpty) {
      int distance(({int index, RecognizedCard card}) item) {
        var best = 1 << 30;
        final itemEnd = item.index + item.card.raw.length;
        for (final phrase in negativePhrases) {
          final d = itemEnd <= phrase.start
              ? phrase.start - itemEnd
              : item.index >= phrase.end
              ? item.index - phrase.end
              : 0;
          if (d < best) best = d;
        }
        return best;
      }

      final positiveModifiers = items
          .where(
            (item) =>
                item.card.kind == RecognizedCardKind.modifier &&
                item.card.value > 0,
          )
          .toList();
      ({int index, RecognizedCard card})? nearest;
      var nearestDistance = 1 << 30;
      var nearestIsModifier = false;
      for (final item in positiveModifiers) {
        final d = distance(item);
        if (d < nearestDistance) {
          nearest = item;
          nearestDistance = d;
          nearestIsModifier = true;
        }
      }
      for (final item in numericItems) {
        if (item.card.value <= 0) continue;
        final d = distance(item);
        if (d < nearestDistance) {
          nearest = item;
          nearestDistance = d;
          nearestIsModifier = false;
        }
      }
      if (nearest != null && nearestDistance <= 40) {
        final value = nearest.card.value;
        if (nearestIsModifier) {
          items.remove(nearest);
        } else {
          numericItems.remove(nearest);
        }
        items.add((
          index: nearest.index,
          card: RecognizedCard(
            kind: RecognizedCardKind.modifier,
            value: -value,
            raw: nearest.card.raw,
          ),
        ));
      }
    }
    final numericCounts = <int, int>{};
    for (final item in numericItems) {
      numericCounts[item.card.value] =
          (numericCounts[item.card.value] ?? 0) + 1;
    }

    // A card shows both "12" and "TWELVE": count the numeric form and
    // ignore the matching word in the same block so a card is never
    // counted twice (which would look like a bust).
    final wordItems = <({int index, RecognizedCard card})>[];
    void collectWords(RegExp pattern, Map<String, int> words) {
      for (final match in pattern.allMatches(afterModifiers)) {
        final word = match.group(0)!;
        final value = words[word];
        if (value == null) continue;
        wordItems.add((
          index: match.start,
          card: RecognizedCard(
            kind: RecognizedCardKind.number,
            value: value,
            raw: word,
          ),
        ));
      }
    }

    collectWords(_wordPattern, _numberWords);
    if (flipSeven) collectWords(_reversedWordPattern, _reversedNumberWords);
    if (luckyInBlock) {
      final printed = wordItems.indexWhere((item) => item.card.value == 13);
      if (printed >= 0) wordItems.removeAt(printed);
    }

    final remainingCounts = Map<int, int>.from(numericCounts);
    final leftoverWords = <({int index, RecognizedCard card})>[];
    for (final item in wordItems) {
      final remaining = remainingCounts[item.card.value] ?? 0;
      if (remaining > 0) {
        remainingCounts[item.card.value] = remaining - 1;
        continue;
      }
      leftoverWords.add(item);
    }

    // Word wins over digits: an unmatched written word in the block
    // means the nearest unmatched number is that same card misread
    // (upside-down TRÊS: digits "8", word "SERT"). Drop the digit
    // read, keep the word, so no phantom duplicate busts the line.
    if (flipSeven && leftoverWords.isNotEmpty) {
      final matchedValues = <int, int>{};
      numericCounts.forEach((value, count) {
        matchedValues[value] = count - (remainingCounts[value] ?? 0);
      });
      for (final word in leftoverWords) {
        ({int index, RecognizedCard card})? nearest;
        for (final item in numericItems) {
          final unmatched =
              (numericCounts[item.card.value] ?? 0) -
              (matchedValues[item.card.value] ?? 0);
          if (unmatched <= 0) continue;
          if (nearest == null ||
              (item.index - word.index).abs() <
                  (nearest.index - word.index).abs()) {
            nearest = item;
          }
        }
        if (nearest != null) {
          numericItems.remove(nearest);
          numericCounts[nearest.card.value] =
              (numericCounts[nearest.card.value] ?? 1) - 1;
        }
      }
    }
    items.addAll(numericItems);
    items.addAll(leftoverWords);

    items.sort((a, b) => a.index.compareTo(b.index));
    for (final item in items) {
      out.add(item.card);
    }
  }

  /// Recovers a number read upside down ("21" for a 12 lying
  /// inverted): reverse the digits and flip each glyph. Only
  /// returns a value inside the Flip 7 range.
  static int? _upsideDownValue(String digits) {
    const flipped = {
      '0': '0',
      '1': '1',
      '2': '2',
      '5': '5',
      '6': '9',
      '8': '8',
      '9': '6',
    };
    final buffer = StringBuffer();
    for (final char in digits.split('').reversed) {
      final mapped = flipped[char];
      if (mapped == null) return null;
      buffer.write(mapped);
    }
    final value = int.parse(buffer.toString());
    return value <= maxFlip7Number ? value : null;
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
