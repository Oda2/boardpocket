import 'dart:convert';

import 'package:http/http.dart' as http;

/// Normalizes a scanned/typed barcode: strips spaces and hyphens,
/// which is how EANs are often printed under the bars.
String normalizeBarcode(String raw) =>
    raw.replaceAll(RegExp(r'[\s-]'), '').trim();

/// Validates the check digit of an EAN-13 (13 digits) or UPC-A
/// (12 digits) code. Anything else (other lengths, letters, wrong
/// check digit) is rejected so a mis-scan never reaches the lookup.
bool isValidBarcode(String raw) {
  final code = normalizeBarcode(raw);
  if (!RegExp(r'^\d+$').hasMatch(code)) return false;
  if (code.length != 13 && code.length != 12) return false;

  final digits = code.codeUnits.map((c) => c - 0x30).toList();
  // EAN-13 weights alternate 1,3 from the left; UPC-A alternates 3,1.
  final firstWeight = code.length == 13 ? 1 : 3;
  var sum = 0;
  for (var i = 0; i < digits.length - 1; i++) {
    final weight = i.isEven ? firstWeight : 4 - firstWeight;
    sum += digits[i] * weight;
  }
  final check = (10 - (sum % 10)) % 10;
  return check == digits.last;
}

/// Outcome of a barcode product lookup.
enum BarcodeLookupStatus {
  /// The product database knows this code and gave a usable name.
  found,

  /// The database answered but has no product (or no name) for it.
  notFound,

  /// The lookup could not be completed (offline, timeout, bad reply).
  error,
}

class BarcodeLookupResult {
  final BarcodeLookupStatus status;

  /// Cleaned product name, ready to pre-fill the catalog search.
  /// Only set when [status] is [BarcodeLookupStatus.found].
  final String? name;

  /// Brand as reported by the database, when known.
  final String? brand;

  const BarcodeLookupResult(this.status, {this.name, this.brand});

  bool get isFound => status == BarcodeLookupStatus.found;
}

/// Resolves a box barcode (EAN-13/UPC-A) to a product name through
/// Open Products Facts, the general-products sibling of Open Food
/// Facts. The offline catalog has no EAN field, so this online lookup
/// is the bridge from a scanned box to a catalog search by name.
///
/// No API key; short timeout; never throws — every failure collapses
/// to [BarcodeLookupStatus.error] so the UI can fall back to searching
/// the catalog with the raw code and offering manual registration.
///
/// Coverage caveat: Open Products Facts is community-fed and much
/// thinner for board games than for food, so a miss is common and
/// must stay a first-class path, not an error state.
class BarcodeLookupService {
  static const Duration _timeout = Duration(seconds: 6);

  /// Open*Facts API etiquette: identify the app. Ignored by browsers,
  /// which set their own User-Agent, but honoured elsewhere.
  static const String userAgent =
      'BoardPocket/0.2.1 (https://github.com/Oda2/boardpocket)';

  final http.Client _client;

  BarcodeLookupService({http.Client? client})
    : _client = client ?? http.Client();

  Future<BarcodeLookupResult> lookup(String rawCode) async {
    final code = normalizeBarcode(rawCode);
    if (!isValidBarcode(code)) {
      return const BarcodeLookupResult(BarcodeLookupStatus.error);
    }
    final uri = Uri.parse(
      'https://world.openproductsfacts.org/api/v2/product/$code.json'
      '?fields=product_name,brands',
    );
    try {
      final response = await _client
          .get(uri, headers: const {'User-Agent': userAgent})
          .timeout(_timeout);
      // Unknown products answer 404 with a status:0 body.
      if (response.statusCode == 404) {
        return const BarcodeLookupResult(BarcodeLookupStatus.notFound);
      }
      if (response.statusCode != 200) {
        return const BarcodeLookupResult(BarcodeLookupStatus.error);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const BarcodeLookupResult(BarcodeLookupStatus.error);
      }
      final product = decoded['product'];
      if (decoded['status'] != 1 || product is! Map<String, dynamic>) {
        return const BarcodeLookupResult(BarcodeLookupStatus.notFound);
      }
      final brand = _cleanText(product['brands'] as String?);
      final name = cleanProductName(product['product_name'] as String?, brand);
      if (name == null) {
        return const BarcodeLookupResult(BarcodeLookupStatus.notFound);
      }
      return BarcodeLookupResult(
        BarcodeLookupStatus.found,
        name: name,
        brand: brand,
      );
    } catch (_) {
      // Offline, timeout, malformed JSON: the caller falls back to a
      // catalog search with the raw code.
      return const BarcodeLookupResult(BarcodeLookupStatus.error);
    }
  }

  static String? _cleanText(String? raw) {
    final value = raw?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
    return value.isEmpty ? null : value;
  }

  /// Cleans a product name for use as a catalog search query:
  /// collapses whitespace, drops surrounding quotes and a trailing
  /// "- Brand" / ", Brand" suffix when it repeats [brand] (the
  /// catalog is indexed by game name, not publisher).
  static String? cleanProductName(String? raw, [String? brand]) {
    final cleaned = _cleanText(raw);
    if (cleaned == null) return null;
    var name = cleaned.replaceAll(RegExp(r'^["“”]+|["“”]+$'), '').trim();
    if (brand != null && brand.isNotEmpty) {
      for (final separator in const [' - ', ', ', ' | ']) {
        final suffix = '$separator$brand';
        if (name.toLowerCase().endsWith(suffix.toLowerCase())) {
          name = name.substring(0, name.length - suffix.length).trim();
          break;
        }
      }
    }
    return name.isEmpty ? null : name;
  }
}
