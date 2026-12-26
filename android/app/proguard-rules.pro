# Flutter specific rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Play Core (deferred components) is not used; Flutter's embedding still
# references these optional classes, so let R8 ignore them instead of failing.
-dontwarn com.google.android.play.core.**

# google_mlkit_text_recognition only bundles the Latin recognizer; its
# Kotlin code still references the optional per-script recognizers
# (compileOnly in the plugin), so R8 fails the release build with
# "Missing class com.google.mlkit.vision.text.chinese..." unless these
# references are declared safe to ignore. The app only uses
# TextRecognitionScript.latin. If a script is ever bundled as a real
# dependency, drop its line here.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Keep your app specific classes
-keep class com.oda2.boardpocket.** { *; }
