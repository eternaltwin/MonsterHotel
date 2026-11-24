package tests;

import mt.MLib;
import mt.Rand;

class MathRandomTest {
    static var assertsPassed = 0;

    static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
        if (!cond) {
            var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
            Sys.println("FAIL: " + m);
            Sys.exit(1);
        }
        assertsPassed++;
    }

    static function assertFloat(actual:Float, expected:Float, ?eps:Float = 1e-6, ?msg:String, ?pos:haxe.PosInfos) {
        var diff = Math.abs(actual - expected);
        if (diff > eps) {
            var m = (msg != null ? msg : 'Expected $expected but got $actual (diff=$diff)') + " at " + pos.fileName + ":" + pos.lineNumber;
            Sys.println("FAIL: " + m);
            Sys.exit(1);
        }
        assertsPassed++;
    }

    static function testMLib() {
        Sys.println("Testing MLib...");

        // Constants
        assertFloat(MLib.PI, 3.141592653589793);
        assertFloat(MLib.PIHALF, 1.5707963267948966);

        // min / max integers
        assert(MLib.min(5, 10) == 5);
        assert(MLib.min(10, 5) == 5);
        assert(MLib.min(-5, -10) == -10);
        assert(MLib.min(-5, 5) == -5);
        assert(MLib.min(0, 0) == 0);

        assert(MLib.max(5, 10) == 10);
        assert(MLib.max(10, 5) == 10);
        assert(MLib.max(-5, -10) == -5);
        assert(MLib.max(-5, 5) == 5);
        assert(MLib.max(0, 0) == 0);

        // fmin / fmax floats
        assertFloat(MLib.fmin(1.5, 2.5), 1.5);
        assertFloat(MLib.fmin(-1.5, -2.5), -2.5);
        assertFloat(MLib.fmax(1.5, 2.5), 2.5);
        assertFloat(MLib.fmax(-1.5, -2.5), -1.5);

        // round
        assert(MLib.round(1.2) == 1);
        assert(MLib.round(1.7) == 2);
        assert(MLib.round(1.5) == 2);
        assert(MLib.round(-1.2) == -1);
        assert(MLib.round(-1.7) == -2);
        assert(MLib.round(0.0) == 0);

        // floor
        assert(MLib.floor(1.9) == 1);
        assert(MLib.floor(1.0) == 1);
        assert(MLib.floor(0.1) == 0);
        assert(MLib.floor(-1.1) == -2);
        assert(MLib.floor(-1.9) == -2);
        assert(MLib.floor(-1.0) == -1);

        // ceil
        assert(MLib.ceil(1.1) == 2);
        assert(MLib.ceil(1.0) == 1);
        assert(MLib.ceil(0.1) == 1);
        assert(MLib.ceil(-1.1) == -1);
        assert(MLib.ceil(-1.9) == -1);
        assert(MLib.ceil(-1.0) == -1);

        // abs
        assert(MLib.iabs(5) == 5);
        assert(MLib.iabs(-5) == 5);
        assert(MLib.iabs(0) == 0);
        assertFloat(MLib.fabs(5.5), 5.5);
        assertFloat(MLib.fabs(-5.5), 5.5);
        assertFloat(MLib.abs(-3.14), 3.14);

        // clamp
        assert(MLib.clamp(5, 0, 10) == 5);
        assert(MLib.clamp(-5, 0, 10) == 0);
        assert(MLib.clamp(15, 0, 10) == 10);
        assert(MLib.clamp(0, 0, 10) == 0);
        assert(MLib.clamp(10, 0, 10) == 10);

        assertFloat(MLib.fclamp(0.5, 0.0, 1.0), 0.5);
        assertFloat(MLib.fclamp(-0.5, 0.0, 1.0), 0.0);
        assertFloat(MLib.fclamp(1.5, 0.0, 1.0), 1.0);

        // sign
        assert(MLib.sign(10.5) == 1);
        assert(MLib.sign(-10.5) == -1);
        assert(MLib.sign(0.0) == 0);
        assert(MLib.isign(10) == 1);
        assert(MLib.isign(-10) == -1);
        assert(MLib.isign(0) == 0);

        // dist and distSqr
        assertFloat(MLib.dist(0, 0, 3, 4), 5.0);
        assertFloat(MLib.dist(1, 1, 4, 5), 5.0);
        assertFloat(MLib.distSqr(0, 0, 3, 4), 25.0);

        // inRange
        assert(MLib.inRange(5.0, 0.0, 10.0));
        assert(!MLib.inRange(-0.1, 0.0, 10.0));
        assert(!MLib.inRange(10.1, 0.0, 10.0));

        // wrap
        assert(MLib.wrap(2, 0, 4) == 2);
        assert(MLib.wrap(5, 0, 4) == 0);
        assert(MLib.wrap(6, 0, 4) == 1);
        assert(MLib.wrap(-1, 0, 4) == 4);
        assert(MLib.wrap(-2, 0, 4) == 3);
    }

    static function testRand() {
        Sys.println("Testing Rand...");

        // Determinism and repeatability
        var r1 = new Rand(12345);
        var r2 = new Rand(12345);

        for (i in 0...100) {
            var v1 = r1.random(100);
            var v2 = r2.random(100);
            assert(v1 == v2, 'Repeatability failure at step $i: $v1 != $v2');
            assert(v1 >= 0 && v1 < 100, 'random out of bounds: $v1');
        }

        // Clone
        var r3 = new Rand(999);
        for (i in 0...20) r3.random(50);
        var r4 = r3.clone();
        for (i in 0...50) {
            assert(r3.random(1000) == r4.random(1000), "Clone sequence mismatch");
        }

        // Negative seeds
        var rNeg = new Rand(-500);
        var rPos = new Rand(500);
        assert(rNeg.random(1000) == rPos.random(1000), "Negative seed should match abs value");

        // Boundary random(0)
        var r0 = new Rand(42);
        assert(r0.random(0) == 0, "random(0) should be 0");

        // range [min, max]
        var rRange = new Rand(777);
        for (i in 0...200) {
            var f = rRange.range(2.5, 8.5);
            assert(f >= 2.5 && f <= 8.5, 'range out of bounds: $f');

            var signedF = rRange.range(2.5, 8.5, true);
            assert((signedF >= 2.5 && signedF <= 8.5) || (signedF >= -8.5 && signedF <= -2.5), 'signed range error: $signedF');
        }

        // irange [min, max]
        for (i in 0...200) {
            var n = rRange.irange(3, 7);
            assert(n >= 3 && n <= 7, 'irange out of bounds: $n');
        }

        // sign()
        var sawPos = false;
        var sawNeg = false;
        for (i in 0...100) {
            var s = rRange.sign();
            assert(s == 1 || s == -1, 'sign invalid: $s');
            if (s == 1) sawPos = true;
            if (s == -1) sawNeg = true;
        }
        assert(sawPos && sawNeg, "sign should produce both -1 and 1");

        // 32-bit overflow check (Parker-Miller-Carta LCG with float precision)
        // With seed near 0x3FFFFFFF, multiplying by 16807 exceeds 2^31-1.
        // If Float is used, it wraps correctly via modulo 2147483647 without integer overflow.
        var rOverflow = new Rand(1073741823); // 0x3FFFFFFF
        for (i in 0...5000) {
            var val = rOverflow.random(1000);
            assert(val >= 0 && val < 1000, '32-bit overflow corruption: $val at iteration $i');
        }

        // addSeed test
        var rSeed = new Rand(100);
        rSeed.addSeed(50);
        var val1 = rSeed.random(1000);
        assert(val1 >= 0 && val1 < 1000);

        // initSeed test
        var rInit1 = new Rand(0);
        rInit1.initSeed(4242);
        var rInit2 = new Rand(0);
        rInit2.initSeed(4242);
        for (i in 0...50) {
            assert(rInit1.random(500) == rInit2.random(500), "initSeed repeatability mismatch");
        }
    }

    public static function main() {
        Sys.println("--- Starting MathRandomTest ---");
        testMLib();
        testRand();
        Sys.println('All tests passed successfully ($assertsPassed assertions)!');
    }
}
