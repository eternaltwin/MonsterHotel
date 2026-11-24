package tests;

import mt.Cooldown;
import mt.Delayer;

class SchedulingTest {
	static var assertsPassed = 0;

	static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
		if (!cond) {
			var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
			Sys.println("FAIL: " + m);
			Sys.exit(1);
		}
		assertsPassed++;
	}

	static function testCooldownBasics() {
		Sys.println("Testing Cooldown basics...");
		var cd = new Cooldown(30.0); // 30 fps
		assert(!cd.has("dash"));
		assert(cd.get("dash") == 0);

		// set 30 frames = 1.0s = 1000ms
		cd.set("dash", 30);
		assert(cd.has("dash"));
		assert(cd.getF("dash") == 30);
		assert(cd.getS("dash") == 1.0);
		assert(cd.getMs("dash") == 1000.0);
		assert(cd.getRatio("dash") == 1.0);

		// Update 15 frames
		cd.update(15.0);
		assert(cd.has("dash"));
		assert(cd.getF("dash") == 15);
		assert(cd.getS("dash") == 0.5);
		assert(cd.getRatio("dash") == 0.5);

		// Update 15 frames -> 0
		var completed = false;
		cd.onComplete("dash", function() { completed = true; });
		cd.update(15.0);
		assert(!cd.has("dash"));
		assert(cd.getF("dash") == 0);
		assert(completed, "onComplete should fire on expiry");

		// hasSet
		assert(!cd.hasSet("shield", 10), "First call should set and return false");
		assert(cd.hasSet("shield", 10), "Second call should see it and return true");
		assert(cd.getF("shield") == 10);

		// allowLower
		cd.set("shield", 20, false); // higher allowed
		assert(cd.getF("shield") == 20);
		cd.set("shield", 5, false); // lower refused
		assert(cd.getF("shield") == 20);
		cd.set("shield", 5, true); // lower allowed
		assert(cd.getF("shield") == 5);

		// unset & unsetAll
		cd.set("group_a", 10);
		cd.set("group_b", 10);
		cd.set("other", 10);
		cd.unset("other");
		assert(!cd.has("other"));
		cd.unsetAll("group_");
		assert(!cd.has("group_a"));
		assert(!cd.has("group_b"));

		// Destroy
		cd.set("jump", 10);
		cd.destroy();
		assert(cd.isDestroyed());
		assert(!cd.has("jump"));
		cd.update(1.0); // should not crash
	}

	static function testCooldownDestructionInCallback() {
		Sys.println("Testing Cooldown destruction in callback...");
		var cd = new Cooldown(30.0);
		cd.set("k1", 1, true, function() {
			cd.destroy();
		});
		cd.set("k2", 1, true, function() {
			assert(false, "k2 should not fire if destroyed");
		});

		cd.update(1.0);
		assert(cd.isDestroyed());
	}

	static function testDelayerBasics() {
		Sys.println("Testing Delayer basics...");
		var d = new Delayer(30.0); // 30 fps

		var firedA = false;
		var firedB = false;
		var firedC = false;

		// 30 frames at 30fps = 1.0s = 1000ms
		d.addF(function() { firedA = true; }, 10);
		d.addS("timerB", function() { firedB = true; }, 1.0); // 30 frames
		d.addMs("timerC", function() { firedC = true; }, 2000.0); // 60 frames

		assert(d.hasId("timerB"));
		assert(d.hasId("timerC"));
		assert(!d.hasId("unknown"));

		// Tick 5 frames
		d.update(5.0);
		assert(!firedA && !firedB && !firedC);

		// Tick 5 frames (total 10 frames elapsed)
		d.update(5.0);
		assert(!firedA, "firedA should fire at start of frame 11 after 10 full frames have elapsed");

		// Next frame (start of frame 11) -> firedA fires
		d.update(1.0);
		assert(firedA, "firedA should trigger after 10 frames");
		assert(!firedB && !firedC);

		// Tick 19 frames (total 30 frames elapsed)
		d.update(19.0);
		assert(!firedB);

		// Start of frame 31 -> firedB fires
		d.update(1.0);
		assert(firedB, "firedB should trigger after 30 frames");
		assert(!firedC);

		// Cancel C
		d.cancelById("timerC");
		assert(!d.hasId("timerC"));
		d.update(100.0);
		assert(!firedC, "Cancelled timerC must never fire");
	}

	static function testDelayerOverloads() {
		Sys.println("Testing Delayer add() overloads...");
		var d = new Delayer(30.0);

		var r1 = false;
		var r2 = false;
		var r3 = false;
		var r4 = false;

		// 1. add(cb) -> delay 0 ms
		d.add(function() { r1 = true; });
		// 2. add(cb, 500) -> 500 ms (15 frames)
		d.add(function() { r2 = true; }, 500.0);
		// 3. add(id, cb) -> delay 0 ms
		d.add("task3", function() { r3 = true; });
		// 4. add(id, cb, 1000) -> 1000 ms (30 frames)
		d.add("task4", function() { r4 = true; }, 1000.0);

		assert(d.hasId("task3"));
		assert(d.hasId("task4"));

		// Frame 0 update
		d.update(1.0);
		assert(r1, "0ms delay without id fires immediately");
		assert(r3, "0ms delay with id fires immediately");
		assert(!r2 && !r4);

		// Advance 14 frames (total 15 frames elapsed)
		d.update(14.0);
		assert(!r2);
		d.update(1.0);
		assert(r2, "500ms delay fires at 15 frames");
		assert(!r4);

		// Advance 14 frames (total 30 frames elapsed)
		d.update(14.0);
		assert(!r4);
		d.update(1.0);
		assert(r4, "1000ms delay fires at 30 frames");
	}

	static function testDelayerChainingAndDestruction() {
		Sys.println("Testing Delayer chaining, runImmediatly, skip and safe destruction...");
		var d = new Delayer(30.0);

		// Chaining: callback adding a new delay
		var step1 = false;
		var step2 = false;
		d.addF(function() {
			step1 = true;
			d.addF(function() {
				step2 = true;
			}, 10);
		}, 5);

		d.update(5.0);
		d.update(1.0);
		assert(step1, "Step 1 should fire");
		assert(!step2, "Step 2 should be scheduled for later, not current tick");

		d.update(10.0);
		d.update(1.0);
		assert(step2, "Step 2 should fire in subsequent tick");

		// runImmediatly
		var imm = false;
		d.addF("immTask", function() { imm = true; }, 100);
		assert(d.hasId("immTask"));
		d.runImmediatly("immTask");
		assert(imm, "runImmediatly should trigger callback synchronously");
		assert(!d.hasId("immTask"), "runImmediatly should remove task");

		// skip
		var s1 = false;
		var s2 = false;
		d.addF(function() { s1 = true; }, 50);
		d.addF(function() { s2 = true; }, 100);
		d.skip();
		assert(s1 && s2, "skip should execute all pending delays");

		// cancelEverything
		var never = false;
		d.addF(function() { never = true; }, 10);
		d.cancelEverything();
		d.update(20.0);
		assert(!never, "cancelEverything should clear all pending delays");

		// Safe destruction inside callback
		var destroyedCallbackFired = false;
		d.addF(function() {
			destroyedCallbackFired = true;
			d.destroy();
		}, 5);
		d.addF(function() {
			assert(false, "Should not execute after destroy");
		}, 5);

		d.update(5.0);
		d.update(1.0);
		assert(destroyedCallbackFired);
		assert(d.isDestroyed());
		d.update(10.0); // should not throw
	}

	public static function main() {
		Sys.println("--- Starting SchedulingTest ---");
		testCooldownBasics();
		testCooldownDestructionInCallback();
		testDelayerBasics();
		testDelayerOverloads();
		testDelayerChainingAndDestruction();
		Sys.println('All tests passed successfully ($assertsPassed assertions)!');
	}
}
