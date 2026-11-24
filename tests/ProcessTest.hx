package tests;

import mt.Process;
import mt.deepnight.TinyProcess;

class TestProcess extends Process {
	public var updateCount = 0;
	public var postUpdateCount = 0;
	public var resizeCount = 0;
	public var disposeCount = 0;

	public var onUpdateAction : Null<Void->Void>;

	public function new(?parent:Process, ?name:String) {
		super(parent);
		if (name != null)
			this.name = name;
	}

	override function update() {
		updateCount++;
		if (onUpdateAction != null)
			onUpdateAction();
	}

	override function postUpdate() {
		postUpdateCount++;
	}

	override function onResize() {
		resizeCount++;
	}

	override function onDispose() {
		disposeCount++;
	}
}

class ProcessTest {
	static var assertsPassed = 0;

	static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
		if (!cond) {
			var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
			Sys.println("FAIL: " + m);
			Sys.exit(1);
		}
		assertsPassed++;
	}

	static function clearRoots() {
		for (p in Process.ROOTS.copy()) {
			p.destroy();
		}
		Process.updateAll(1.0);
	}

	static function testHierarchyAndExecutionOrder() {
		Sys.println("Testing Process hierarchy and execution order...");
		clearRoots();

		var executionOrder = [];

		var root = new TestProcess(null, "root");
		var childA = new TestProcess(root, "childA");
		var childB = new TestProcess(root, "childB");
		var grandChild = new TestProcess(childA, "grandChild");

		root.onUpdateAction = function() executionOrder.push("root");
		childA.onUpdateAction = function() executionOrder.push("childA");
		childB.onUpdateAction = function() executionOrder.push("childB");
		grandChild.onUpdateAction = function() executionOrder.push("grandChild");

		assert(Process.ROOTS.length == 1);
		assert(root.children.length == 2);
		assert(childA.children.length == 1);
		assert(childB.children.length == 0);

		// Single frame update
		Process.updateAll(1.0);

		assert(root.updateCount == 1);
		assert(childA.updateCount == 1);
		assert(childB.updateCount == 1);
		assert(grandChild.updateCount == 1);

		// Order: root must update before its children, childA before grandChild
		assert(executionOrder[0] == "root");
		assert(executionOrder[1] == "childA");
		assert(executionOrder[2] == "grandChild");
		assert(executionOrder[3] == "childB");

		// Moving childB under childA
		childA.addChild(childB);
		assert(root.children.length == 1);
		assert(childA.children.length == 2);
		assert(childB.parent == childA);

		clearRoots();
	}

	static function testPause() {
		Sys.println("Testing Process pause semantics...");
		clearRoots();

		var root = new TestProcess(null, "root");
		var child = new TestProcess(root, "child");

		Process.updateAll(1.0);
		assert(root.updateCount == 1 && child.updateCount == 1);

		// Pause child only
		child.pause();
		assert(child.paused);
		assert(!root.paused);

		Process.updateAll(1.0);
		assert(root.updateCount == 2);
		assert(child.updateCount == 1, "Paused child should not update");

		// Resume child
		child.resume();
		assert(!child.paused);
		Process.updateAll(1.0);
		assert(root.updateCount == 3 && child.updateCount == 2);

		// Pause parent (should suspend child too)
		root.pause();
		assert(root.paused);
		Process.updateAll(1.0);
		assert(root.updateCount == 3, "Paused parent should not update");
		assert(child.updateCount == 2, "Child of paused parent should not update");

		root.resume();
		Process.updateAll(1.0);
		assert(root.updateCount == 4 && child.updateCount == 3);

		clearRoots();
	}

	static function testDestructionDuringUpdate() {
		Sys.println("Testing Process destruction during update...");
		clearRoots();

		var root = new TestProcess(null, "root");
		var child1 = new TestProcess(root, "child1");
		var child2 = new TestProcess(root, "child2");

		// child1 destroys itself during its update
		child1.onUpdateAction = function() {
			child1.destroy();
		};

		Process.updateAll(1.0);

		assert(root.updateCount == 1);
		assert(child1.updateCount == 1);
		assert(child2.updateCount == 1, "Sibling must still update even if child1 destroyed itself");

		// After updateAll finishes, destroyed processes are collected and disposed
		assert(child1.destroyed);
		assert(child1.disposeCount == 1, "onDispose should be called exactly once");
		assert(root.children.indexOf(child1) == -1, "Destroyed child should be removed from parent");

		// Subsequent frames
		Process.updateAll(1.0);
		assert(root.updateCount == 2);
		assert(child1.updateCount == 1, "Destroyed process should never update again");
		assert(child2.updateCount == 2);

		// Destroying root destroys remaining children
		root.destroy();
		Process.updateAll(1.0);

		assert(root.disposeCount == 1);
		assert(child2.disposeCount == 1, "Child should be disposed when parent is destroyed");
		assert(Process.ROOTS.length == 0);

		clearRoots();
	}

	static function testResizePropagation() {
		Sys.println("Testing Process resize propagation...");
		clearRoots();

		var rootA = new TestProcess(null, "rootA");
		var childA = new TestProcess(rootA, "childA");
		var rootB = new TestProcess(null, "rootB");

		Process.resizeAll();

		assert(rootA.resizeCount == 1);
		assert(childA.resizeCount == 1);
		assert(rootB.resizeCount == 1);

		// Destroyed process does not get resized
		childA.destroy();
		Process.updateAll(1.0); // flush destruction
		Process.resizeAll();

		assert(rootA.resizeCount == 2);
		assert(childA.resizeCount == 1, "Destroyed child must not receive resize");
		assert(rootB.resizeCount == 2);

		clearRoots();
	}

	static function testTinyProcess() {
		Sys.println("Testing TinyProcess attached to Process...");
		clearRoots();

		var root = new TestProcess(null, "root");
		var tiny = new TinyProcess(root);

		var tinyUpdates = 0;
		tiny.onUpdate = function() {
			tinyUpdates++;
		};

		Process.updateAll(1.0);
		assert(tinyUpdates == 1);
		assert(tiny.time == 1);

		// Pause tiny
		tiny.pause();
		Process.updateAll(1.0);
		assert(tinyUpdates == 1, "Paused tinyProcess should not update");

		tiny.resume();
		Process.updateAll(1.0);
		assert(tinyUpdates == 2);

		// Destroy tiny
		var tinyDisposed = false;
		tiny.onDestroy = function() {
			tinyDisposed = true;
		};
		tiny.destroy();
		Process.updateAll(1.0);

		assert(tinyDisposed);
		assert(root.tinyProcesses.indexOf(tiny) == -1);

		clearRoots();
	}

	public static function main() {
		Sys.println("--- Starting ProcessTest ---");
		testHierarchyAndExecutionOrder();
		testPause();
		testDestructionDuringUpdate();
		testResizePropagation();
		testTinyProcess();
		Sys.println('All tests passed successfully ($assertsPassed assertions)!');
	}
}
