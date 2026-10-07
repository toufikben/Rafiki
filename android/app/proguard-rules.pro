# Keep rules for native code reached through JNI or reflection. R8 cannot see
# those references, and stripping them only fails at runtime, in release.

# LiteRT-LM / flutter_gemma native engine.
-keep class com.google.ai.edge.** { *; }
-keep class com.google.mediapipe.** { *; }
-keep class dev.flutterberlin.flutter_gemma.** { *; }
-dontwarn com.google.ai.edge.**
-dontwarn com.google.mediapipe.**

# Isar native core.
-keep class dev.isar.** { *; }

# Overlay window service is started by name from the manifest.
-keep class flutter.overlay.window.flutter_overlay_window.** { *; }

# Local notifications use Gson reflection for scheduled payloads.
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# Speech recognition and TTS plugins.
-keep class com.csdcorp.speech_to_text.** { *; }
-keep class com.tundralabs.fluttertts.** { *; }

# Google Mobile Ads / UMP.
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.android.ump.** { *; }

# Play Billing.
-keep class com.android.billingclient.** { *; }

-dontwarn com.google.android.play.core.**
