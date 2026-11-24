import mt.MLib;
import mt.deepnight.Tweenie;

class Viewport {
	public var dx				: Float;
	public var dy				: Float;
	public var x				: Float;
	public var y				: Float;
	public var wid(get,null)	: Float;
	public var hei(get,null)	: Float;
	public var curZoom			: Float;
	public var userZoom			: Float;
	var forcedZoom				: Float;
	public var zoomLocked		: Bool;
	public var tw				: Tweenie;

	public var boundsClamping	: Bool = false;
	public var boundsLeft		: Float = 0.0;
	public var boundsRight		: Float = 0.0;
	public var boundsTop		: Float = 0.0;
	public var boundsBottom		: Float = 0.0;

	public var pointerInput		: Null<mh.input.PointerInput> = null;

	public function new() {
		x = y = 0;
		dx = dy = 0;
		tw = new mt.deepnight.Tweenie(Const.FPS);
		zoomLocked = false;

		forcedZoom = -1;
		userZoom = 1;
		curZoom = userZoom;
	}

	public inline function getZoom():Float return curZoom;
	public inline function getTargetZoom():Float return forcedZoom != -1 ? forcedZoom : userZoom;

	// Game.ME is read directly: Type.resolveClass + Reflect.field cannot reach static fields on HashLink,
	// which silently disabled hotel bounds, min-zoom and the camLock check (weird dezoom / sky showing).
	function get_wid():Float {
		if (Game.ME != null)
			return Game.ME.w();
		#if heaps
		var win = hxd.Window.getInstance();
		if (win != null) return win.width;
		#end
		return 1024.0;
	}

	function get_hei():Float {
		if (Game.ME != null)
			return Game.ME.h();
		#if heaps
		var win = hxd.Window.getInstance();
		if (win != null) return win.height;
		#end
		return 768.0;
	}

	public function isInSight(tx:Float, ty:Float, screenRatio:Float):Bool {
		return tx >= x - wid * screenRatio && tx < x + wid * screenRatio && ty >= y - hei * screenRatio && ty < y + hei * screenRatio;
	}

	public function focusIfNotInSight(tx:Float, ty:Float, screenRatio:Float):Void {
		if (!isInSight(tx, ty, screenRatio)) {
			var ntx = (tx - x) * 0.6 + x;
			var nty = (ty - y) * 0.6 + y;
			focus(ntx, nty);
		}
	}

	public function focus(tx:Float, ty:Float, ?d:Int = 800):Void {
		tw.create(x, tx, d, TEase);
		tw.create(y, ty, d, TEase);
	}

	public function focusAndZoom(tx:Float, ty:Float, z:Float, d:Int):Void {
		tw.create(x, tx, d, TEase);
		tw.create(y, ty, d, TEase);
		tw.create(userZoom, z, d, TEase);
	}

	public function focusRoom(r:Dynamic, ?delay:Int, ?ratio:Float = 1.0):Void {
		if (r == null) return;
		var rCenterX:Float = Reflect.hasField(r, "globalCenterX") ? r.globalCenterX : 0;
		var rCenterY:Float = Reflect.hasField(r, "globalCenterY") ? r.globalCenterY : 0;
		var tx = (rCenterX - x) * ratio + x;
		var ty = (rCenterY - y) * ratio + y;
		focus(tx, ty, delay);
	}

	public function cancelTweens():Void {
		tw.terminateWithoutCallbacks(x);
		tw.terminateWithoutCallbacks(y);
	}

	public inline function resetForcedZoom():Void forcedZoom = -1;

	public inline function forceZoomOut():Void {
		if (Game.ME != null && Game.ME.cd.has("camLock"))
			return;

		#if responsive
		var v = MLib.fmax(0.45, userZoom * 0.62);
		#else
		var v = MLib.fmax(0.45, userZoom * 0.71);
		#end
		if (userZoom > v)
			forcedZoom = v;
	}

	public inline function deltaZoom(v:Float):Void {
		userZoom = clampZoom(userZoom + v);
	}

	public inline function deltaZoomRatio(v:Float):Void {
		userZoom = clampZoom(userZoom * v);
	}

	public function setUserZoom(v:Float):Void {
		userZoom = clampZoom(v);
	}

	public function setBounds(left:Float, top:Float, right:Float, bottom:Float):Void {
		boundsClamping = true;
		boundsLeft = left;
		boundsTop = top;
		boundsRight = right;
		boundsBottom = bottom;
	}

	public function attachPointerInput(pi:mh.input.PointerInput):Void {
		this.pointerInput = pi;
		pi.onDrag = function(pointer, dX, dY) {
			cancelTweens();
			x -= dX / curZoom;
			y -= dY / curZoom;
			dx = -dX * 0.3 / curZoom;
			dy = -dY * 0.3 / curZoom;
		};
		pi.onWheel = function(delta, mouseX, mouseY) {
			cancelTweens();
			deltaZoom(delta > 0 ? 0.08 : -0.08);
		};
		pi.onPinch = function(cx, cy, ratio, deltaRatio) {
			cancelTweens();
			deltaZoomRatio(deltaRatio);
		};
	}

	public function destroy():Void {
		if (tw != null) {
			tw.destroy();
			tw = null;
		}
		pointerInput = null;
	}

	function getMaxZoom():Float {
		return Assets.SCALE == 1 ? 2.0 : 1.15;
	}

	function getMinZoom():Float {
		var h = Game.ME != null ? Game.ME.hotelRender : null;
		if (h != null) {
			var rw:Float = h.right - h.left;
			var rh:Float = h.bottom - h.top;
			var min = MLib.fmax(rw > 0 ? mt.Metrics.w() / rw : 0.1, rh > 0 ? mt.Metrics.h() / rh : 0.1);
			return (0.025 + min) / Game.ME.baseScale;
		}
		return 0.35;
	}

	function clamp():Void {
		var h = Game.ME != null ? Game.ME.hotelRender : null;
		if (h != null) {
			curZoom = clampZoom(curZoom);

			x = MLib.fclamp(x, h.left + wid * 0.5 + 30, h.right - wid * 0.5 - 30);
			y = MLib.fclamp(y, h.top - 2 * Const.ROOM_HEI + hei * 0.5, h.bottom - hei * 0.5);
		} else if (boundsClamping) {
			curZoom = clampZoom(curZoom);
			if (boundsRight > boundsLeft + wid) {
				x = MLib.fclamp(x, boundsLeft + wid * 0.5, boundsRight - wid * 0.5);
			} else {
				x = (boundsLeft + boundsRight) * 0.5;
			}
			if (boundsBottom > boundsTop + hei) {
				y = MLib.fclamp(y, boundsTop + hei * 0.5, boundsBottom - hei * 0.5);
			} else {
				y = (boundsTop + boundsBottom) * 0.5;
			}
		}
	}

	public inline function clampZoom(v:Float):Float return MLib.fclamp(v, getMinZoom(), getMaxZoom());

	public function update():Void {
		tw.update();

		x += dx;
		y += dy;
		dx *= 0.8;
		dy *= 0.8;
		if (!zoomLocked) {
			var isPinching = Game.ME != null && Game.ME.pinching;
			if (pointerInput != null && pointerInput.isPinching())
				isPinching = true;
			var spd = isPinching ? 1.0 : (forcedZoom != -1 ? 0.10 : 0.13);
			curZoom += (getTargetZoom() - curZoom) * spd;
		}
		clamp();

		if (pointerInput != null) {
			pointerInput.setViewport(x, y, wid, hei, curZoom);
		}
	}
}
