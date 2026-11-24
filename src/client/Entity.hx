import mt.deepnight.slb.*;
import mt.deepnight.Lib;
import mt.MLib;
import mh.render.CompatBatch;
#if (hl || heaps)
import h2d.SpriteBatch;
#end

class Entity {
	public static var ALL : Array<Entity> = [];
	static var GC : Array<Entity> = [];

	var time(get,null)					: Float;
	public var game(get,null)			: Null<Game>;
	public var hotel(get,null)			: Null<b.Hotel>;
	public var shotel(get,null)			: Null<com.SHotel>;
	public var room(default,set)		: Null<b.Room>;
	public var cd						: mt.Cooldown;

	public var destroyAsked(default,null): Bool;
	public var spr						: HSpriteBE;
	var handIcon						: Null<BatchElement>;
	public var dir(default,set)			: Int;
	public var scale					: Float;
	public var gravity					: Float;

	public var xx						: Float;
	public var yy						: Float;

	public var dx						: Float;
	public var dy						: Float;

	public var offset					: Float;
	public var frict					: Float;

	public var centerX(get,null)		: Float;
	public var centerY(get,null)		: Float;
	public var wid						: Int;
	public var hei						: Int;

	public var baseSpeed				: Float;
	public var walkSpeed(get,null)		: Float;
	public var runSpeed(get,null)		: Float;

	public var physics					: Bool;
	public var stable(get,null)			: Bool;

	public var handX(get,never)			: Float;
	public var handY(get,never)			: Float;

	public function new(?r:Dynamic) {
		ALL.push(this);

		xx = yy = 0;
		dx = dy = 0;
		frict = 0.8;
		offset = rnd(0, 10);
		baseSpeed = 0.4;
		wid = 50;
		hei = 100;
		dir = 1;
		physics = true;
		destroyAsked = false;
		scale = 1;
		gravity = 8;

		initSprite();
		if (spr != null)
			spr.setCenterRatio(0.5, 1);

		cd = new mt.Cooldown();

		room = r;
	}

	function initSprite():Void {
		var g = game;
		var sb:h2d.SpriteBatch = g != null ? g.monstersSb0 : null;
		var a = Assets.monsters0;
		spr = new mt.deepnight.slb.HSpriteBE(sb, a, "monsterEyeIdle");
	}

	inline function set_dir(v:Int):Int {
		return dir = v == -1 ? -1 : 1;
	}

	inline function get_time():Float {
		var g = game;
		return g != null ? g.itime : 0.0;
	}

	inline function get_hotel():Null<b.Hotel> {
		return b.Hotel.ME;
	}

	inline function get_shotel():Null<com.SHotel> {
		return Game.ME != null ? Game.ME.shotel : null;
	}

	inline function get_game():Null<Game> {
		return Game.ME;
	}

	inline function get_stable():Bool {
		return !physics || (room != null && yy == (room.globalBottom - room.padding));
	}

	inline function get_walkSpeed():Float return baseSpeed;
	inline function get_runSpeed():Float return baseSpeed * 6;

	inline function rnd(min:Float, max:Float, ?sign:Bool):Float return Lib.rnd(min, max, sign);
	inline function irnd(min:Int, max:Int, ?sign:Bool):Int return Lib.irnd(min, max, sign);

	function get_handX():Float return xx + dir * 40;
	function get_handY():Float return yy - hei * 0.4;
	function get_centerX():Float return xx;
	function get_centerY():Float return yy - hei * 0.5;

	function set_room(r:Null<b.Room>):Null<b.Room> {
		room = r;

		if (room != null) {
			dx = 0;
			dy = 0;
		}

		return room;
	}

	public function setPos(x:Float, y:Float):Void {
		xx = x;
		yy = y;
	}

	public inline function destroy():Void {
		if (!destroyAsked) {
			destroyAsked = true;
			GC.push(this);
		}
	}

	public static function garbageCollector():Void {
		while (GC.length > 0) {
			var e = GC.shift();
			if (e != null)
				e.unregister();
		}
	}

	public function unregister():Void {
		ALL.remove(this);

		if (spr != null) {
			spr.dispose();
			spr = null;
		}

		if (handIcon != null) {
			handIcon.remove();
			handIcon = null;
		}

		room = null;
	}

	public function forceHandIconRefresh():Void {
		if (handIcon != null) {
			handIcon.remove();
			handIcon = null;
		}
		updateHandIcon();
	}

	public function updateHandIcon():Void {
	}

	public function postUpdate():Void {
		if (spr != null) {
			spr.x = Std.int(xx);
			spr.y = Std.int(yy);

			spr.scaleY = scale * (isDragged() ? 1.5 : 1);
			spr.scaleX = spr.scaleY * dir;
		}
	}

	public inline function isDragged():Bool return cd.has("dragged");

	public function update():Void {
		cd.update();

		// X component
		xx += dx;
		dx *= frict;
		if (MLib.fabs(dx) <= 0.001)
			dx = 0;

		// Gravity
		if (physics && !stable)
			dy += gravity;

		// Y component
		yy += dy;
		dy *= frict;
		if (MLib.fabs(dy) <= 0.001)
			dy = 0;

		// Direction
		if (dir == 1 && dx <= -0.1)
			dir = -1;

		if (dir == -1 && dx >= 0.1)
			dir = 1;

		// Capping
		if (room != null && !isDragged()) {
			if (xx < room.globalLeft + 60)
				xx = room.globalLeft + 60;

			if (room.cappedRight && xx > room.globalRight - 60)
				xx = room.globalRight - 60;

			if (yy < room.globalTop)
				yy = room.globalTop;

			if (yy > room.globalBottom - room.padding) {
				dy = 0;
				yy = room.globalBottom - room.padding;
			}
		}
	}
}
