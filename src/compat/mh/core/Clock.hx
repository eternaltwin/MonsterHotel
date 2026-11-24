package mh.core;

class Clock {
    var simulatedTime : Null<Float>;

    public function new(?initialTimeMs:Float) {
        simulatedTime = initialTimeMs;
    }

    public function nowMs() : Float {
        if (simulatedTime != null) {
            return simulatedTime;
        }
        return Date.now().getTime();
    }

    public function setTime(ms:Float) : Void {
        simulatedTime = ms;
    }

    public function advance(ms:Float) : Void {
        if (simulatedTime == null) {
            simulatedTime = Date.now().getTime() + ms;
        } else {
            simulatedTime += ms;
        }
    }

    public function resetToRealTime() : Void {
        simulatedTime = null;
    }

    public inline function isSimulated() : Bool {
        return simulatedTime != null;
    }
}
