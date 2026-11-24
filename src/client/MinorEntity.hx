import mt.deepnight.slb.*;
import mt.deepnight.Lib;
import mt.MLib;
import mh.render.CompatBatch;

class MinorEntity {
	public static var ALL : Array<MinorEntity> = [];
	static var GC : Array<MinorEntity> = [];

	public var room						: Null<Dynamic>;

	public var destroyed(default,null)	: Bool;
	public var spr						: HSpriteBE;

	public var xx						: Float;
	public var yy						: Float;

	public function new(?r:Dynamic, x:Float, y:Float) {
		ALL.push(this);

		room = r;

		// Direct access to Game.ME (reflection on the class returns null on HashLink, leaving the sprite batch unset)
		var sb:h2d.SpriteBatch = Game.ME != null ? Game.ME.tilesFrontSb : null;

		spr = new mt.deepnight.slb.HSpriteBE(sb, Assets.tiles, "iconTodoRed");
		if (spr != null)
			spr.setCenterRatio(0.5, 1);

		setPos(x, y);
	}

	public static function garbageCollector():Void {
		while (GC.length > 0) {
			var item = GC.shift();
			if (item != null)
				item.unregister();
		}
	}

	public function setPos(x:Float, y:Float):Void {
		xx = x;
		yy = y;
	}

	public inline function destroy():Void {
		if (!destroyed) {
			destroyed = true;
			GC.push(this);
		}
	}

	public function unregister():Void {
		ALL.remove(this);

		if (spr != null) {
			spr.dispose();
			spr = null;
		}

		room = null;
	}

	public function postUpdate():Void {
		if (spr != null) {
			spr.x = Std.int(xx);
			spr.y = Std.int(yy);
		}
	}

	public function update():Void {
	}
}
