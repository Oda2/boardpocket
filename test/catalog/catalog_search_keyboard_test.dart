import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_repositories.dart';

const _catalogJson = r'''
[
  {"nome": "Catan", "slug": "catan", "descricao": {"en": "", "ptbr": ""},
   "regras_markdown": {"en": "", "ptbr": ""}, "link_capa": "",
   "verificacao": "verified"},
  {"nome": "Takenoko", "slug": "takenoko", "descricao": {"en": "", "ptbr": ""},
   "regras_markdown": {"en": "", "ptbr": ""}, "link_capa": "",
   "verificacao": "verified"}
]
''';

void main() {
  testWidgets(
    'search field keeps focus/keyboard when the Android keyboard inset hides subtitle and bottom actions',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final provider = GameProvider(repository: MockGameRepository());
      final service = CatalogService(loader: () async => _catalogJson);
      await tester.runAsync(() => service.load());
      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: MaterialApp(
            locale: const Locale('pt'),
            supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: CatalogSearchScreen(catalogService: service),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Catan'), findsOneWidget);

      final field = find.byType(TextField);
      await tester.tap(field);
      await tester.pump();
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      expect(editable.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      // Android only: opening the keyboard reports a bottom view
      // inset, the screen rebuilds hiding subtitle/bottom actions,
      // and the Column children shift. Without stable keys the
      // TextField was recreated unfocused and the keyboard closed
      // the moment it opened (web has no inset, so it worked).
      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      final editableAfter = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      expect(editableAfter.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      tester.testTextInput.enterText('catan');
      await tester.pump();
      expect(find.text('Catan'), findsOneWidget);
      expect(find.text('Takenoko'), findsNothing);
    },
  );
}
