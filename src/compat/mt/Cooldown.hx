package mt;

private class CdInst {
	public var k : String;
	public var frames : Float;
	public var initial : Float;
	public var cb : Null<Void -> Void>;

	public function new(k:String, f:Float) {
		this.k = k;
		this.frames = f;
		this.initial = f;
	}
}

class Cooldown {
	public var cdList : Null<Array<CdInst>>;
	var fastCheck : Null<Map<String, Bool>>;
	var baseFps : Float;

	public function new(?fps:Float = 30.0) {
		reset();
		baseFps = fps;
	}

	public function destroy() {
		cdList = null;
		fastCheck = null;
	}

	public inline function isDestroyed():Bool {
		return cdList == null;
	}

	public inline function reset() {
		cdList = new Array();
		fastCheck = new Map();
	}

	public inline function get(k:String) : Float return getF(k);
	public inline function getS(k:String) : Float return getF(k) / baseFps;
	public inline function getMs(k:String) : Float return getS(k) * 1000.0;

	public inline function getF(k:String) : Float {
		var cd = getCdObject(k);
		return cd == null ? 0 : cd.frames;
	}

	public inline function getInitialValueF(k:String) : Float {
		var cd = getCdObject(k);
		return cd == null ? 0 : cd.initial;
	}

	public function getRatio(k:String) : Float { // 1->0
		var max = getInitialValueF(k);
		return max <= 0 ? 0 : getF(k) / max;
	}

	public inline function onComplete(k:String, onceCB:Void->Void) {
		var cd = getCdObject(k);
		if( cd == null )
			throw "cannot bind onComplete(" + k + "): cooldown " + k + " isn't running";
		cd.cb = onceCB;
	}

	function getCdObject(k:String) : Null<CdInst> {
		if (cdList == null) return null;
		for (cd in cdList)
			if( cd.k == k )
				return cd;
		return null;
	}

	inline function msToFrames(ms:Float):Float return ms / (1000.0 / baseFps);
	inline function secToFrames(s:Float):Float return msToFrames(s * 1000.0);

	public inline function set(k:String, frames:Float, ?allowLower:Bool = true, ?onComplete:Void->Void) {
		setF(k, frames, allowLower, onComplete);
	}

	public inline function setMs(k:String, milliSeconds:Float, ?allowLower:Bool = true, ?onComplete:Void->Void) {
		setF(k, msToFrames(milliSeconds), allowLower, onComplete);
	}

	public inline function setS(k:String, seconds:Float, ?allowLower:Bool = true, ?onComplete:Void->Void) {
		setF(k, secToFrames(seconds), allowLower, onComplete);
	}

	public inline function setF(k:String, frames:Float, ?allowLower:Bool = true, ?onComplete:Void->Void) {
		if (cdList == null) return;
		frames = Std.int(frames * 1000) / 1000;
		var cur = getCdObject(k);
		if( cur != null && frames < cur.frames && !allowLower )
			return;

		if ( frames <= 0 ) {
			if( cur != null )
				unsetObject(cur);
		}
		else {
			fastCheck.set(k, true);
			if( cur != null ) {
				cur.frames = frames;
				cur.initial = frames;
			}
			else
				cdList.push( new CdInst(k, frames) );
		}

		if( onComplete != null ) {
			if( frames <= 0 )
				onComplete();
			else
				this.onComplete(k, onComplete);
		}
	}

	public inline function unset(k:String) {
		if (cdList == null) return;
		for (cd in cdList) {
			if ( cd.k == k ) {
				unsetObject(cd);
				break;
			}
		}
	}

	inline function unsetObject(cd:CdInst) {
		if (cdList != null)
			cdList.remove(cd);
		cd.frames = 0;
		cd.cb = null;
		if (fastCheck != null)
			fastCheck.set(cd.k, false);
	}

	public inline function unsetAll(search:String) {
		if (cdList == null) return;
		var toRemove = [];
		for ( cd in cdList ) {
			if( cd.k.indexOf(search) >= 0 )
				toRemove.push(cd);
		}
		for (cd in toRemove)
			unsetObject(cd);
	}

	public inline function has(k:String):Bool {
		return fastCheck != null && fastCheck.get(k) == true;
	}

	public inline function hasSet(k:String, frames:Float):Bool {
		return hasSetF(k, frames);
	}

	public inline function hasSetF(k:String, frames:Float):Bool {
		if ( has(k) )
			return true;
		else {
			setF(k, frames);
			return false;
		}
	}

	public inline function hasSetS(k:String, seconds:Float):Bool return hasSetF(k, secToFrames(seconds));
	public inline function hasSetMs(k:String, ms:Float):Bool return hasSetF(k, msToFrames(ms));

	public function update(?dt:Float = 1.0) {
		if (cdList == null) return;
		var i = 0;
		while( cdList != null && i < cdList.length ) {
			var cd = cdList[i];
			cd.frames = Std.int( (cd.frames - dt) * 1000 ) / 1000;
			if ( cd.frames <= 0 ) {
				var cb = cd.cb;
				unsetObject(cd);
				if( cb != null ) cb();
			}
			else
				i++;
		}
	}
}
