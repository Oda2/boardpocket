import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'card_recognition.dart';

/// Creates the platform recognizer: Google ML Kit on Android/iOS and
/// an honest unsupported implementation on desktop.
CardTextRecognizer createCardTextRecognizer() {
  if (Platform.isAndroid || Platform.isIOS) {
    return MlKitCardTextRecognizer();
  }
  return const UnsupportedCardTextRecognizer();
}

class MlKitCardTextRecognizer implements CardTextRecognizer {
  @override
  bool get isSupported => true;

  @override
  Future<List<RecognizedTextBlock>> recognizeBlocks(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      final blocks = recognized.blocks
          .where((block) => block.text.trim().isNotEmpty)
          .map(
            (block) => RecognizedTextBlock(
              block.text,
              left: block.boundingBox.left,
              top: block.boundingBox.top,
              right: block.boundingBox.right,
              bottom: block.boundingBox.bottom,
            ),
          )
          .toList();
      if (blocks.isNotEmpty) return blocks;
      final text = recognized.text.trim();
      return text.isEmpty ? const [] : [RecognizedTextBlock(text)];
    } finally {
      await recognizer.close();
    }
  }
}
