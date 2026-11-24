package tests;

import mt.deepnight.Tweenie;
import mt.deepnight.Cinematic;

class DummyObj {
	public var x : Float;
	public var y : Float;
	public var alpha : Float;

	public function new() {
		x = 0;
		y = 0;
		alpha = 1.0;
	}
}

class AnimationClockTest {
	static var assertsPassed = 0;

	static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
		if (!cond) {
			var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
			Sys.println("FAIL: " + m);
			Sys.exit(1);
		}
		assertsPassed++;
	}

	static function approx(a:Float, b:Float, ?eps:Float = 0.001):Bool {
		return Math.abs(a - b) <= eps;
	}

	static function testTweenieLinearAndEasings() {
		Sys.println("Testing Tweenie linear interpolation and easings at known instants...");
		var tw = new Tweenie(30.0); // 30 fps
		var obj = new DummyObj();

		// TLinear: 0 -> 100 in 1000ms (30 frames)
		obj.x = 0;
		var t = tw.create(obj.x, 100, TLinear, 1000.0);
		assert(tw.count() == 1);
		assert(obj.x == 0);

		// Advance 15 frames (50% progress)
		tw.update(15.0);
		assert(approx(obj.x, 50.0), 'Expected 50.0 at half-time, got ${obj.x}');
		assert(!t.done);

		// Advance 15 frames (100% progress)
		var endCalled = 0;
		t.end(function() { endCalled++; });
		tw.update(15.0);
		assert(approx(obj.x, 100.0), 'Expected 100.0 at end, got ${obj.x}');
		assert(t.done);
		assert(endCalled == 1, 'onEnd must be called exactly once, got $endCalled');
		assert(tw.count() == 0, "Completed tween should be removed from tweenie");

		// TEaseOut: starts fast, ends slow. At 50% time, progress > 50%
		obj.y = 0;
		var tEase = tw.create(obj.y, 100, TEaseOut, 1000.0);
		tw.update(15.0);
		assert(obj.y > 50.0, 'EaseOut at 50% time must be > 50, got ${obj.y}');
		tw.update(15.0);
		assert(approx(obj.y, 100.0));

		// TEaseIn: starts slow, ends fast. At 50% time, progress < 50%
		obj.y = 0;
		var tEaseIn = tw.create(obj.y, 100, TEaseIn, 1000.0);
		tw.update(15.0);
		assert(obj.y < 50.0, 'EaseIn at 50% time must be < 50, got ${obj.y}');
		tw.update(15.0);
		assert(approx(obj.y, 100.0));
	}

	static function testTweenieSyntaxAndOperators() {
		Sys.println("Testing Tweenie syntax variants (from > to, delay | to, etc.)...");
		var tw = new Tweenie(30.0);
		var obj = new DummyObj();

		// from > to syntax
		obj.x = 999; // initial value should be overridden by 'from'
		tw.create(obj.x, 10 > 50, 1000.0);
		assert(obj.x == 10, 'from value should be applied immediately, got ${obj.x}');
		tw.update(30.0);
		assert(approx(obj.x, 50.0));

		// delay | to syntax: delay 500ms (15 frames), then tween in 500ms (15 frames)
		obj.x = 0;
		tw.create(obj.x, 500 | 100, 500.0);
		for (_ in 0...15) tw.update(1.0); // 15 frames of delay
		assert(obj.x == 0, 'Value must remain 0 during delay, got ${obj.x}');
		for (_ in 0...15) tw.update(1.0); // 15 frames of tween
		assert(approx(obj.x, 100.0), 'Expected 100.0 after tween completes, got ${obj.x}');

		// Pixel snapping
		obj.x = 0;
		tw.create(obj.x, 10, TLinear, 1000.0).pixel();
		tw.update(5.0); // 5/30 * 10 = 1.666... -> rounded to 2
		assert(obj.x == 2.0, 'Pixel snap should round to integer, got ${obj.x}');
		tw.update(25.0);
		assert(obj.x == 10.0);
	}

	static function testTweenieTerminationAndFrameSkips() {
		Sys.println("Testing Tweenie termination, complete and frame skips...");
		var tw = new Tweenie(30.0);
		var obj = new DummyObj();

		// terminateWithoutCallbacks
		obj.x = 0;
		var endFired = false;
		var t = tw.create(obj.x, 100, 1000.0).end(function() { endFired = true; });
		tw.update(10.0);
		assert(obj.x > 0 && obj.x < 100);
		tw.terminateWithoutCallbacks(obj.x);
		tw.update(100.0);
		assert(!endFired, "terminateWithoutCallbacks must suppress onEnd");
		assert(obj.x < 100, "terminateWithoutCallbacks should leave value at interrupt point");

		// complete
		obj.y = 0;
		var completeEndFired = false;
		tw.create(obj.y, 200, 1000.0).end(function() { completeEndFired = true; });
		tw.update(5.0);
		tw.complete(obj.y);
		assert(approx(obj.y, 200.0), 'complete should jump value to target, got ${obj.y}');
		assert(completeEndFired, "complete should trigger onEnd");

		// Frame skip (large dt)
		obj.alpha = 1.0;
		var skipEnds = 0;
		tw.create(obj.alpha, 0, 1000.0).end(function() { skipEnds++; });
		tw.update(1000.0); // 1000 frames in one tick
		assert(approx(obj.alpha, 0.0));
		assert(skipEnds == 1, 'Frame skip must call onEnd exactly once, got $skipEnds');

		// Safe destruction
		tw.create(obj.x, 50, 1000.0);
		tw.destroy();
		assert(tw.count() == 0);
		tw.update(10.0); // should not throw
	}

	static function testCinematicBasicsAndDelays() {
		Sys.println("Testing Cinematic sequencing, delays and blocks...");
		var cm = new Cinematic(30);

		var log = [];

		cm.create({
			log.push("step1");
			500; // wait 500ms (15 frames)
			log.push("step2");
			1000; // wait 1000ms (30 frames)
			log.push("step3");
		});

		// Frame 0: step1 runs immediately
		cm.update(1.0);
		assert(log.length == 1 && log[0] == "step1");

		// Advance 15 frames (500ms at 30fps): step2 runs
		cm.update(15.0);
		assert(log.length == 2 && log[1] == "step2");

		// Advance 15 frames (half of 1000ms delay): step3 not yet
		cm.update(15.0);
		assert(log.length == 2);

		// Advance 15 frames (total 30 frames): step3 runs
		cm.update(15.0);
		assert(log.length == 3 && log[2] == "step3");
		assert(cm.isEmpty(), "Cinematic queue should be empty after last step");
	}

	static function testCinematicSignalsAndSkip() {
		Sys.println("Testing Cinematic signals and skip()...");
		var cm = new Cinematic(30);

		var signalTriggered = false;
		var allDone = false;
		cm.onAllComplete = function() { allDone = true; };

		cm.create({
			end("openSesame");
			signalTriggered = true;
		});

		// Tick several frames: should be blocked on signal
		cm.update(50.0);
		assert(!signalTriggered, "Should be blocked on signal openSesame");
		assert(!allDone);

		// Dispatch signal
		cm.signal("openSesame");
		cm.update(1.0);
		assert(signalTriggered, "signal('openSesame') followed by update should trigger the next step");
		assert(allDone, "onAllComplete should fire when all cinematic queues empty");

		// Test skip()
		var s1 = false;
		var s2 = false;
		var s3 = false;
		cm.create({
			s1 = true;
			5000; // 5 seconds wait
			s2 = true;
			10000; // 10 seconds wait
			s3 = true;
		});

		cm.skip();
		assert(s1 && s2 && s3, "skip() should fast-forward through all queued steps instantly");
		assert(cm.isEmpty());

		// Safe destruction
		cm.destroy();
		assert(cm.isEmpty());
		cm.update(10.0); // should not crash
	}

	public static function main() {
		Sys.println("--- Starting AnimationClockTest ---");
		testTweenieLinearAndEasings();
		testTweenieSyntaxAndOperators();
		testTweenieTerminationAndFrameSkips();
		testCinematicBasicsAndDelays();
		testCinematicSignalsAndSkip();
		Sys.println('All tests passed successfully ($assertsPassed assertions)!');
	}
}
