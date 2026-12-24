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

# Keep your app specific classes
-keep class com.oda2.boardpocket.** { *; }
