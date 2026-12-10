# =====================================================================
# ProGuard / R8 Rules untuk FinChat (Flutter + Plugins)
# =====================================================================

# Pertahankan atribut generic, anotasi, dan stack trace
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes InnerClasses,EnclosingMethod

# Flutter Wrapper & Engine
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_local_notifications + Gson serialization untuk jadwal notifikasi
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# open_filex & FileProvider (ekspor/buka laporan PDF & Excel)
-keep class com.crazecoder.openfile.** { *; }
-dontwarn com.crazecoder.openfile.**
-keep class androidx.core.content.FileProvider { *; }

# permission_handler
-keep class com.baseflow.permissionhandler.** { *; }
-dontwarn com.baseflow.permissionhandler.**

# image_picker, path_provider, shared_preferences
-keep class io.flutter.plugins.imagepicker.** { *; }
-keep class io.flutter.plugins.pathprovider.** { *; }
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-dontwarn io.flutter.plugins.**

# flutter_native_splash
-keep class net.jonhanson.flutter_native_splash.** { *; }
-dontwarn net.jonhanson.flutter_native_splash.**

# Parcelable & Serializable standar Android
-keepclassmembers class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

# Flutter optional Play Store deferred components
-dontwarn com.google.android.play.core.**

# google_sign_in & Google Play Services Auth (R8/ProGuard release safety)
-keep class io.flutter.plugins.googlesignin.** { *; }
-dontwarn io.flutter.plugins.googlesignin.**
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }
-keep class com.google.android.gms.tasks.** { *; }
-dontwarn com.google.android.gms.**
