import mt.MLib;
import h2d.Tile;
import h2d.SpriteBatch;
import mt.deepnight.slb.BLib;
import mh.render.CompatBatch;

class TiledTexture extends h2d.Object {
	public var baseX		: Float;
	public var baseY		: Float;
	public var wid			: Float;
	public var hei			: Float;
	public var priority		: Int;

	public var lib			: BLib;
	public var sb			: SpriteBatch;
	public var elements		: Array<BatchElement>;

	public function new(sb:SpriteBatch, lib:BLib, x:Float, y:Float, w:Float, h:Float) {
		super(sb);
		this.sb = sb;
		this.lib = lib;
		baseX = x;
		baseY = y;
		wid = w;
		hei = h;
		priority = 0;
		elements = [];
	}

	override function onRemove():Void {
		clearElements();
		super.onRemove();
	}

	function clearElements():Void {
		if (elements != null) {
			for (e in elements) {
				if (e != null)
					e.remove();
			}
			elements = [];
		}
	}

	public function dispose():Void {
		clearElements();
		elements = null;
		sb = null;
		lib = null;
		remove();
	}

	public function setPriority(p:Int):Void {
		priority = p;
		if (elements != null) {
			for (e in elements) {
				if (Std.isOfType(e, CompatBatchElement)) {
					(cast e : CompatBatchElement).changePriority(priority);
				}
			}
		}
	}

	public function fill(k:String, frame:Int, scale:Float, alpha:Float):Void {
		clearElements();
		if (lib == null || sb == null || scale <= 0)
			return;

		var fd = lib.getFrameData(k, frame);
		var baseTile = lib.getTile(k, frame);
		if (baseTile == null)
			return;

		var dx = 0.0;
		var dy = 0.0;
		var rwid = (fd != null && fd.realFrame != null ? fd.realFrame.realWid : baseTile.width) * scale;
		var rhei = (fd != null && fd.realFrame != null ? fd.realFrame.realHei : baseTile.height) * scale;

		if (rwid <= 0 || rhei <= 0)
			return;

		var isCompat = Std.isOfType(sb, CompatBatch);
		var compatSb:CompatBatch = isCompat ? cast sb : null;

		while (dy < hei) {
			var t = baseTile;

			// Crop tile
			if (dx + rwid >= wid || dy + rhei >= hei) {
				var nw = (wid - dx) / scale;
				var nh = (hei - dy) / scale;
				t = t.sub(0, 0, Std.int(MLib.fmin(t.width, nw)), Std.int(MLib.fmin(t.height, nh)));
			}

			// Add it
			var b:BatchElement;
			if (compatSb != null) {
				b = compatSb.allocElement(t, priority);
			} else {
				b = sb.alloc(t);
			}

			b.alpha = alpha;
			b.scaleX = scale;
			b.scaleY = scale;
			b.x = baseX + dx;
			b.y = baseY + dy;

			dx += rwid;
			if (dx >= wid) {
				dx = 0;
				dy += rhei;
			}
			elements.push(b);
		}
	}
}
