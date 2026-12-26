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
  Future<List<String>> recognizeBlocks(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      final blocks = recognized.blocks
          .map((block) => block.text)
          .where((text) => text.trim().isNotEmpty)
          .toList();
      if (blocks.isNotEmpty) return blocks;
      final text = recognized.text.trim();
      return text.isEmpty ? const [] : [text];
    } finally {
      await recognizer.close();
    }
  }
}
