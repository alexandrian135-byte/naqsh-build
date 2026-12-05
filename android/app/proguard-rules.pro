# no debug logging in release
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
    public static int w(...);
    public static int e(...);
}
-dontwarn com.google.android.play.core.**
-keep class ai.onnxruntime.** { *; }
