# Keep the edge-to-edge call that Google Play checks for, instead of letting R8 inline it.
-keep class androidx.core.view.WindowCompat { public static void enableEdgeToEdge(android.view.Window); }
