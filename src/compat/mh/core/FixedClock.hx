package mh.core;

class FixedClock {
    public var targetFps(default, null) : Float;
    public var tickDuration(default, null) : Float; // in seconds (1.0 / targetFps)
    public var accumulator(default, null) : Float;
    public var maxSubSteps : Int;

    public function new(targetFps:Float = 30.0, maxSubSteps:Int = 5) {
        this.targetFps = targetFps;
        this.tickDuration = 1.0 / targetFps;
        this.maxSubSteps = maxSubSteps;
        this.accumulator = 0.0;
    }

    public function reset() {
        accumulator = 0.0;
    }

    /**
     * Advances the clock with elapsed seconds dt.
     * Returns the number of fixed ticks that should be executed.
     */
    public function advance(dt:Float) : Int {
        if (dt < 0) return 0;
        if (dt > tickDuration * maxSubSteps) {
            dt = tickDuration * maxSubSteps;
        }
        accumulator += dt;
        var ticks = 0;
        while (accumulator >= tickDuration && ticks < maxSubSteps) {
            accumulator -= tickDuration;
            ticks++;
        }
        return ticks;
    }
}
