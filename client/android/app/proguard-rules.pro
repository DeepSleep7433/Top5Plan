# Keep Flutter platform channels & plugin entrypoints.
-keep class com.t5plan.app.** { *; }

# Keep Google ML Kit OCR (unbundled Play Services + Chinese text recognizer).
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**

# Keep WorkManager & AndroidX lifecycle workers.
-keep class * extends androidx.work.Worker { *; }
-keep class * extends androidx.work.ListenableWorker { *; }
-keep class dev.fluttercommunity.workmanager.** { *; }

# Keep SQLite / Drift & Flutter Local Notifications reflection classes.
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
