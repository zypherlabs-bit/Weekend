# Weekend ProGuard Rules
# Keep Supabase and Flutter related classes

-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }

# Supabase is a pure-Dart client (supabase_flutter). It contributes no Java
# classes to the APK, so keeps for com.supabase/io.supabase/org.postgresql
# only obscured the rules file. Removed.

# Local Auth
-keep class androidx.biometric.** { *; }
-keep class androidx.core.content.** { *; }

# Secure Storage
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Mobile Scanner
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.vision.** { *; }

# qr_flutter renders QR codes in Dart; it has no Java package to keep.

# Keep serializable classes
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    !static !transient <fields>;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

# Keep enums
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Keep annotations
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod

# Dart model classes live in lib/models and are compiled into libapp.so, so
# R8 never sees them. The old `weekend.models.**` keep matched nothing.

# Weekend's own Android host classes (com.zypherlabs.weekend).
#
# MainActivity is referenced from AndroidManifest.xml, but VpnSecurityChannel is
# instantiated from Kotlin and its MethodChannel / EventChannel names are
# matched by string on the Dart side. R8 cannot see those string matches, so
# the channel name constants and the handler methods must survive shrinking
# and renaming - otherwise the Dart side waits forever on a channel whose
# handler was renamed away.
-keep class com.zypherlabs.weekend.** { *; }
-keepclassmembers class com.zypherlabs.weekend.** {
    public static final java.lang.String *;
}

# OkHttp
-keep class okhttp3.** { *; }
-keep class okio.** { *; }

# Kotlin coroutines
-keep class kotlinx.coroutines.** { *; }

# Gson/JSON
-keep class com.google.gson.** { *; }

# Network security config
-keep class android.security.** { *; }

# Prevent removal of native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Flutter embedding references Play Core split classes only when using
# deferred components; Weekend ships a monolithic APK, so silence R8.
-dontwarn com.google.android.play.**
-dontnote com.google.android.play.**