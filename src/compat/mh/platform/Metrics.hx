package mh.platform;

/**
 * Platform metrics provider for Monster Hotel.
 * Unifies window dimensions, DPI, orientation, and metric conversions across HashLink and test environments.
 */
class Metrics {
    public static inline var DEFAULT_WIDTH:Int = 1024;
    public static inline var DEFAULT_HEIGHT:Int = 768;
    /** Legacy desktop DPI, used when the real screen DPI is unknown. */
    public static inline var DEFAULT_DPI:Float = 150.0;
    public static inline var INCH_TO_CM:Float = 2.54;

    static var customWidth:Null<Int> = null;
    static var customHeight:Null<Int> = null;
    static var customDpi:Null<Float> = null;
    static var systemDpi:Null<Float> = null;

    /**
     * Reports the real screen DPI when the platform layer can query it (e.g. SDL / GetDpiForWindow).
     * Heaps 2.1 exposes no DPI query, so the app calls this if it obtains one natively; otherwise
     * DEFAULT_DPI is used.
     */
    public static function setSystemDpi(dpi:Null<Float>):Void {
        systemDpi = (dpi != null && dpi > 0) ? dpi : null;
    }

    /**
     * Sets custom/mock metrics (useful in unit tests or headless runners).
     */
    public static function setCustom(width:Int, height:Int, ?dpi:Float = 150.0):Void {
        customWidth = width;
        customHeight = height;
        customDpi = dpi;
    }

    /**
     * Resets any custom metrics back to default/system queries.
     */
    public static function reset():Void {
        customWidth = null;
        customHeight = null;
        customDpi = null;
    }

    /**
     * Screen / window width in pixels.
     */
    public static function w():Int {
        if (customWidth != null) {
            return customWidth;
        }

        #if hl
        try {
            // Engine drawable size first: it is the space the h2d.Scene (ScaleMode.Resize) draws into.
            var eng = h3d.Engine.getCurrent();
            if (eng != null && eng.width > 0) {
                return eng.width;
            }
            var win = hxd.Window.getInstance();
            if (win != null && win.width > 0) {
                return win.width;
            }
        } catch (e:Dynamic) {}
        #end

        return DEFAULT_WIDTH;
    }

    /**
     * Screen / window height in pixels.
     */
    public static function h():Int {
        if (customHeight != null) {
            return customHeight;
        }

        #if hl
        try {
            var eng = h3d.Engine.getCurrent();
            if (eng != null && eng.height > 0) {
                return eng.height;
            }
            var win = hxd.Window.getInstance();
            if (win != null && win.height > 0) {
                return win.height;
            }
        } catch (e:Dynamic) {}
        #end

        return DEFAULT_HEIGHT;
    }

    /**
     * Aspect ratio (width / height).
     */
    public static inline function ratio():Float {
        var currentHeight = h();
        return currentHeight > 0 ? (w() / currentHeight) : 1.0;
    }

    /**
     * Screen density in dots per inch (DPI).
     */
    public static function dpi():Float {
        if (customDpi != null) {
            return customDpi;
        }
        if (systemDpi != null) {
            return systemDpi;
        }
        return DEFAULT_DPI;
    }

    /**
     * True if width < height.
     */
    public static inline function isPortrait():Bool {
        return w() < h();
    }

    /**
     * True if width >= height.
     */
    public static inline function isLandscape():Bool {
        return w() >= h();
    }

    /**
     * Converts pixels to centimeters based on screen DPI.
     */
    public static inline function px2cm(px:Float):Float {
        return (px / dpi()) * INCH_TO_CM;
    }

    /**
     * Converts centimeters to pixels based on screen DPI.
     */
    public static inline function cm2px(cm:Float):Float {
        return (cm / INCH_TO_CM) * dpi();
    }

    /**
     * Screen width in centimeters.
     */
    public static inline function wcm():Float {
        return px2cm(w());
    }

    /**
     * Screen height in centimeters.
     */
    public static inline function hcm():Float {
        return px2cm(h());
    }
}
