package mt;

private class Task {
	public var t : Float;
	public var id : Null<String>;
	public var cb : Null<Void->Void>;

	public inline function new(id:Null<String>, t:Float, cb:Void->Void) {
		this.t = t;
		this.cb = cb;
		this.id = id;
	}

	public inline function toString() return t + " " + (id != null ? id : "") + " " + cb;
}

class Delayer {
	var delays : Null<Array<Task>>;
	var now : Float;
	var fps : Float;

	public function new(?fps:Float = 30.0) {
		now = 0;
		this.fps = fps;
		delays = new Array();
	}

	public function toString():String {
		if (delays == null) return "Delayer(destroyed)";
		return "Delayer(now=" + now + ",timers=" + delays.map(function(d) return d.t).join(",") + ")";
	}

	public inline function isDestroyed():Bool return delays == null;

	public function destroy() {
		delays = null;
	}

	public function skip() {
		if (delays == null) return;
		var limit = delays.length + 100;
		while( delays != null && delays.length > 0 && limit-- > 0 ) {
			var d = delays.shift();
			if (d.cb != null) {
				var cb = d.cb;
				d.cb = null;
				cb();
			}
		}
	}

	public function cancelEverything() {
		if (delays != null)
			delays = [];
	}

	public function hasId(id:String):Bool {
		if (delays == null) return false;
		for(e in delays)
			if( e.id == id )
				return true;
		return false;
	}

	public function cancelById(id:String) {
		if (delays == null) return;
		var i = 0;
		while( i < delays.length ) {
			if( delays[i].id == id )
				delays.splice(i, 1);
			else
				i++;
		}
	}

	public function runImmediatly(id:String) {
		if (delays == null) return;
		var i = 0;
		while( delays != null && i < delays.length ) {
			if( delays[i].id == id ) {
				var cb = delays[i].cb;
				delays.splice(i, 1);
				if (cb != null) cb();
			}
			else
				i++;
		}
	}

	inline function cmp(a:Task, b:Task):Int {
		return if ( a.t < b.t ) -1
			else if ( a.t > b.t ) 1
			else 0;
	}

	public function add(?idOrCb:Dynamic, ?cbOrMs:Dynamic, ?ms:Float):Void {
		var id:Null<String> = null;
		var cb:Void->Void = null;
		var delayMs:Float = 0;

		if (Reflect.isFunction(idOrCb)) {
			cb = idOrCb;
			if (cbOrMs != null)
				delayMs = cbOrMs;
		} else {
			id = idOrCb;
			cb = cbOrMs;
			if (ms != null)
				delayMs = ms;
		}

		addMs(id, cb, delayMs);
	}

	public function addMs(?id:String, cb:Void->Void, ms:Float) {
		if (delays == null) return;
		delays.push( new Task( id, now + ms / 1000.0 * fps, cb) );
		haxe.ds.ArraySort.sort(delays, cmp);
	}

	public function addS(?id:String, cb:Void->Void, sec:Float) {
		if (delays == null) return;
		delays.push( new Task( id, now + sec * fps, cb) );
		haxe.ds.ArraySort.sort(delays, cmp);
	}

	public function addF(?id:String, cb:Void->Void, frames:Float) {
		if (delays == null) return;
		delays.push( new Task( id, now + frames, cb ) );
		haxe.ds.ArraySort.sort(delays, cmp);
	}

	public inline function addFrameBased(?id:String, cb:Void->Void, frames:Float) {
		addF(id, cb, frames);
	}

	public function update(?dt:Float = 1.0) {
		if (delays == null) return;
		while( delays != null && delays.length > 0 && delays[0].t <= now ) {
			var d = delays.shift();
			if (d.cb != null) {
				var cb = d.cb;
				d.cb = null;
				cb();
			}
		}
		now += dt;
	}
}
