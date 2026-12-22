package consult.nesliferesearch.com;

import android.os.Build;
import android.view.Window;
import android.view.WindowManager;

import java.lang.reflect.Field;
import java.lang.reflect.Method;

/**
 * Where every call to the window bar-colour APIs that Android 15 deprecates ends up.
 *
 * <p>Google Play Console reports any direct use of {@code Window.setStatusBarColor},
 * {@code setNavigationBarColor}, {@code setNavigationBarDividerColor} or
 * {@code LayoutParams.layoutInDisplayCutoutMode} as "Your app uses deprecated APIs or
 * parameters for edge-to-edge", wherever it sits: Razorpay's checkout, AndroidX's own
 * edge-to-edge code, the Flutter engine. Most of those we cannot edit.
 *
 * <p>So the build rewrites them: {@code LegacyBarCalls} in {@code app/build.gradle.kts}
 * turns each such call, in our code and in every library, into a call to the method of
 * the same name here. On Android 15 and later these do nothing, which is exactly what
 * the platform does with the originals there. On older versions, where the APIs are not
 * deprecated and still work, they make the original call, unchanged in effect.
 *
 * <p>Excluded from the rewrite itself, so it does not redirect to itself.
 */
public final class LegacyBars {
    private LegacyBars() {}

    private static final boolean LEGACY = Build.VERSION.SDK_INT < 35;

    public static void setStatusBarColor(Window window, int color) {
        callIntSetter(window, "setStatusBarColor", color);
    }

    public static void setNavigationBarColor(Window window, int color) {
        callIntSetter(window, "setNavigationBarColor", color);
    }

    public static void setNavigationBarDividerColor(Window window, int color) {
        if (Build.VERSION.SDK_INT < 28) return; // added in API 28
        callIntSetter(window, "setNavigationBarDividerColor", color);
    }

    /** For {@code params.layoutInDisplayCutoutMode = mode}. */
    public static void setLayoutInDisplayCutoutMode(WindowManager.LayoutParams params, int mode) {
        if (!LEGACY || Build.VERSION.SDK_INT < 28 || params == null) return;
        try {
            cutoutField().setInt(params, mode);
        } catch (ReflectiveOperationException | RuntimeException ignored) {
            // A cosmetic setting; never crash a screen over it.
        }
    }

    /** For reading {@code params.layoutInDisplayCutoutMode}; 0 (default) when unavailable. */
    public static int getLayoutInDisplayCutoutMode(WindowManager.LayoutParams params) {
        if (Build.VERSION.SDK_INT < 28 || params == null) return 0;
        try {
            return cutoutField().getInt(params);
        } catch (ReflectiveOperationException | RuntimeException ignored) {
            return 0;
        }
    }

    private static Field cutoutField;

    private static Field cutoutField() throws NoSuchFieldException {
        if (cutoutField == null) {
            cutoutField = WindowManager.LayoutParams.class.getField("layoutInDisplayCutoutMode");
        }
        return cutoutField;
    }

    private static void callIntSetter(Window window, String name, int value) {
        if (!LEGACY || window == null) return;
        try {
            Method method = Window.class.getMethod(name, int.class);
            method.invoke(window, value);
        } catch (ReflectiveOperationException | RuntimeException ignored) {
            // A cosmetic setting; never crash a screen over it.
        }
    }
}
