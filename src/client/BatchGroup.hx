#if heaps
import h2d.Drawable;
import h2d.SpriteBatch;
import h2d.TextBatchElement;
#else
typedef Drawable = Dynamic;
typedef SpriteBatch = Dynamic;
typedef BatchElement = Dynamic;
typedef TextBatchElement = Dynamic;
#end

/**
 * Batched visual display group managing grouped coordinates, alpha, visibility,
 * and lifecycle for BatchElements, TextBatchElements, and standard Drawables.
 */
class BatchGroup {
	public var elements : Array<Dynamic>;
	public var texts : Array<Dynamic>;
	public var drawables : Array<Dynamic>;

	public var sb : SpriteBatch;
	public var tsb : SpriteBatch;

	public var x(default, set) : Float;
	public var y(default, set) : Float;
	public var alpha(default, set) : Float;
	public var visible(default, set) : Bool;

	public function new(sb:SpriteBatch, tsb:SpriteBatch) {
		elements = [];
		texts = [];
		drawables = [];
		this.sb = sb;
		this.tsb = tsb;
		x = 0;
		y = 0;
		alpha = 1;
		visible = true;
	}

	public static inline function createSceneGroup() : BatchGroup {
		#if heaps
		// Direct access: reflection on the Game class cannot read its static ME on HashLink (batches came out null).
		var g = Game.ME;
		var frontSb = g != null ? g.tilesFrontSb : null;
		var hugeSb = g != null ? g.textSbHuge : null;
		return new BatchGroup(frontSb, hugeSb);
		#else
		return new BatchGroup(null, null);
		#end
	}

	public function dispose():Void {
		if (elements != null) {
			for (e in elements) {
				if (e != null) e.remove();
			}
			elements = null;
		}

		if (texts != null) {
			for (e in texts) {
				if (e != null) e.dispose();
			}
			texts = null;
		}

		if (drawables != null) {
			for (e in drawables) {
				if (e != null) disposeDrawable(e);
			}
			drawables = null;
		}

		sb = null;
		tsb = null;
	}

	public function remove(?be:BatchElement, ?t:TextBatchElement, ?d:Drawable):Void {
		#if heaps
		if (be != null && t == null && d == null && Std.isOfType(be, h2d.TextBatchElement)) {
			t = cast be;
			be = null;
		}
		#end

		if (be != null && elements != null) {
			var i = elements.length - 1;
			while (i >= 0) {
				if (elements[i] == be) {
					elements[i].remove();
					elements.splice(i, 1);
				}
				i--;
			}
		}

		if (t != null && texts != null) {
			var i = texts.length - 1;
			while (i >= 0) {
				if (texts[i] == t) {
					texts[i].dispose();
					texts.splice(i, 1);
				}
				i--;
			}
		}

		if (d != null && drawables != null) {
			var i = drawables.length - 1;
			while (i >= 0) {
				if (drawables[i] == d) {
					disposeDrawable(drawables[i]);
					drawables.splice(i, 1);
				}
				i--;
			}
		}
	}

	inline function disposeDrawable(e:Dynamic):Void {
		#if heaps
		if (Std.isOfType(e, mt.deepnight.slb.HSprite)) {
			(cast e : mt.deepnight.slb.HSprite).dispose();
			return;
		}
		if (Std.isOfType(e, h2d.Object)) {
			(cast e : h2d.Object).remove();
			return;
		}
		#end
		e.dispose();
	}

	public function add(?e:Dynamic, ?t:Dynamic, ?d:Dynamic):Void {
		#if heaps
		if (e != null && t == null && d == null && Std.isOfType(e, h2d.TextBatchElement)) {
			t = e;
			e = null;
		}
		#end

		if (e != null) {
			#if heaps
			if (Std.isOfType(e, h2d.Drawable)) {
				var dr:h2d.Drawable = cast e;
				dr.x += x;
				dr.y += y;
				drawables.push(dr);
				return;
			}
			#end
			e.x += x;
			e.y += y;
			elements.push(e);
		}

		if (t != null) {
			#if heaps
			if (Std.isOfType(t, h2d.TextBatchElement)) {
				var tb:h2d.TextBatchElement = cast t;
				tb.x += x;
				tb.y += y;
				texts.push(tb);
			} else {
				t.x += x;
				t.y += y;
				texts.push(t);
			}
			#else
			t.x += x;
			t.y += y;
			texts.push(t);
			#end
		}

		if (d != null) {
			d.x += x;
			d.y += y;
			drawables.push(d);
		}
	}

	inline function setElementAlpha(e:Dynamic, v:Float):Void {
		if (e == null)
			return;
		#if heaps
		if (Std.isOfType(e, h2d.TextBatchElement)) {
			(cast e : h2d.TextBatchElement).alpha = v;
			return;
		}
		if (Std.isOfType(e, h2d.SpriteBatch.BatchElement)) {
			// h2d.SpriteBatch.BatchElement.alpha is a (get,set) property backed by
			// `alphaVal`. A dynamic write (`e.alpha = v` with e:Dynamic) compiles to
			// hl_dyn_setd and crashes on HashLink: "BatchElement does not have field alpha".
			(cast e : h2d.SpriteBatch.BatchElement).alphaVal = v;
			return;
		}
		if( Std.isOfType(e, mt.deepnight.slb.HSpriteBE) ) {
			(cast e : mt.deepnight.slb.HSpriteBE).alpha = v;
			return;
		}
		if (Std.isOfType(e, h2d.Object)) {
			(cast e : h2d.Object).alpha = v;
			return;
		}
		#end
		Reflect.setField(e, "alpha", v);
	}

	inline function setElementVisible(e:Dynamic, v:Bool):Void {
		if (e == null)
			return;
		#if heaps
		if (Std.isOfType(e, h2d.TextBatchElement)) {
			(cast e : h2d.TextBatchElement).visible = v;
			return;
		}
		if (Std.isOfType(e, h2d.SpriteBatch.BatchElement)) {
			(cast e : h2d.SpriteBatch.BatchElement).visible = v;
			return;
		}
		if( Std.isOfType(e, mt.deepnight.slb.HSpriteBE) ) {
			(cast e : mt.deepnight.slb.HSpriteBE).visible = v;
			return;
		}
		if (Std.isOfType(e, h2d.Object)) {
			(cast e : h2d.Object).visible = v;
			return;
		}
		#end
		Reflect.setField(e, "visible", v);
	}

	inline function set_alpha(v:Float):Float {
		alpha = v;
		if (drawables != null) for (e in drawables) setElementAlpha(e, v);
		if (elements != null) for (e in elements) setElementAlpha(e, v);
		if (texts != null) for (e in texts) setElementAlpha(e, v);
		return v;
	}

	inline function set_visible(v:Bool):Bool {
		visible = v;
		if (drawables != null) for (e in drawables) setElementVisible(e, v);
		if (elements != null) for (e in elements) setElementVisible(e, v);
		if (texts != null) for (e in texts) setElementVisible(e, v);
		return v;
	}

	public inline function setPos(x:Float, y:Float):Void {
		this.x = x;
		this.y = y;
	}

	inline function set_x(v:Float):Float {
		reposition(v, y);
		this.x = v;
		return v;
	}

	inline function set_y(v:Float):Float {
		reposition(x, v);
		this.y = v;
		return v;
	}

	function reposition(newX:Float, newY:Float):Void {
		if (drawables == null) return;

		var dx = newX - this.x;
		var dy = newY - this.y;
		if (dx == 0 && dy == 0) return;

		for (e in elements) {
			#if heaps
			if (Std.isOfType(e, h2d.SpriteBatch.BatchElement)) {
				var be:h2d.SpriteBatch.BatchElement = cast e;
				be.x += dx;
				be.y += dy;
			} else {
				e.x += dx;
				e.y += dy;
			}
			#else
			e.x += dx;
			e.y += dy;
			#end
		}
		for (e in texts) {
			#if heaps
			if (Std.isOfType(e, h2d.TextBatchElement)) {
				var tb:h2d.TextBatchElement = cast e;
				tb.x += dx;
				tb.y += dy;
			} else {
				e.x += dx;
				e.y += dy;
			}
			#else
			e.x += dx;
			e.y += dy;
			#end
		}
		for (e in drawables) {
			#if heaps
			if (Std.isOfType(e, h2d.Drawable)) {
				var dr:h2d.Drawable = cast e;
				dr.x += dx;
				dr.y += dy;
			} else {
				e.x += dx;
				e.y += dy;
			}
			#else
			e.x += dx;
			e.y += dy;
			#end
		}
	}
}
