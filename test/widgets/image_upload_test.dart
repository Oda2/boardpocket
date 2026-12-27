import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:boardpocket/core/components/image_upload.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('ImageUpload shows existing image actions and callbacks', (
    tester,
  ) async {
    var searched = false;
    String? removed = 'not-called';
    await pumpTestApp(
      tester,
      ImageUpload(
        imagePath: 'https://example.com/cover.jpg',
        onImageSelected: (_) {},
        onSearchTap: () => searched = true,
        onImageRemoved: (value) => removed = value,
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.image_search), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    await tester.tap(find.byIcon(Icons.image_search));
    await tester.pump();
    expect(searched, isTrue);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(removed, isNull);
  });
}
