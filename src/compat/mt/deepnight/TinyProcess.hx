package mt.deepnight;

import mt.Cooldown;
import mt.Delayer;
import mt.Process;

class TinyProcess {
	var parent : Process;

	public var tw : Tweenie;
	public var cd : Cooldown;
	public var delayer : Delayer;

	public var time(default, null) : Int;
	public var paused(default, null) : Bool;
	public var destroyAsked(default, null) : Bool;

	public function new(parent:Process) {
		this.parent = parent;
		if (parent.tinyProcesses != null)
			parent.tinyProcesses.push(this);
		paused = false;
		destroyAsked = false;
		time = 0;

		var fps = parent.baseFps;
		delayer = new Delayer(fps);
		tw = new Tweenie(fps);
		cd = new Cooldown(fps);
	}

	public dynamic function onUpdate():Void {}
	public dynamic function onDestroy():Void {}

	public inline function destroy():Void {
		destroyAsked = true;
	}

	function unregister():Void {
		onDestroy();

		if (parent != null && parent.tinyProcesses != null)
			parent.tinyProcesses.remove(this);
		pause();

		if (cd != null) cd.destroy();
		if (delayer != null) delayer.destroy();
		if (tw != null) tw.destroy();
	}

	public function pause():Void {
		paused = true;
	}

	public function resume():Void {
		paused = false;
	}

	function updateInternals():Void {
		if (delayer != null) delayer.update();
		if (cd != null) cd.update();
		if (tw != null) tw.update();
	}

	public static function updateArray(arr:Array<TinyProcess>):Void {
		if (arr == null) return;
		for (p in arr) {
			if (!p.paused && !p.destroyAsked) {
				p.updateInternals();
				if (p.destroyAsked)
					continue;
				p.onUpdate();
				p.time++;
			}
		}

		var i = 0;
		while (arr != null && i < arr.length) {
			if (arr[i].destroyAsked)
				arr[i].unregister();
			else
				i++;
		}
	}
}
