import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/presentation/screens/barcode_scanner_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

Widget _app(Widget home) {
  return MaterialApp(
    locale: const Locale('pt'),
    supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
}

/// Host that pushes the scanner and records the returned code.
class _Host extends StatefulWidget {
  final BarcodeCameraBuilder? cameraBuilder;
  const _Host({this.cameraBuilder});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String? result = 'pending';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Text('result:$result'),
          ElevatedButton(
            onPressed: () async {
              final code = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) =>
                      BarcodeScannerScreen(cameraBuilder: widget.cameraBuilder),
                ),
              );
              setState(() => result = code ?? 'null');
            },
            child: const Text('abrir scanner'),
          ),
        ],
      ),
    );
  }
}

BarcodeCameraBuilder _fakeCamera(String code) {
  return (context, onCode) => Center(
    child: ElevatedButton(
      onPressed: () => onCode(code),
      child: const Text('simular leitura'),
    ),
  );
}

void main() {
  testWidgets('manual entry returns the normalized valid code', (tester) async {
    await tester.pumpWidget(_app(_Host(cameraBuilder: _fakeCamera(''))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('abrir scanner'));
    await tester.pumpAndSettle();

    expect(find.text('Escaneie o código da caixa'), findsOneWidget);
    expect(find.text('Ou digite o código'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('barcode-manual-field')),
      '4006 3813 3393 1',
    );
    await tester.tap(find.byKey(const ValueKey('barcode-manual-submit')));
    await tester.pumpAndSettle();

    expect(find.text('result:4006381333931'), findsOneWidget);
  });

  testWidgets('manual entry with bad check digit stays and explains', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_Host(cameraBuilder: _fakeCamera(''))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('abrir scanner'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('barcode-manual-field')),
      '4006381333932',
    );
    await tester.tap(find.byKey(const ValueKey('barcode-manual-submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('não parece válido'), findsOneWidget);
    expect(find.byType(BarcodeScannerScreen), findsOneWidget);

    // Editing the code clears the error.
    await tester.enterText(
      find.byKey(const ValueKey('barcode-manual-field')),
      '4006381333931',
    );
    await tester.pump();
    expect(find.textContaining('não parece válido'), findsNothing);
  });

  testWidgets('camera detection returns the code', (tester) async {
    await tester.pumpWidget(
      _app(_Host(cameraBuilder: _fakeCamera('036000291452'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('abrir scanner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('simular leitura'));
    await tester.pumpAndSettle();

    expect(find.text('result:036000291452'), findsOneWidget);
  });

  testWidgets('mis-scanned code does not leave the screen', (tester) async {
    await tester.pumpWidget(
      _app(_Host(cameraBuilder: _fakeCamera('036000291453'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('abrir scanner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('simular leitura'));
    await tester.pumpAndSettle();

    expect(find.textContaining('não parece válido'), findsOneWidget);
    expect(find.byType(BarcodeScannerScreen), findsOneWidget);
  });

  testWidgets('camera errors are localized, manual entry remains', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: BarcodeCameraErrorView(
            errorCode: MobileScannerErrorCode.permissionDenied,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Permissão da câmera negada'), findsOneWidget);

    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: BarcodeCameraErrorView(
            errorCode: MobileScannerErrorCode.unsupported,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('câmera não está disponível'), findsOneWidget);
  });

  testWidgets('default camera preview keeps manual entry available', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const BarcodeScannerScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MobileScanner), findsOneWidget);
    expect(find.byKey(const ValueKey('barcode-manual-field')), findsOneWidget);
    expect(find.text('Ou digite o código'), findsOneWidget);
  });
}
