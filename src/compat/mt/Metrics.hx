package mt;

/**
 * Pixel abstract, internally stores pixels
 */
abstract Px(Float) from Float to Float {
	public inline function new(v:Float) {
		this = v;
	}

	@:from
	public static inline function fromFloat(f:Float):Px {
		return new Px(f);
	}

	@:from
	public static function fromString(str:String):Px {
		var suff = ~/[a-z%]+/;
		var matched = suff.match(str) ? suff.matched(0) : "px";
		return new Px(mt.Metrics.convert(Std.parseFloat(str), matched));
	}

	@:to
	public inline function toFloat():Float {
		return this;
	}

	@:to
	public inline function toInt():Int {
		return Std.int(this);
	}

	@:commutative @:op(A + B) public static inline function add(r:Px, l:Float):Px return new Px(r.toFloat() + l);
	@:op(A - B) public static inline function sub(r:Px, l:Float):Px return new Px(r.toFloat() - l);
	@:op(A - B) public static inline function rsub(r:Float, l:Px):Px return new Px(r - l.toFloat());
	@:commutative @:op(A * B) public static inline function mul(r:Px, l:Float):Px return new Px(r.toFloat() * l);
	@:op(A / B) public static inline function div(r:Px, l:Float):Px return new Px(r.toFloat() / l);

	@:op(A > B) public static inline function gt(r:Px, l:Float):Bool return r.toFloat() > l;
	@:op(A < B) public static inline function lt(r:Px, l:Float):Bool return r.toFloat() < l;
	@:op(A >= B) public static inline function gte(r:Px, l:Float):Bool return r.toFloat() >= l;
	@:op(A <= B) public static inline function lte(r:Px, l:Float):Bool return r.toFloat() <= l;
	@:op(A == B) public static inline function eq(r:Px, l:Float):Bool return r.toFloat() == l;

	@:op(A % B) public static inline function mod(r:Px, l:Float):Px return new Px(r.toFloat() % l);
}

/**
 * Metrics: Stage dimensions and units conversion
 */
class Metrics {
	public static var fakeW : Null<Int> = null;
	public static var fakeH : Null<Int> = null;

	/**
	 * Size of the area the scene is laid out in.
	 * Heaps 2.1 uses the engine's drawable size for `h2d.Scene` under `ScaleMode.Resize`,
	 * so the engine is preferred: layout metrics then always match what is drawn.
	 * `hxd.Window` (which can lag behind a resize or report a different unit on high-DPI
	 * displays) is only the fallback. `hxd.Stage` is a deprecated alias of `hxd.Window`.
	 */
	static function viewSize():{w:Int, h:Int} {
		#if heaps
		var e = h3d.Engine.getCurrent();
		if (e != null && e.width > 0 && e.height > 0) return {w: e.width, h: e.height};
		var win = hxd.Window.getInstance();
		if (win != null && win.width > 0 && win.height > 0) return {w: win.width, h: win.height};
		#end
		return null;
	}

	public static inline function h():Int {
		if (fakeH != null) return fakeH;
		var v = viewSize();
		return v != null ? v.h : 1920;
	}

	public static inline function w():Int {
		if (fakeW != null) return fakeW;
		var v = viewSize();
		return v != null ? v.w : 1080;
	}

	public static inline function wcm():Float return px2cm(w());
	public static inline function hcm():Float return px2cm(h());

	public static inline function isPortrait():Bool return w() < h();
	public static inline function isLandscape():Bool return w() >= h();

	public static inline function pixelDensity():Float return 1.0;

	/** Physical screen DPI: single source shared with mh.platform.Metrics. */
	public static inline function dpi():Float return mh.platform.Metrics.dpi();

	/** dp is density-independent: 1dp = 1px at the reference density (160), as before. */
	public static inline function dp2px(dp:Float):Float {
		return dp;
	}

	public static inline function px2dp(px:Float):Float {
		return px;
	}

	public static inline function cm2px(cm:Float):Float {
		var inch = cm * CM2INCH;
		return inch * dpi();
	}

	public static inline function px2cm(px:Float):Float {
		return px / cm2px(1.0);
	}

	public static inline var CM2INCH = 1.0 / 2.54;
	public static inline var INCH2CM = 2.54;
	public static inline var PT2INCH = 1.0 / 72;
	public static inline var INCH2PT = 72;
	public static inline var DP2INCH = 1.0 / 160;
	public static inline var INCH2DP = 160;
	public static inline var M2CM = 0.001;
	public static inline var CM2M = 1000.0;

	public static inline function px(str:String):Px return Px.fromString(str);
	public static inline function pxi(str:String):Int return Std.int(Px.fromString(str));

	public static inline function a2px(v:Float):Float {
		var t = h() > w() ? v * w() / 500 : v * h() / 500;
		var dp = dp2px(v);
		if (t > 0)
			return Math.min(1.8 * dp, Math.max(dp, t));
		else
			return Math.max(1.8 * dp, Math.min(dp, t));
	}

	public static inline function vpx2px(v:Float):Float {
		return isPortrait() ? v * Math.min(h() / 480, w() / 320) : v * Math.min(w() / 480, h() / 320);
	}

	public static inline function vpx2pxi(v:Float):Int {
		return Math.round(vpx2px(v));
	}

	public static function convert(v:Float, u:String):Float {
		return switch (u) {
			case "px": v;
			case "%h": h() * v * 0.01;
			case "%w": w() * v * 0.01;
			case "cm": cm2px(v);
			case "m": cm2px(Metrics.M2CM * v);
			case "in": cm2px(Metrics.INCH2CM * v);
			case "pt": cm2px(Metrics.INCH2CM * Metrics.PT2INCH * v);
			case "dp": dp2px(v);
			case "a": a2px(v);
			case "vpx": vpx2px(v);
			case "x", "vpxi": Math.round(vpx2px(v));
			default: v;
		}
	}
}
