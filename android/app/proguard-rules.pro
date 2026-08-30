# Flutter
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep flutter_secure_storage
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Keep local_auth
-keep class io.flutter.plugins.localauth.** { *; }

# Keep sqflite
-keep class com.tekartik.sqflite.** { *; }

# Keep BouncyCastle (pointycastle)
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**

# Fix Flutter Play Core missing classes in R8
-dontwarn com.google.android.play.core.**
-keep class com.google.android.play.core.** { *; }
