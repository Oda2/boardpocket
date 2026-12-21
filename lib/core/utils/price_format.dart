/// Manual wishlist prices, stored as integer cents (BRL).
///
/// Parsing accepts what a Brazilian user actually types — `1.234,56`,
/// `1234,56`, `59,9`, `R$ 1.234,56` — and also the dot-decimal forms
/// older versions accepted (`59.99`, `1234`). Formatting is done by
/// hand instead of via `intl` so it never depends on locale data
/// being initialized.
library;

/// Parses a typed price into cents, or returns null when the text is
/// empty, negative or not a recognizable amount.
///
/// Rules:
/// - `R$` and spaces are ignored.
/// - With both `.` and `,`, the last one is the decimal separator and
///   the other groups thousands (`1.234,56` and `1,234.56`).
/// - With only `,`, it is the decimal separator (`59,9` → 5990).
/// - With only `.`: a single dot followed by 1–2 digits is a decimal
///   point (`59.99`); dots grouping exactly three digits are
///   thousands separators (`1.234` → 123400, `1.234.567`).
/// - A bare integer is whole reais (`1234` → 123400).
int? parsePriceToCents(String input) {
  var text = input.trim().replaceAll('R\$', '').replaceAll(' ', '');
  if (text.isEmpty || text.startsWith('-') || text.startsWith('+')) {
    return null;
  }
  final hasDot = text.contains('.');
  final hasComma = text.contains(',');
  String intPart;
  String fracPart;
  if (hasDot && hasComma) {
    final decimalSep = text.lastIndexOf(',') > text.lastIndexOf('.')
        ? ','
        : '.';
    final thousandsSep = decimalSep == ',' ? '.' : ',';
    text = text.replaceAll(thousandsSep, '');
    final pieces = text.split(decimalSep);
    if (pieces.length != 2) return null;
    intPart = pieces[0];
    fracPart = pieces[1];
  } else if (hasComma) {
    final pieces = text.split(',');
    if (pieces.length != 2) return null;
    intPart = pieces[0];
    fracPart = pieces[1];
  } else if (hasDot) {
    if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(text)) {
      intPart = text.replaceAll('.', '');
      fracPart = '';
    } else {
      final pieces = text.split('.');
      if (pieces.length != 2) return null;
      intPart = pieces[0];
      fracPart = pieces[1];
    }
  } else {
    intPart = text;
    fracPart = '';
  }
  if (intPart.isEmpty) intPart = '0';
  if (!RegExp(r'^\d+$').hasMatch(intPart)) return null;
  if (fracPart.isNotEmpty && !RegExp(r'^\d{1,2}$').hasMatch(fracPart)) {
    return null;
  }
  final reais = int.tryParse(intPart);
  if (reais == null) return null;
  final cents = fracPart.isEmpty ? 0 : int.parse(fracPart.padRight(2, '0'));
  return reais * 100 + cents;
}

/// `123456` → `R$ 1.234,56`.
String formatBrl(int cents) => 'R\$ ${formatPriceInput(cents)}';

/// `123456` → `1.234,56` (for pre-filling the price fields).
String formatPriceInput(int cents) {
  final sign = cents < 0 ? '-' : '';
  final abs = cents.abs();
  final reais = (abs ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < reais.length; i++) {
    if (i > 0 && (reais.length - i) % 3 == 0) grouped.write('.');
    grouped.write(reais[i]);
  }
  final frac = (abs % 100).toString().padLeft(2, '0');
  return '$sign$grouped,$frac';
}
