import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:boardpocket/presentation/screens/privacy_policy_screen.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/core/components/components.dart';

void main() {
  Widget createTestWidget({Widget? child}) {
    return MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      home: child ?? const PrivacyPolicyScreen(),
    );
  }

  group('PrivacyPolicyScreen - Basic Rendering', () {
    testWidgets('should render without errors', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsOneWidget);
    });

    testWidgets('should have SafeArea', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      expect(find.byType(SafeArea), findsOneWidget);
    });

    testWidgets('should have Column', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      expect(find.byType(Column), findsWidgets);
    });

    testWidgets('should have SingleChildScrollView', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });

    testWidgets('should have IconActionButton', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      expect(find.byType(IconActionButton), findsOneWidget);
    });

    testWidgets('should have Text widgets', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      expect(find.byType(Text), findsWidgets);
    });
  });

  group('PrivacyPolicyScreen - Back Navigation', () {
    testWidgets('should have back arrow icon', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
    });
  });

  group('PrivacyPolicyScreen - AI disclosure', () {
    testWidgets('explains the local app check and clipboard handoff', (
      tester,
    ) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('AI Assistant Tab'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('AI Assistant Tab'), findsOneWidget);
      expect(
        find.textContaining('no embedded AI chat and no API keys'),
        findsOneWidget,
      );
      expect(
        find.textContaining('installed-app check stays on your device'),
        findsOneWidget,
      );
      expect(find.textContaining('clipboard'), findsOneWidget);
    });
  });
}
