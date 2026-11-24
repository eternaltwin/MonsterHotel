package mt.deepnight;

import mt.MLib;

#if macro
import haxe.macro.Expr;
import haxe.macro.Context;
#end

enum TType {
	TLinear;
	TLoop;
	TLoopEaseIn;
	TLoopEaseOut;
	TEase;
	TEaseIn;
	TEaseOut;
	TBurn;
	TBurnIn;
	TBurnOut;
	TZigZag;
	TRand;
	TShake;
	TShakeBoth;
	TJump;
	TElasticEnd;
	TBackOut;
}

class Tween {
	var tw : Tweenie;
	public var done(default, null) : Bool;
	public var paused : Bool;

	public var getter : Void->Float;
	public var setter : Float->Void;
	public var n : Float;
	public var ln : Float;
	public var speed : Float;
	public var from : Float;
	public var to : Float;
	public var type(default, set) : TType;
	public var plays : Int;
	var pixelSnap : Bool;
	public var delay : Int;

	public function new(tw:Tweenie) {
		this.tw = tw;
		paused = false;
		done = false;
		n = ln = 0;
		delay = 0;
		speed = 1;
		type = TEase;
		plays = 1;
		pixelSnap = false;
	}

	public inline function toString():String {
		return '$from => $to ($type): ${ln * 100}%';
	}

	function set_type(t:TType):TType {
		type = t;
		interpolate = switch (type) {
			case TLinear: function(step) return step;
			case TRand: function(step) return step;
			case TEase: function(step) return bezier(step, 0, 0, 1, 1);
			case TEaseIn: function(step) return bezier(step, 0, 0, 0.5, 1);
			case TEaseOut: function(step) return bezier(step, 0, 0.5, 1, 1);
			case TBurn: function(step) return bezier(step, 0, 1, 0, 1);
			case TBurnIn: function(step) return bezier(step, 0, 1, 1, 1);
			case TBurnOut: function(step) return bezier(step, 0, 0, 0, 1);
			case TZigZag: function(step) return bezier(step, 0, 2.5, -1.5, 1);
			case TLoop: function(step) return bezier(step, 0, 1.33, 1.33, 0);
			case TLoopEaseIn: function(step) return bezier(step, 0, 0, 2.25, 0);
			case TLoopEaseOut: function(step) return bezier(step, 0, 2.25, 0, 0);
			case TShake: function(step) return bezier(step, 0.5, 1.22, 1.25, 0);
			case TShakeBoth: function(step) return bezier(step, 0.5, 1.22, 1.25, 0);
			case TJump: function(step) return bezier(step, 0, 2, 2.79, 1);
			case TElasticEnd: function(step) return bezier(step, 0, 0.7, 1.5, 1);
			case TBackOut: function(step) {
				var s = 1.70158;
				return (step = step / 1 - 1) * step * ((s + 1) * step + s) + 1;
			}
		};
		return type;
	}

	public dynamic function onUpdate():Void {}
	public dynamic function onUpdateT(t:Float):Void {}
	public dynamic function onEnd():Void {}
	public dynamic function onStart():Void {}

	public function end(cb:Void->Void):Tween {
		onEnd = cb;
		return this;
	}

	public function start(cb:Void->Void):Tween {
		onStart = cb;
		return this;
	}

	public function update(cb:Void->Void):Tween {
		onUpdate = cb;
		return this;
	}

	public function updateT(cb:Float->Void):Tween {
		onUpdateT = cb;
		return this;
	}

	dynamic function chainedEvent():Void {}
	dynamic function interpolate(v:Float):Float { return v; }

	public function pixel():Tween {
		pixelSnap = true;
		return this;
	}

	inline function bezier(t:Float, p0:Float, p1:Float, p2:Float, p3:Float):Float {
		return fastPow3(1 - t) * p0 +
			3 * t * fastPow2(1 - t) * p1 +
			3 * fastPow2(t) * (1 - t) * p2 +
			fastPow3(t) * p3;
	}

	inline function fastPow2(n:Float):Float return n * n;
	inline function fastPow3(n:Float):Float return n * n * n;

	public function delayFrames(d:Int) {
		delay = d;
	}

	public function delayMs(d:Float) {
		delay = MLib.round(d * tw.baseFps / 1000.0);
	}

	public inline function chain(to:Float, ?ease:TType, ?duration:Float):Tween {
		return chainMs(to, ease, duration);
	}

	public function chainMs(to:Float, ?ease:TType, ?duration_ms:Float):Tween {
		var t = @:privateAccess tw.create_(getter, setter, null, to, ease, duration_ms, true);
		t.paused = true;
		chainedEvent = function() {
			t.paused = false;
			t.from = t.getter();
		};
		return t;
	}

	public function endWithoutCallbacks() {
		done = true;
	}

	@:allow(mt.deepnight.Tweenie) function complete(?fl_allowLoop:Bool = false) {
		var v = from + (to - from) * interpolate(1);
		if (pixelSnap)
			v = MLib.round(v);
		setter(v);
		onUpdate();
		onUpdateT(1);
		onEnd();
		chainedEvent();
		if (fl_allowLoop && (plays == -1 || plays > 1)) {
			if (plays != -1)
				plays--;
			n = ln = 0;
		} else {
			done = true;
		}
	}

	@:allow(mt.deepnight.Tweenie) function internalUpdate(dt:Float):Bool {
		if (done)
			return true;

		if (paused)
			return false;

		if (delay > 0) {
			delay--;
			return false;
		}

		if (onStart != null) {
			var cb = onStart;
			onStart = null;
			cb();
		}

		var dist = to - from;
		if (type == TRand)
			ln += if (Std.random(100) < 33) speed * dt else 0;
		else
			ln += speed * dt;

		n = interpolate(ln);
		if (ln < 1) {
			var val = if (type != TShake && type != TShakeBoth)
				from + n * dist;
			else if (type == TShake)
				from + Math.random() * MLib.fabs(n * dist) * (dist > 0 ? 1 : -1);
			else
				from + Math.random() * n * dist * (Std.random(2) * 2 - 1);

			if (pixelSnap)
				val = MLib.round(val);
			setter(val);
			onUpdate();
			onUpdateT(ln);
		} else {
			complete(true);
		}

		return done;
	}
}

class Tweenie {
	static var DEFAULT_DURATION = 1000.0; // 1000 ms

	var tlist : Null<Array<Tween>>;
	public var baseFps(default, null) : Float;

	public function new(?fps:Float = 30.0) {
		baseFps = fps;
		tlist = new Array();
	}

	public inline function count():Int {
		return tlist != null ? tlist.length : 0;
	}

	#if macro
	static function isTTypeExpr(e:Expr):Bool {
		if (e == null) return false;
		return switch (e.expr) {
			case EConst(CIdent(id)):
				id.indexOf("T") == 0 && (
					id == "TLinear" || id == "TLoop" || id == "TLoopEaseIn" || id == "TLoopEaseOut" ||
					id == "TEase" || id == "TEaseIn" || id == "TEaseOut" || id == "TBurn" ||
					id == "TBurnIn" || id == "TBurnOut" || id == "TZigZag" || id == "TRand" ||
					id == "TShake" || id == "TShakeBoth" || id == "TJump" || id == "TElasticEnd" ||
					id == "TBackOut"
				);
			case EField(_, id):
				id.indexOf("T") == 0;
			default:
				false;
		}
	}

	static function getGetterSetter(field:ExprOf<Dynamic>) {
		var p = Context.currentPos();
		var tdynamic:ComplexType = TPath({pack: [], name: "Dynamic"});

		return {
			getter: {
				pos: p,
				expr: EFunction(null, {
					args: [],
					ret: tdynamic,
					expr: macro return $field,
				})
			},
			setter: {
				pos: p,
				expr: EFunction(null, {
					args: [{name: "_setV", type: tdynamic}],
					ret: null,
					expr: macro $field = _setV,
				})
			},
		};
	}

	static function buildCreateExpr(ethis:Expr, field:ExprOf<Dynamic>, toExpr:ExprOf<Float>, ?a3:Expr, ?a4:Expr) {
		var gs = getGetterSetter(field);
		var p = Context.currentPos();
		var delay:Expr = null;
		var from:Expr = null;
		var to = toExpr;

		switch (toExpr.expr) {
			case EBinop(OpGt, e1, e2):
				switch (e1.expr) {
					case EBinop(OpOr, d, f):
						delay = d;
						from = f;
						to = e2;
					default:
						from = e1;
						to = e2;
				}
			case EBinop(OpOr, d, t):
				delay = d;
				to = t;
			default:
		}

		var tp:Expr = null;
		var ms:Expr = null;

		if (a3 != null && a4 != null) {
			if (isTTypeExpr(a3)) {
				tp = a3;
				ms = a4;
			} else {
				ms = a3;
				tp = a4;
			}
		} else if (a3 != null) {
			if (isTTypeExpr(a3))
				tp = a3;
			else
				ms = a3;
		}

		if (from == null) from = macro null;
		if (tp == null) tp = macro null;
		if (ms == null) ms = macro null;

		var blockContent:Array<Expr> = [];
		blockContent.push(macro var _tween = @:privateAccess $ethis.create_(${gs.getter}, ${gs.setter}, $from, $to, $tp, $ms));

		if (delay != null)
			blockContent.push(macro _tween.delayMs($delay));

		blockContent.push(macro _tween);

		return {pos: p, expr: EBlock(blockContent)};
	}
	#end

	public macro function terminateWithoutCallbacks(ethis:Expr, field:ExprOf<Dynamic>) {
		var gs = getGetterSetter(field);
		return macro @:privateAccess $ethis.terminate_(${gs.getter}, ${gs.setter}, false);
	}

	public macro function complete(ethis:Expr, field:ExprOf<Dynamic>) {
		var gs = getGetterSetter(field);
		return macro @:privateAccess $ethis.terminate_(${gs.getter}, ${gs.setter}, true);
	}

	function terminate_(getter:Void->Float, setter:Float->Void, withCallbacks:Bool) {
		if (tlist == null) return;

		var v = getter();
		for (t in tlist) {
			if (t.done)
				continue;
			var old = t.getter();
			t.setter(old + 1);
			if (getter() != v) {
				t.setter(old);
				if (withCallbacks) {
					t.ln = 1;
					t.complete(false);
				} else {
					t.endWithoutCallbacks();
				}
			} else {
				t.setter(old);
			}
		}
	}

	public macro function create(ethis:Expr, field:ExprOf<Dynamic>, toExpr:ExprOf<Float>, ?a3:Expr, ?a4:Expr) {
		return buildCreateExpr(ethis, field, toExpr, a3, a4);
	}

	public macro function createMs(ethis:Expr, field:ExprOf<Dynamic>, toExpr:ExprOf<Float>, ?a3:Expr, ?a4:Expr) {
		return buildCreateExpr(ethis, field, toExpr, a3, a4);
	}

	public macro function createS(ethis:Expr, field:ExprOf<Dynamic>, toExpr:ExprOf<Float>, ?a3:Expr, ?a4:Expr) {
		var tp:Expr = null;
		var sec:Expr = null;

		if (a3 != null && a4 != null) {
			if (isTTypeExpr(a3)) {
				tp = a3;
				sec = a4;
			} else {
				sec = a3;
				tp = a4;
			}
		} else if (a3 != null) {
			if (isTTypeExpr(a3))
				tp = a3;
			else
				sec = a3;
		}

		var ms = sec != null ? (macro $sec * 1000.0) : null;
		return buildCreateExpr(ethis, field, toExpr, tp, ms);
	}

	function create_(getter:Void->Float, setter:Float->Void, from:Null<Float>, to:Float, ?tp:TType, ?duration_ms:Float, ?allowDuplicates:Bool = false):Tween {
		if (duration_ms == null)
			duration_ms = DEFAULT_DURATION;

		if (!allowDuplicates)
			@:privateAccess terminate_(getter, setter, false);

		var t = new Tween(this);
		t.getter = getter;
		t.setter = setter;
		t.from = from == null ? getter() : from;
		t.speed = 1.0 / (duration_ms * baseFps / 1000.0);
		t.to = to;
		if (tp != null)
			t.type = tp;

		if (from != null)
			setter(from);

		if (tlist != null)
			tlist.push(t);

		return t;
	}

	public function destroy() {
		tlist = null;
	}

	public function completeAll() {
		if (tlist == null) return;
		for (t in tlist)
			t.ln = 1;
		update(1.0);
	}

	public function update(?dt:Float = 1.0) {
		if (tlist == null) return;
		var list = tlist.copy();
		for (t in list) {
			if (t.internalUpdate(dt) && tlist != null)
				tlist.remove(t);
		}
	}
}
