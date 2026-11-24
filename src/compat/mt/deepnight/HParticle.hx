package mt.deepnight;

import mt.MLib;
#if heaps
import h2d.Tile;
import h2d.SpriteBatch;
#end

class ParticleBounds {
	public var x : Float;
	public var y : Float;
	public var width : Float;
	public var height : Float;

	public function new(x:Float, y:Float, w:Float, h:Float) {
		this.x = x;
		this.y = y;
		this.width = w;
		this.height = h;
	}

	public inline function contains(px:Float, py:Float):Bool {
		return px >= x && px <= x + width && py >= y && py <= y + height;
	}
}

#if heaps

class HParticle extends BatchElement {
	public static var DEFAULT_BOUNDS : Null<ParticleBounds> = null;

	var stamp					: Float;
	public var dx				: Float;
	public var dy				: Float;
	public var da				: Float; // alpha delta
	public var ds				: Float; // scale delta
	public var dsx				: Float; // scaleX delta
	public var dsy				: Float; // scaleY delta
	public var scaleMul			: Float;
	public var dr				: Float; // rotation delta
	public var frict(never,set)	: Float;
	public var frictX			: Float;
	public var frictY			: Float;
	public var gx				: Float;
	public var gy				: Float;
	public var bounceMul		: Float;
	public var life(never,set)	: Float;
	var rlife					: Float;
	var maxLife					: Float;
	public var bounds			: Null<ParticleBounds>;
	public var groundY			: Null<Float>;
	public var groupId			: Null<String>;
	public var fadeOutSpeed		: Float;
	public var time(get,never)	: Float;
	public var maxAlpha(default,set): Float;
	public var delay(default, set)	: Float;

	public var onStart			: Null<Void->Void>;
	public var onBounce			: Null<Void->Void>;
	public var onUpdate			: Null<Void->Void>;
	public var onKill			: Null<Void->Void>;

	public var pixel			: Bool;
	public var killOnLifeOut	: Bool;
	public var killed			: Bool;
	public var pooled			: Bool;
	public var group			: Null<Int>;

	public function new(t:Tile, ?x:Float = 0.0, ?y:Float = 0.0) {
		super(t);
		this.x = x;
		this.y = y;
		pooled = false;
		reset(t, x, y);
	}

	public function reset(?newTile:Tile, ?nx:Float, ?ny:Float) {
		if (newTile != null)
			t = newTile;

		if (nx != null && ny != null) {
			x = nx;
			y = ny;
		}

		rotation = 0;
		scaleX = scaleY = 1;
		r = g = b = 1;
		alpha = 1;
		scaleMul = 1;
		visible = true;

		stamp = haxe.Timer.stamp();
		if (t != null)
			t.setCenterRatio(0.5, 0.5);
		killed = false;
		maxAlpha = 1;
		dx = dy = da = dr = ds = dsx = dsy = 0;
		gx = gy = 0;
		frictX = frictY = 1;
		fadeOutSpeed = 0.1;
		bounceMul = 0.85;
		delay = 0;
		life = 30;
		pixel = false;
		bounds = DEFAULT_BOUNDS;
		killOnLifeOut = false;
		groundY = null;
		groupId = null;

		onStart = null;
		onKill = null;
		onBounce = null;
		onUpdate = null;
	}

	public static function initPool(sb:SpriteBatch, count:Int) : Array<HParticle> {
		var pool = [];
		var baseTile = sb.tile != null ? sb.tile.clone().sub(0, 0, 2, 2) : Tile.fromColor(0xFFFFFF, 2, 2);
		for (i in 0...count) {
			var p = new mt.deepnight.HParticle(baseTile);
			sb.add(p);
			p.pooled = true;
			p.kill();
			pool.push(p);
		}
		return pool;
	}

	public static function allocFromPool(pool:Array<HParticle>, t:Tile, ?x:Float = 0.0, ?y:Float = 0.0) : HParticle {
		var oldest : HParticle = null;
		for (p in pool) {
			if (p.killed) {
				p.reset(t, x, y);
				return p;
			} else if (oldest == null || p.stamp <= oldest.stamp) {
				oldest = p;
			}
		}
		if (oldest != null) {
			oldest.reset(t, x, y);
			return oldest;
		}
		var fallback = new HParticle(t, x, y);
		return fallback;
	}

	public inline function rnd(min:Float, max:Float, ?sign:Bool) return mt.deepnight.Lib.rnd(min, max, sign);
	public inline function irnd(min:Int, max:Int, ?sign:Bool) return mt.deepnight.Lib.irnd(min, max, sign);

	inline function set_maxAlpha(v:Float):Float {
		if (alpha > v)
			alpha = v;
		maxAlpha = v;
		return v;
	}

	public inline function setDelay(d:Float) { this.delay = d; }
	public inline function setLife(d:Float) { this.life = d; }
	public inline function getTime():Float { return this.time; }
	public inline function getWidth():Float { return this.width; }
	public inline function getHeight():Float { return this.height; }
	public inline function setWidth(v:Float):Float { return this.width = v; }
	public inline function setHeight(v:Float):Float { return this.height = v; }
	public inline function setFriction(v:Float):Float { return this.frict = v; }

	public inline function setCenterRatio(xr:Float, yr:Float) {
		if (t != null) t.setCenterRatio(xr, yr);
	}

	public inline function setPivotCoord(px:Float, py:Float) {
		if (t != null) {
			t.dx = -Std.int(px);
			t.dy = -Std.int(py);
		}
	}

	inline function set_frict(v:Float):Float return frictX = frictY = v;

	public function fadeIn(targetAlpha:Float, spd:Float) {
		this.alpha = 0;
		maxAlpha = targetAlpha;
		da = spd;
	}

	inline function set_delay(d:Float):Float {
		visible = d <= 0;
		return delay = d;
	}

	function set_life(l:Float):Float {
		if (l < 0) l = 0;
		rlife = l;
		maxLife = l;
		return l;
	}

	inline function get_time():Float {
		return maxLife > 0 ? (1 - (rlife + alpha) / (maxLife + 1)) : 1.0;
	}

	public function kill() {
		alpha = 0;
		life = 0;
		killed = true;

		if (pooled)
			visible = false;
		else
			dispose();
	}

	public function dispose() {
		remove();
		bounds = null;
	}

	public inline function isAlive():Bool {
		return rlife > 0 && !killed;
	}

	public inline function getSpeed():Float {
		return Math.sqrt(dx * dx + dy * dy);
	}

	public inline function sign():Float {
		return Std.random(2) * 2 - 1;
	}

	public inline function randFloat(f:Float):Float {
		return Std.random(Std.int(f * 10000)) / 10000;
	}

	public inline function moveAng(ang:Float, spd:Float) {
		dx = Math.cos(ang) * spd;
		dy = Math.sin(ang) * spd;
	}

	public inline function moveTo(tx:Float, ty:Float, spd:Float) {
		var ang = Math.atan2(ty - y, tx - x);
		dx = Math.cos(ang) * spd;
		dy = Math.sin(ang) * spd;
	}

	public inline function moveAwayFrom(tx:Float, ty:Float, spd:Float) {
		var ang = Math.atan2(ty - y, tx - x);
		dx = -Math.cos(ang) * spd;
		dy = -Math.sin(ang) * spd;
	}

	public inline function getMoveAng():Float {
		return Math.atan2(dy, dx);
	}

	override public function update(tmod:Float) : Bool {
		delay -= tmod;
		if (delay > 0 || killed)
			return !killed;

		if (onStart != null) {
			var cb = onStart;
			onStart = null;
			cb();
		}

		// Gravity
		dx += gx * tmod;
		dy += gy * tmod;

		// Friction
		dx *= Math.pow(frictX, tmod);
		dy *= Math.pow(frictY, tmod);

		// Movement
		x += dx * tmod;
		y += dy * tmod;

		// Ground bounce
		if (groundY != null && dy > 0 && y >= groundY) {
			dy = -dy * bounceMul;
			y = groundY - 1;
			if (onBounce != null)
				onBounce();
		}

		// Rotation & Scale
		rotation += dr * tmod;
		scaleX += (ds + dsx) * tmod;
		scaleY += (ds + dsy) * tmod;
		scaleX *= Math.pow(scaleMul, tmod);
		scaleY *= Math.pow(scaleMul, tmod);

		// Fade in
		if (rlife > 0 && da != 0) {
			alpha += da * tmod;
			if (alpha > maxAlpha) {
				da = 0;
				alpha = maxAlpha;
			}
		}

		rlife -= tmod;

		// Fade out
		if (rlife <= 0) {
			alpha -= fadeOutSpeed * tmod;
		}

		// Death condition
		if ((rlife <= 0 && (alpha <= 0 || killOnLifeOut)) || (bounds != null && !bounds.contains(x, y))) {
			if (onKill != null) {
				var cb = onKill;
				onKill = null;
				cb();
			}
			kill();
		} else if (onUpdate != null) {
			onUpdate();
		}
		return !killed;
	}
}

#else

// Pure headless fallback for --interp
class HParticle {
	public static var DEFAULT_BOUNDS : Null<ParticleBounds> = null;

	public var x : Float = 0.0;
	public var y : Float = 0.0;
	public var scaleX : Float = 1.0;
	public var scaleY : Float = 1.0;
	public var rotation : Float = 0.0;
	public var r : Float = 1.0;
	public var g : Float = 1.0;
	public var b : Float = 1.0;
	public var a : Float = 1.0;
	public var alpha : Float = 1.0;
	public var visible : Bool = true;

	var stamp : Float = 0.0;
	public var dx : Float = 0.0;
	public var dy : Float = 0.0;
	public var da : Float = 0.0;
	public var ds : Float = 0.0;
	public var dsx : Float = 0.0;
	public var dsy : Float = 0.0;
	public var scaleMul : Float = 1.0;
	public var dr : Float = 0.0;
	public var frict(never,set) : Float;
	public var frictX : Float = 1.0;
	public var frictY : Float = 1.0;
	public var gx : Float = 0.0;
	public var gy : Float = 0.0;
	public var bounceMul : Float = 0.85;
	public var life(never,set) : Float;
	var rlife : Float = 30.0;
	var maxLife : Float = 30.0;
	public var bounds : Null<ParticleBounds> = null;
	public var groundY : Null<Float> = null;
	public var groupId : Null<String> = null;
	public var fadeOutSpeed : Float = 0.1;
	public var time(get,never) : Float;
	public var maxAlpha(default,set) : Float = 1.0;
	public var delay(default, set) : Float = 0.0;

	public var onStart : Null<Void->Void> = null;
	public var onBounce : Null<Void->Void> = null;
	public var onUpdate : Null<Void->Void> = null;
	public var onKill : Null<Void->Void> = null;

	public var pixel : Bool = false;
	public var killOnLifeOut : Bool = false;
	public var killed : Bool = false;
	public var pooled : Bool = false;
	public var group : Null<Int> = null;

	public var width : Float = 1.0;
	public var height : Float = 1.0;

	public function new(?t:Dynamic, ?x:Float = 0.0, ?y:Float = 0.0) {
		this.x = x;
		this.y = y;
		reset(t, x, y);
	}

	public function reset(?newTile:Dynamic, ?nx:Float, ?ny:Float) {
		if (nx != null && ny != null) {
			x = nx;
			y = ny;
		}
		rotation = 0;
		scaleX = scaleY = 1;
		r = g = b = a = alpha = 1;
		scaleMul = 1;
		visible = true;
		stamp = haxe.Timer.stamp();
		killed = false;
		maxAlpha = 1;
		dx = dy = da = dr = ds = dsx = dsy = 0;
		gx = gy = 0;
		frictX = frictY = 1;
		fadeOutSpeed = 0.1;
		bounceMul = 0.85;
		delay = 0;
		life = 30;
		pixel = false;
		bounds = DEFAULT_BOUNDS;
		killOnLifeOut = false;
		groundY = null;
		groupId = null;
		onStart = onKill = onBounce = onUpdate = null;
	}

	public static function initPool(sb:Dynamic, count:Int):Array<HParticle> {
		var pool = [];
		for (i in 0...count) {
			var p = new HParticle(null);
			p.pooled = true;
			p.kill();
			pool.push(p);
		}
		return pool;
	}

	public static function allocFromPool(pool:Array<HParticle>, t:Dynamic, ?x:Float = 0.0, ?y:Float = 0.0):HParticle {
		for (p in pool) {
			if (p.killed) {
				p.reset(t, x, y);
				return p;
			}
		}
		var p = new HParticle(t, x, y);
		return p;
	}

	inline function set_frict(v:Float):Float return frictX = frictY = v;
	inline function set_maxAlpha(v:Float):Float {
		if (alpha > v) alpha = v;
		return maxAlpha = v;
	}
	inline function set_delay(d:Float):Float {
		visible = d <= 0;
		return delay = d;
	}
	function set_life(l:Float):Float {
		if (l < 0) l = 0;
		rlife = maxLife = l;
		return l;
	}
	inline function get_time():Float return maxLife > 0 ? (1 - (rlife + alpha) / (maxLife + 1)) : 1.0;

	public inline function rnd(min:Float, max:Float, ?sign:Bool) return mt.deepnight.Lib.rnd(min, max, sign);
	public inline function irnd(min:Int, max:Int, ?sign:Bool) return mt.deepnight.Lib.irnd(min, max, sign);
	public inline function setScale(v:Float) { scaleX = scaleY = v; }
	public inline function scale(v:Float) { scaleX *= v; scaleY *= v; }
	public inline function scale(v:Float) { scaleX *= v; scaleY *= v; }
	public inline function setPos(px:Float, py:Float) { x = px; y = py; }
	public inline function setCenterRatio(xr:Float, yr:Float) {}
	public inline function setPivotCoord(px:Float, py:Float) {}

	public function fadeIn(targetAlpha:Float, spd:Float) {
		alpha = 0;
		maxAlpha = targetAlpha;
		da = spd;
	}

	public function kill() {
		alpha = 0;
		life = 0;
		killed = true;
		if (pooled) visible = false;
	}

	public function dispose() {
		bounds = null;
	}

	public inline function isAlive():Bool return rlife > 0 && !killed;
	public inline function getSpeed():Float return Math.sqrt(dx * dx + dy * dy);
	public inline function sign():Float return Std.random(2) * 2 - 1;
	public inline function randFloat(f:Float):Float return Std.random(Std.int(f * 10000)) / 10000;

	public inline function moveAng(ang:Float, spd:Float) {
		dx = Math.cos(ang) * spd;
		dy = Math.sin(ang) * spd;
	}
	public inline function moveTo(tx:Float, ty:Float, spd:Float) {
		var ang = Math.atan2(ty - y, tx - x);
		dx = Math.cos(ang) * spd;
		dy = Math.sin(ang) * spd;
	}
	public inline function moveAwayFrom(tx:Float, ty:Float, spd:Float) {
		var ang = Math.atan2(ty - y, tx - x);
		dx = -Math.cos(ang) * spd;
		dy = -Math.sin(ang) * spd;
	}
	public inline function getMoveAng():Float return Math.atan2(dy, dx);

	public function update(?tmod:Float = 1.0) {
		delay -= tmod;
		if (delay > 0 || killed) return;
		if (onStart != null) { var cb = onStart; onStart = null; cb(); }
		dx += gx * tmod;
		dy += gy * tmod;
		dx *= Math.pow(frictX, tmod);
		dy *= Math.pow(frictY, tmod);
		x += dx * tmod;
		y += dy * tmod;
		if (groundY != null && dy > 0 && y >= groundY) {
			dy = -dy * bounceMul;
			y = groundY - 1;
			if (onBounce != null) onBounce();
		}
		rotation += dr * tmod;
		scaleX += (ds + dsx) * tmod;
		scaleY += (ds + dsy) * tmod;
		scaleX *= Math.pow(scaleMul, tmod);
		scaleY *= Math.pow(scaleMul, tmod);
		if (rlife > 0 && da != 0) {
			alpha += da * tmod;
			if (alpha > maxAlpha) { da = 0; alpha = maxAlpha; }
		}
		rlife -= tmod;
		if (rlife <= 0) alpha -= fadeOutSpeed * tmod;
		if ((rlife <= 0 && (alpha <= 0 || killOnLifeOut)) || (bounds != null && !bounds.contains(x, y))) {
			if (onKill != null) { var cb = onKill; onKill = null; cb(); }
			kill();
		} else if (onUpdate != null) {
			onUpdate();
		}
	}
}

#end
