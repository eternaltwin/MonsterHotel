package mt;

import mt.deepnight.TinyProcess;
import mt.deepnight.Tweenie;

#if heaps
typedef CompatLayers = h2d.Layers;
#end

class Process {
	static var UNIQ_ID = 0;
	public static var ROOTS : Array<Process> = [];

	public var rendering(default, null) : Bool;
	public var uniqId : Int;
	public var ftime(default, null) : Float;
	public var itime(get, never) : Int;
	public var paused(default, null) : Bool;
	public var destroyed(default, null) : Bool;
	public var speedMod : Float;
	public var parent(default, null) : Null<Process>;
	public var dt : Float;

	public var name : String;
	public var children : Array<Process>;
	public var tinyProcesses : Array<TinyProcess>;

	// Tools
	public var delayer : Delayer;
	public var cd : Cooldown;
	public var tw : Tweenie;

	// Base FPS
	public var baseFps(get, never) : Float;

	// Graphic context
	#if heaps
	public var root : Null<h2d.Layers>;
	public var engine(get, never) : h3d.Engine;
	#else
	public var root : Null<Dynamic>;
	#end

	public function new(?parent:Process) {
		initProcess();

		if (parent == null) {
			ROOTS.push(this);
		} else {
			parent.addChild(this);
		}
	}

	function initProcess() {
		name = "process";
		uniqId = UNIQ_ID++;
		children = [];
		tinyProcesses = [];
		destroyed = false;
		paused = false;
		ftime = 0;
		dt = 1;
		speedMod = 1.0;

		var fps = getDefaultFrameRate();
		delayer = new Delayer(fps);
		cd = new Cooldown(fps);
		tw = new Tweenie(fps);
	}

	public function init():Void {}

	// -----------------------------------------------------------------------
	// Graphic context (optional)
	// -----------------------------------------------------------------------

	#if heaps
	public function createRoot(?ctx:h2d.Sprite) {
		if (root != null)
			throw this + ": root already created!";

		if (ctx == null) {
			if (parent == null || parent.root == null)
				throw this + ": context required";
			ctx = parent.root;
		}

		root = new h2d.Layers(ctx);
	}

	public function createRootInLayers(ctx:h2d.Layers, plan:Int) {
		if (root != null)
			throw this + ": root already exists";
		root = new h2d.Layers();
		ctx.add(root, plan);
	}
	#else
	public function createRoot(?ctx:Dynamic) {
		if (root != null)
			throw this + ": root already created!";
		root = {ctx: ctx};
	}
	#end

	// -----------------------------------------------------------------------
	// Overridable functions
	// -----------------------------------------------------------------------

	public function update():Void {}
	public function postUpdate():Void {}
	public function onResize():Void {}
	public function onDispose():Void {}

	public dynamic function onUpdateCb():Void {}
	public dynamic function onDisposeCb():Void {}

	// -----------------------------------------------------------------------
	// Properties & helpers
	// -----------------------------------------------------------------------

	public function toString():String return name + ":" + uniqId;
	inline function get_itime():Int return Std.int(ftime);
	inline function get_baseFps():Float return getDefaultFrameRate();

	#if heaps
	inline function get_engine():h3d.Engine return h3d.Engine.getCurrent();
	#end

	public inline function alpha(c:Int, ?a:Float = 1.0):Int {
		return (Std.int(a * 255) << 24) | (c & 0xFFFFFF);
	}

	inline function rnd(min:Float, max:Float, ?sign:Bool):Float return mt.deepnight.Lib.rnd(min, max, sign);
	inline function irnd(min:Int, max:Int, ?sign:Bool):Int return mt.deepnight.Lib.irnd(min, max, sign);
	inline function rndSign():Int return Std.random(2) * 2 - 1;

	public function secToFrames(v:Float):Float return v * getDefaultFrameRate();
	public function framesToSec(v:Float):Float return v / getDefaultFrameRate();
	public inline function msToFrames(v:Float):Float return (v / 1000.0) * getDefaultFrameRate();
	public inline function framesToMs(v:Float):Float return 1000.0 * v / getDefaultFrameRate();

	public function getDefaultFrameRate():Float {
		// Process ticks are supplied by Boot's fixed 30 Hz clock, not the display refresh rate.
		return 30.0;
	}

	public function w():Int return Metrics.w();
	public function h():Int return Metrics.h();
	public inline function wcm():Float return Metrics.wcm();
	public inline function hcm():Float return Metrics.hcm();

	public function pause():Void { paused = true; }
	public function resume():Void { paused = false; }
	public inline function togglePause():Void { paused ? resume() : pause(); }
	public inline function destroy():Void { destroyed = true; }

	/** Dispose before constructing a replacement that shares the client's static registries. */
	public function dispose():Void {
		if (children == null) return;
		destroyed = true;
		_dispose(this);
	}

	public function addChild(p:Process):Void {
		if (p.parent == null)
			ROOTS.remove(p);
		else if (p.parent != null)
			p.parent.children.remove(p);

		p.parent = this;
		children.push(p);
	}

	public function removeChild(p:Process):Void {
		if (p.parent != this)
			throw "invalid parent access";
		p.parent = null;
		children.remove(p);
	}

	public function createChildProcess(?onUpdate:Process->Void, ?arg2:Dynamic, ?arg3:Dynamic):Process {
		var onDispose:Process->Void = null;
		var runUpdateImmediately:Bool = false;
		if (Std.isOfType(arg2, Bool)) {
			runUpdateImmediately = arg2;
			if (Reflect.isFunction(arg3)) onDispose = arg3;
		} else {
			if (Reflect.isFunction(arg2)) onDispose = arg2;
			if (Std.isOfType(arg3, Bool)) runUpdateImmediately = arg3;
		}

		var p = new Process(this);
		p.name = "childProcess";
		if (onUpdate != null)
			p.onUpdateCb = function() { onUpdate(p); };

		if (onDispose != null)
			p.onDisposeCb = function() { onDispose(p); };

		if (runUpdateImmediately)
			_update(p, 1.0);

		return p;
	}

	public function killAllChildrenProcesses():Void {
		if (children != null) {
			for (p in children)
				p.destroy();
		}
	}

	// -----------------------------------------------------------------------
	// Static API
	// -----------------------------------------------------------------------

	public static function updateAll(?dt:Float = 1.0, ?rendering:Bool = true):Void {
		var rootsCopy = ROOTS.copy();
		for (p in rootsCopy)
			_update(p, dt, rendering);

		var postCopy = ROOTS.copy();
		for (p in postCopy)
			_postUpdate(p);

		_checkDestroyeds(ROOTS);
	}

	public static function resizeAll():Void {
		var rootsCopy = ROOTS.copy();
		for (p in rootsCopy)
			_resize(p);
	}

	static function _resize(p:Process):Void {
		if (!p.destroyed) {
			p.onResize();
			if (p.children != null) {
				var chCopy = p.children.copy();
				for (c in chCopy)
					_resize(c);
			}
		}
	}

	static function _update(p:Process, dt:Float, ?rendering:Bool = true):Void {
		if (p.paused || p.destroyed)
			return;

		dt *= p.speedMod;
		p.rendering = rendering;
		p.dt = dt;
		p.ftime += dt;

		if (p.delayer != null) p.delayer.update(dt);
		if (p.cd != null) p.cd.update(dt);
		if (p.tw != null) p.tw.update(dt);
		if (p.tinyProcesses != null) TinyProcess.updateArray(p.tinyProcesses);

		if (!p.paused && !p.destroyed) {
			p.update();
			if (p.onUpdateCb != null)
				p.onUpdateCb();
		}

		if (!p.paused && !p.destroyed && p.children != null) {
			var chCopy = p.children.copy();
			for (c in chCopy)
				_update(c, dt, rendering);
		}
	}

	static function _postUpdate(p:Process):Void {
		if (p.paused || p.destroyed)
			return;

		p.postUpdate();

		if (!p.destroyed && p.children != null) {
			var chCopy = p.children.copy();
			for (c in chCopy)
				_postUpdate(c);
		}
	}

	static function _checkDestroyeds(plist:Array<Process>):Void {
		var i = 0;
		while (plist != null && i < plist.length) {
			var p = plist[i];
			if (p.destroyed) {
				_dispose(p);
			} else {
				if (p.children != null)
					_checkDestroyeds(p.children);
				i++;
			}
		}
	}

	static function _dispose(p:Process):Void {
		// Children
		if (p.children != null) {
			for (c in p.children)
				c.destroy();
			_checkDestroyeds(p.children);
		}

		// Tools
		if (p.delayer != null) p.delayer.destroy();
		if (p.cd != null) p.cd.destroy();
		if (p.tw != null) p.tw.destroy();

		// Unregister from lists
		if (p.parent != null) {
			p.parent.children.remove(p);
		} else {
			ROOTS.remove(p);
		}

		// Graphic context
		#if heaps
		if (p.root != null)
			p.root.remove();
		#end

		// Callbacks
		p.onDispose();
		if (p.onDisposeCb != null)
			p.onDisposeCb();

		// Clean up
		p.parent = null;
		p.children = null;
		p.tinyProcesses = null;
		p.delayer = null;
		p.cd = null;
		p.tw = null;
		p.root = null;
	}
}
