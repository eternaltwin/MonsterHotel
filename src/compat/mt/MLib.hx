package mt;

class MLib {
    public static inline var PI : Float = 3.1415926535897932384626433832795;
    public static inline var PIHALF : Float = 1.5707963267948966192313216916398;
    public static inline var PI2 : Float = 6.283185307179586476925286766559;
    public static inline var EPS : Float = 1e-6;

    public static inline function min(a:Int, b:Int) : Int {
        return a < b ? a : b;
    }

    public static inline function max(a:Int, b:Int) : Int {
        return a > b ? a : b;
    }

    public static inline function fmin(a:Float, b:Float) : Float {
        return a < b ? a : b;
    }

    public static inline function fmax(a:Float, b:Float) : Float {
        return a > b ? a : b;
    }

    public static inline function round(v:Float) : Int {
        return Math.round(v);
    }

    public static inline function floor(v:Float) : Int {
        return Math.floor(v);
    }

    public static inline function ceil(v:Float) : Int {
        return Math.ceil(v);
    }

    public static inline function iabs(v:Int) : Int {
        return v < 0 ? -v : v;
    }

    public static inline function fabs(v:Float) : Float {
        return Math.abs(v);
    }

    public static inline function abs(v:Float) : Float {
        return Math.abs(v);
    }

    public static inline function clamp(v:Int, minVal:Int, maxVal:Int) : Int {
        return v < minVal ? minVal : (v > maxVal ? maxVal : v);
    }

    public static inline function fclamp(v:Float, minVal:Float, maxVal:Float) : Float {
        return v < minVal ? minVal : (v > maxVal ? maxVal : v);
    }

    public static inline function sign(v:Float) : Int {
        return v < 0 ? -1 : (v > 0 ? 1 : 0);
    }

    public static inline function isign(v:Int) : Int {
        return v < 0 ? -1 : (v > 0 ? 1 : 0);
    }

    public static inline function dist(x1:Float, y1:Float, x2:Float, y2:Float) : Float {
        var dx = x2 - x1;
        var dy = y2 - y1;
        return Math.sqrt(dx * dx + dy * dy);
    }

    public static inline function distSqr(x1:Float, y1:Float, x2:Float, y2:Float) : Float {
        var dx = x2 - x1;
        var dy = y2 - y1;
        return dx * dx + dy * dy;
    }

    public static inline function inRange(v:Float, minVal:Float, maxVal:Float) : Bool {
        return v >= minVal && v <= maxVal;
    }

    public static inline function wrap(v:Int, minVal:Int, maxVal:Int) : Int {
        var range = maxVal - minVal + 1;
        if (range <= 0) return minVal;
        var res = (v - minVal) % range;
        if (res < 0) res += range;
        return minVal + res;
    }
}
