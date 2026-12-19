# hev-socks5-tunnel binds its native methods to this class by name.
-keep class com.evolith.vpn.** { *; }

# Usque native Rust library (libusque_android.so) and Android services/fragments
# use JNI, reflection, and manifest component names across :vpn and main processes.
-keep class io.github.georgexie2333.usque.** { *; }
-keepclassmembers class io.github.georgexie2333.usque.** { *; }

# Gomobile Go core (core.aar) JNI bindings.
-keep class go.** { *; }
-keep class mobile.** { *; }

# Dart JNI plugin bindings.
-keep class com.github.dart_lang.jni.** { *; }
