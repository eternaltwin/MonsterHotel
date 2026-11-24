package tests;

import mh.render.BatchOrder;
import mh.render.CompatBatch;

class TestBatchElement extends CompatBatchElement {
    public var name : String;
    public function new(name:String, p:Int = 0) {
        super(null, p);
        this.name = name;
    }
}

class BatchOrderTest {
    static var passedAssertions = 0;

    static function assert(condition:Bool, msg:String) {
        if (!condition) {
            throw "Assertion failed: " + msg;
        }
        passedAssertions++;
    }

    public static function main() {
        Sys.println("Running BatchOrderTest...");

        testBatchProperties();
        testPriorityOrdering();
        testStableFifoForEqualPriorities();
        testChangePriority();
        testRemovalAndIntegrity();
        testTransformations();
        testClearAndEdgeCases();

        Sys.println('All BatchOrderTest assertions ($passedAssertions) passed successfully!');
    }

    static function testBatchProperties() {
        Sys.println(" - Testing batch defaults (hasRotationScale, hasUpdate)...");
        var batch = new CompatBatch();
        assert(batch.hasRotationScale == true, "hasRotationScale must be true by default for 2D sprites");
        assert(batch.hasUpdate == false, "hasUpdate must be false to avoid double updates with manual updateChildren");
        assert(batch.count() == 0, "Initial batch count must be 0");
        assert(@:privateAccess batch.first == null, "Initial first must be null");
        assert(@:privateAccess batch.last == null, "Initial last must be null");
    }

    static function testPriorityOrdering() {
        Sys.println(" - Testing distinct priority ordering...");
        var batch = new CompatBatch();

        // Insert elements in arbitrary priority order: 10, -5, 0, 20, -10
        var e10 = new TestBatchElement("p10", 10);
        var e_m5 = new TestBatchElement("p-5", -5);
        var e0 = new TestBatchElement("p0", 0);
        var e20 = new TestBatchElement("p20", 20);
        var e_m10 = new TestBatchElement("p-10", -10);

        batch.add(e10);
        batch.add(e_m5);
        batch.add(e0);
        batch.add(e20);
        batch.add(e_m10);

        assert(batch.count() == 5, "Count must be 5");
        assert(BatchOrder.verifyOrder(batch), "VerifyOrder must be true");

        var arr = batch.toArray();
        assert(arr.length == 5, "Array length must be 5");
        assert((cast arr[0] : TestBatchElement).name == "p-10", "First element must be p-10");
        assert((cast arr[1] : TestBatchElement).name == "p-5", "Second element must be p-5");
        assert((cast arr[2] : TestBatchElement).name == "p0", "Third element must be p0");
        assert((cast arr[3] : TestBatchElement).name == "p10", "Fourth element must be p10");
        assert((cast arr[4] : TestBatchElement).name == "p20", "Fifth element must be p20");

        assert(@:privateAccess batch.first == e_m10, "batch.first must be e_m10");
        assert(@:privateAccess batch.last == e20, "batch.last must be e20");
    }

    static function testStableFifoForEqualPriorities() {
        Sys.println(" - Testing stable FIFO order for equal priorities...");
        var batch = new CompatBatch();

        // Insert three elements at priority 0
        var a = new TestBatchElement("A", 0);
        var b = new TestBatchElement("B", 0);
        var c = new TestBatchElement("C", 0);

        batch.add(a);
        batch.add(b);
        batch.add(c);

        // Insert two at priority 5
        var d = new TestBatchElement("D", 5);
        var e = new TestBatchElement("E", 5);
        batch.add(d);
        batch.add(e);

        // Insert one at priority -2
        var f = new TestBatchElement("F", -2);
        batch.add(f);

        assert(BatchOrder.verifyOrder(batch), "BatchOrder must be verified");

        var names = [for (el in batch.toArray()) (cast el : TestBatchElement).name];
        assert(names.join(",") == "F,A,B,C,D,E", 'Expected F,A,B,C,D,E but got ${names.join(",")}');
    }

    static function testChangePriority() {
        Sys.println(" - Testing changePriority reordering...");
        var batch = new CompatBatch();

        var f = new TestBatchElement("F", -2);
        var a = new TestBatchElement("A", 0);
        var b = new TestBatchElement("B", 0);
        var c = new TestBatchElement("C", 0);
        var d = new TestBatchElement("D", 5);
        var e = new TestBatchElement("E", 5);

        batch.add(f);
        batch.add(a);
        batch.add(b);
        batch.add(c);
        batch.add(d);
        batch.add(e);

        // Move A from 0 to 10: should go to end of list
        a.changePriority(10);
        assert(BatchOrder.verifyOrder(batch), "Batch order verified after moving A to 10");
        var names = [for (el in batch.toArray()) (cast el : TestBatchElement).name];
        assert(names.join(",") == "F,B,C,D,E,A", 'Expected F,B,C,D,E,A but got ${names.join(",")}');
        assert(a.priority == 10, "A priority must be 10");

        // Move D (at priority 5) to priority 5 again: should move after E (end of group 5)
        d.changePriority(5);
        assert(BatchOrder.verifyOrder(batch), "Batch order verified after touching D at 5");
        names = [for (el in batch.toArray()) (cast el : TestBatchElement).name];
        assert(names.join(",") == "F,B,C,E,D,A", 'Expected F,B,C,E,D,A but got ${names.join(",")}');

        // Move A from 10 to -5: should become the head (first)
        a.changePriority(-5);
        assert(BatchOrder.verifyOrder(batch), "Batch order verified after moving A to -5");
        names = [for (el in batch.toArray()) (cast el : TestBatchElement).name];
        assert(names.join(",") == "A,F,B,C,E,D", 'Expected A,F,B,C,E,D but got ${names.join(",")}');
        assert(@:privateAccess batch.first == a, "batch.first must be A");
        assert(a.prev == null, "A.prev must be null");
    }

    static function testRemovalAndIntegrity() {
        Sys.println(" - Testing removal and list integrity...");
        var batch = new CompatBatch();

        var a = new TestBatchElement("A", 1);
        var b = new TestBatchElement("B", 2);
        var c = new TestBatchElement("C", 3);
        var d = new TestBatchElement("D", 4);

        batch.add(a);
        batch.add(b);
        batch.add(c);
        batch.add(d);

        // Remove head (A)
        a.remove();
        assert(batch.count() == 3, "Count must be 3 after removing A");
        assert(@:privateAccess batch.first == b, "First must now be B");
        assert(b.prev == null, "B.prev must be null");
        assert(a.batch == null, "A.batch must be null");
        assert(a.next == null && a.prev == null, "A pointers must be cleared");

        // Remove tail (D)
        d.remove();
        assert(batch.count() == 2, "Count must be 2 after removing D");
        assert(@:privateAccess batch.last == c, "Last must now be C");
        assert(c.next == null, "C.next must be null");

        // Remove middle (B)
        b.remove();
        assert(batch.count() == 1, "Count must be 1 after removing B");
        assert(@:privateAccess batch.first == c, "First must be C");
        assert(@:privateAccess batch.last == c, "Last must be C");
        assert(c.prev == null && c.next == null, "C pointers must be isolated");

        // Re-insert A with priority 5
        batch.add(a);
        a.changePriority(5);
        assert(batch.count() == 2, "Count must be 2 after re-adding A");
        assert(@:privateAccess batch.first == c, "First must still be C (pri 3)");
        assert(@:privateAccess batch.last == a, "Last must be A (pri 5)");

        // Remove C
        c.remove();
        assert(batch.count() == 1, "Count must be 1");
        assert(@:privateAccess batch.first == a, "First must be A");
        assert(@:privateAccess batch.last == a, "Last must be A");

        // Remove last remaining element (A)
        a.remove();
        assert(batch.count() == 0, "Count must be 0");
        assert(@:privateAccess batch.first == null, "First must be null");
        assert(@:privateAccess batch.last == null, "Last must be null");
    }

    static function testTransformations() {
        Sys.println(" - Testing transformations and color properties...");
        var elem = new CompatBatchElement(null, 0);

        elem.scale(3.5);
        assert(elem.scaleX == 3.5, "scaleX must be 3.5");
        assert(elem.scaleY == 3.5, "scaleY must be 3.5");

        elem.setScale(1.2);
        assert(elem.scaleX == 1.2, "scaleX must be 1.2");
        assert(elem.scaleY == 1.2, "scaleY must be 1.2");

        elem.setPos(45.5, 90.0);
        assert(elem.x == 45.5, "x must be 45.5");
        assert(elem.y == 90.0, "y must be 90.0");

        elem.skewX = 0.25;
        elem.skewY = -0.25;
        assert(elem.skewX == 0.25, "skewX must be 0.25");
        assert(elem.skewY == -0.25, "skewY must be -0.25");

        elem.alpha = 0.75;
        assert(elem.alpha == 0.75, "alpha must be 0.75");
        assert(elem.a == 0.75, "a must be 0.75");

        elem.colorize(0xFF8000, 0.9);
        assert(elem.r > 0.99, "Red channel must be ~1.0");
        assert(elem.g > 0.49 && elem.g < 0.51, "Green channel must be ~0.5");
        assert(elem.b == 0.0, "Blue channel must be 0.0");
        assert(elem.a == 0.9, "Alpha channel must be 0.9");
    }

    static function testClearAndEdgeCases() {
        Sys.println(" - Testing clear and edge cases...");
        var batch = new CompatBatch();

        for (i in 0...10) {
            batch.allocElement(null, i % 3);
        }
        assert(batch.count() == 10, "Count must be 10");
        assert(BatchOrder.verifyOrder(batch), "Order must be verified");

        batch.clear();
        assert(batch.count() == 0, "Count must be 0 after clear");
        assert(@:privateAccess batch.first == null, "First must be null");
        assert(@:privateAccess batch.last == null, "Last must be null");

        // Edge case: empty batch operations
        assert(BatchOrder.verifyOrder(batch), "Empty batch verifyOrder is true");
        assert(batch.toArray().length == 0, "Empty batch toArray is empty");
    }
}
