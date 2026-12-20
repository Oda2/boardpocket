import 'dart:convert';

import 'package:boardpocket/data/services/barcode_lookup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _FakeClient extends http.BaseClient {
  _FakeClient(this.statusCode, this.body);

  final int statusCode;
  final String body;
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      statusCode,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _BrokenClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw Exception('network down');
}

void main() {
  group('isValidBarcode', () {
    test('accepts valid EAN-13 and UPC-A check digits', () {
      expect(isValidBarcode('4006381333931'), isTrue); // EAN-13
      expect(isValidBarcode('5901234123457'), isTrue); // EAN-13
      expect(isValidBarcode('036000291452'), isTrue); // UPC-A
    });

    test('accepts spaces and hyphens as printed under the bars', () {
      expect(isValidBarcode('4006 3813 3393 1'), isTrue);
      expect(isValidBarcode('0-36000-29145-2'), isTrue);
      expect(normalizeBarcode(' 4006-3813 3393-1 '), '4006381333931');
    });

    test('rejects wrong check digit, length and letters', () {
      expect(isValidBarcode('4006381333932'), isFalse);
      expect(isValidBarcode('036000291453'), isFalse);
      expect(isValidBarcode('12345'), isFalse);
      expect(isValidBarcode('40063813339312'), isFalse);
      expect(isValidBarcode('400638133393A'), isFalse);
      expect(isValidBarcode(''), isFalse);
    });
  });

  group('cleanProductName', () {
    test('collapses whitespace and drops quotes and brand suffix', () {
      expect(
        BarcodeLookupService.cleanProductName('  "Catan"  ', 'Kosmos'),
        'Catan',
      );
      expect(
        BarcodeLookupService.cleanProductName('Catan - Kosmos', 'Kosmos'),
        'Catan',
      );
      expect(
        BarcodeLookupService.cleanProductName('Dixit, Libellud', 'Libellud'),
        'Dixit',
      );
      expect(
        BarcodeLookupService.cleanProductName('Ticket   to  Ride'),
        'Ticket to Ride',
      );
    });

    test('returns null for empty names', () {
      expect(BarcodeLookupService.cleanProductName(null), isNull);
      expect(BarcodeLookupService.cleanProductName('   '), isNull);
    });
  });

  group('BarcodeLookupService.lookup', () {
    test('hit: parses product_name/brands and cleans the name', () async {
      final client = _FakeClient(
        200,
        jsonEncode({
          'code': '4006381333931',
          'status': 1,
          'product': {'product_name': 'Catan - Kosmos', 'brands': 'Kosmos'},
        }),
      );
      final result = await BarcodeLookupService(client: client)
          .lookup('4006 3813 3393 1');

      expect(result.status, BarcodeLookupStatus.found);
      expect(result.isFound, isTrue);
      expect(result.name, 'Catan');
      expect(result.brand, 'Kosmos');
      final request = client.requests.single;
      expect(
        request.url.toString(),
        'https://world.openproductsfacts.org/api/v2/product/'
        '4006381333931.json?fields=product_name,brands',
      );
      expect(request.headers['User-Agent'], BarcodeLookupService.userAgent);
    });

    test('miss: 404 and status 0 both mean notFound', () async {
      final notFound404 = await BarcodeLookupService(
        client: _FakeClient(404, jsonEncode({'status': 0})),
      ).lookup('4006381333931');
      expect(notFound404.status, BarcodeLookupStatus.notFound);

      final statusZero = await BarcodeLookupService(
        client: _FakeClient(200, jsonEncode({'status': 0, 'product': {}})),
      ).lookup('4006381333931');
      expect(statusZero.status, BarcodeLookupStatus.notFound);
    });

    test('miss: product without a usable name is notFound', () async {
      final result = await BarcodeLookupService(
        client: _FakeClient(
          200,
          jsonEncode({
            'status': 1,
            'product': {'product_name': '  ', 'brands': 'Kosmos'},
          }),
        ),
      ).lookup('4006381333931');
      expect(result.status, BarcodeLookupStatus.notFound);
      expect(result.name, isNull);
    });

    test('error: HTTP failure, broken client and malformed JSON', () async {
      final httpError = await BarcodeLookupService(
        client: _FakeClient(500, 'oops'),
      ).lookup('4006381333931');
      expect(httpError.status, BarcodeLookupStatus.error);

      final broken = await BarcodeLookupService(client: _BrokenClient())
          .lookup('4006381333931');
      expect(broken.status, BarcodeLookupStatus.error);

      final malformed = await BarcodeLookupService(
        client: _FakeClient(200, 'not json'),
      ).lookup('4006381333931');
      expect(malformed.status, BarcodeLookupStatus.error);

      final notAMap = await BarcodeLookupService(
        client: _FakeClient(200, jsonEncode(['nope'])),
      ).lookup('4006381333931');
      expect(notAMap.status, BarcodeLookupStatus.error);
    });

    test('invalid code never reaches the network', () async {
      final client = _FakeClient(200, '{}');
      final result = await BarcodeLookupService(client: client).lookup('123');
      expect(result.status, BarcodeLookupStatus.error);
      expect(client.requests, isEmpty);
    });
  });
}
