# GhostBuster ProGuard / R8 release rules

# Preserve GhostBuster native Android classes and platform channel handlers
-keep class com.ghostbuster.app.** { *; }

# Preserve Flutter embedding and plugin engine classes
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugin.** { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# Preserve audioplayers and record plugin native/JNI callbacks
-keep class xyz.luan.audioplayers.** { *; }
-keep class com.llfbandit.record.** { *; }

# Flutter embedding optionally references Play Core deferred components, which GhostBuster does not use
-dontwarn com.google.android.play.core.**
