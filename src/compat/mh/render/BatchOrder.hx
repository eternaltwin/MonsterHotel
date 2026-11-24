package mh.render;

#if (hl || heaps)
import h2d.SpriteBatch;
import h2d.SpriteBatch.BatchElement;
import mh.render.CompatBatch.InnerElement;
#end
import mh.render.CompatBatch;

/**
 * BatchOrder provides stable priority-based ordering for SpriteBatch elements.
 *
 * Guarantees:
 * - Elements with lower priority render first (drawn behind / background).
 * - Elements with higher priority render later (drawn in front / foreground).
 * - Elements with identical priority preserve stable FIFO order (older elements stay behind newer ones).
 * - Priority changes reposition the element to the tail of the target priority group.
 * - Removal cleanly splices links and preserves list integrity.
 */
class BatchOrder {
    /**
     * Resolves the integer priority of an element.
     */
    public static function getPriority(e:Dynamic):Int {
        if (e == null) return 0;
        #if (hl || heaps)
        if (Std.isOfType(e, InnerElement)) {
            return (cast e : InnerElement).compat.priority;
        }
        #end
        if (Std.isOfType(e, CompatBatchElement)) {
            return (cast e : CompatBatchElement).priority;
        }
        if (Reflect.hasField(e, "priority")) {
            var p = Reflect.field(e, "priority");
            if (p != null) return cast p;
        }
        return 0;
    }

    /**
     * Inserts an element into the batch maintaining stable ascending priority order.
     */
    public static function insert(batch:CompatBatch, element:CompatBatchElement, priority:Int = 0):Void {
        if (batch == null || element == null) return;

        if (element.batch != null) {
            remove(cast element.batch, element);
        }

        element.priority = priority;

        #if (hl || heaps)
        var inner:BatchElement = element;
        @:privateAccess inner.batch = batch;

        var lastElem:BatchElement = @:privateAccess batch.last;
        if (lastElem == null) {
            @:privateAccess batch.first = inner;
            @:privateAccess batch.last = inner;
            @:privateAccess inner.prev = null;
            @:privateAccess inner.next = null;
            return;
        }

        var cur:BatchElement = lastElem;
        while (cur != null) {
            if (getPriority(cur) <= priority) {
                break;
            }
            cur = @:privateAccess cur.prev;
        }

        if (cur == null) {
            var oldFirst:BatchElement = @:privateAccess batch.first;
            @:privateAccess inner.prev = null;
            @:privateAccess inner.next = oldFirst;
            if (oldFirst != null) {
                @:privateAccess oldFirst.prev = inner;
            }
            @:privateAccess batch.first = inner;
        } else {
            var nextElem:BatchElement = @:privateAccess cur.next;
            @:privateAccess inner.prev = cur;
            @:privateAccess inner.next = nextElem;
            @:privateAccess cur.next = inner;
            if (nextElem != null) {
                @:privateAccess nextElem.prev = inner;
            } else {
                @:privateAccess batch.last = inner;
            }
        }
        #else
        @:privateAccess element.batch = batch;
        var lastElem = @:privateAccess batch.last;
        if (lastElem == null) {
            @:privateAccess batch.first = element;
            @:privateAccess batch.last = element;
            @:privateAccess element.prev = null;
            @:privateAccess element.next = null;
            return;
        }

        var cur = lastElem;
        while (cur != null) {
            if (getPriority(cur) <= priority) {
                break;
            }
            cur = @:privateAccess cur.prev;
        }

        if (cur == null) {
            var oldFirst = @:privateAccess batch.first;
            @:privateAccess element.prev = null;
            @:privateAccess element.next = oldFirst;
            if (oldFirst != null) {
                @:privateAccess oldFirst.prev = element;
            }
            @:privateAccess batch.first = element;
        } else {
            var nextElem = @:privateAccess cur.next;
            @:privateAccess element.prev = cur;
            @:privateAccess element.next = nextElem;
            @:privateAccess cur.next = element;
            if (nextElem != null) {
                @:privateAccess nextElem.prev = element;
            } else {
                @:privateAccess batch.last = element;
            }
        }
        #end
    }

    /**
     * Unlinks an element from the batch.
     */
    public static function remove(batch:CompatBatch, element:CompatBatchElement):Void {
        if (batch == null || element == null) return;

        #if (hl || heaps)
        var inner:BatchElement = element;
        var prevElem:BatchElement = @:privateAccess inner.prev;
        var nextElem:BatchElement = @:privateAccess inner.next;

        if (prevElem != null) {
            @:privateAccess prevElem.next = nextElem;
        } else if (@:privateAccess batch.first == inner) {
            @:privateAccess batch.first = nextElem;
        }

        if (nextElem != null) {
            @:privateAccess nextElem.prev = prevElem;
        } else if (@:privateAccess batch.last == inner) {
            @:privateAccess batch.last = prevElem;
        }

        @:privateAccess inner.prev = null;
        @:privateAccess inner.next = null;
        @:privateAccess inner.batch = null;
        #else
        var prevElem = @:privateAccess element.prev;
        var nextElem = @:privateAccess element.next;

        if (prevElem != null) {
            @:privateAccess prevElem.next = nextElem;
        } else if (@:privateAccess batch.first == element) {
            @:privateAccess batch.first = nextElem;
        }

        if (nextElem != null) {
            @:privateAccess nextElem.prev = prevElem;
        } else if (@:privateAccess batch.last == element) {
            @:privateAccess batch.last = prevElem;
        }

        @:privateAccess element.prev = null;
        @:privateAccess element.next = null;
        @:privateAccess element.batch = null;
        #end
    }

    /**
     * Changes element priority and re-inserts it at the tail of the new priority group.
     */
    public static function changePriority(batch:CompatBatch, element:CompatBatchElement, newPriority:Int):Void {
        if (batch == null || element == null) return;
        remove(batch, element);
        insert(batch, element, newPriority);
    }

    /**
     * Verifies that all elements in the batch are in non-decreasing priority order.
     */
    public static function verifyOrder(batch:CompatBatch):Bool {
        if (batch == null) return true;
        var cur = @:privateAccess batch.first;
        var lastPri = -999999999;
        while (cur != null) {
            var p = getPriority(cur);
            if (p < lastPri) return false;
            lastPri = p;
            cur = @:privateAccess cur.next;
        }
        return true;
    }

    /**
     * Counts elements in the batch.
     */
    public static function count(batch:CompatBatch):Int {
        if (batch == null) return 0;
        var n = 0;
        var cur = @:privateAccess batch.first;
        while (cur != null) {
            n++;
            cur = @:privateAccess cur.next;
        }
        return n;
    }

    /**
     * Collects elements from first to last into an array.
     */
    public static function toArray(batch:CompatBatch):Array<CompatBatchElement> {
        var arr = [];
        if (batch == null) return arr;
        var cur = @:privateAccess batch.first;
        while (cur != null) {
            #if (hl || heaps)
            if (Std.isOfType(cur, InnerElement)) {
                arr.push((cast cur : InnerElement).compat);
            }
            #else
            if (Std.isOfType(cur, CompatBatchElement)) {
                arr.push(cast cur);
            }
            #end
            cur = @:privateAccess cur.next;
        }
        return arr;
    }
}
