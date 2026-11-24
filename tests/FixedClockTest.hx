package tests;

import mh.core.FixedClock;

class FixedClockTest {
    static function main() {
        trace("Running FixedClockTest...");

        var clock = new FixedClock(30.0);

        // 1. One exact tick (1/30s = ~0.033333s)
        var ticks = clock.advance(1.0 / 30.0);
        if (ticks != 1) throw "Expected 1 tick, got " + ticks;

        // 2. 60 FPS simulation: 2 frames of 1/60s should produce 1 tick
        clock.reset();
        var t1 = clock.advance(1.0 / 60.0);
        if (t1 != 0) throw "Expected 0 ticks on first 60fps frame, got " + t1;
        var t2 = clock.advance(1.0 / 60.0);
        if (t2 != 1) throw "Expected 1 tick on second 60fps frame, got " + t2;

        // 3. One full second at different frame rates should produce 30 ticks
        testRate(30.0);
        testRate(60.0);
        testRate(120.0);

        trace("FixedClockTest passed successfully!");
    }

    static function testRate(fps:Float) {
        var clock = new FixedClock(30.0);
        var totalTicks = 0;
        var frames = Math.round(fps);
        var dt = 1.0 / fps;
        for (f in 0...frames) {
            totalTicks += clock.advance(dt);
        }
        if (totalTicks != 30) {
            throw "Expected 30 ticks over 1 second at " + fps + " FPS, got " + totalTicks;
        }
    }
}
