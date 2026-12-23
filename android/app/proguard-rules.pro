# App-specific R8 rules, on top of Flutter's own.

# Google Play's "Edge-to-edge may not display for all users" check looks in the
# compiled app for a call to AndroidX's enableEdgeToEdge(). MainActivity does call
# it on every launch, but R8 inlined EdgeToEdge.enable() into onCreate and renamed
# the class (to `d.p`), so the bundle held no recognisable call and Play kept
# reporting it as missing. Keeping the API pins it: no renaming, no inlining, and
# the call from MainActivity stays a real call to androidx.activity.EdgeToEdge.
-keep class androidx.activity.EdgeToEdge { public static *; }
-keep class androidx.activity.SystemBarStyle { *; }
-keep class androidx.activity.SystemBarStyle$Companion { *; }
# Its parameter type, so the call's signature reads as the real AndroidX API
# (enable(ComponentActivity, ...)) rather than a renamed class.
-keepnames class androidx.activity.ComponentActivity
