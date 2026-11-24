package mh.assets;

typedef LoadTask = {
    var fn : Void->Void;
    var name : String;
    var weight : Float;
}

/**
 * Sequential progressive asset loader queue.
 * Replaces legacy Worker GPU threads with safe frame-sliced step execution.
 */
class LoadQueue {
    var tasks : Array<LoadTask>;
    var totalWeight : Float;
    var completedWeight : Float;
    var currentIndex : Int;
    public var isDone(default, null) : Bool;

    public function new() {
        reset();
    }

    public function reset():Void {
        tasks = [];
        totalWeight = 0.0;
        completedWeight = 0.0;
        currentIndex = 0;
        isDone = false;
    }

    public function add(fn:Void->Void, ?name:String = "", ?weight:Float = 1.0):Void {
        tasks.push({ fn: fn, name: name, weight: weight });
        totalWeight += weight;
    }

    public function step():Float {
        if (isDone || tasks.length == 0) {
            isDone = true;
            return 1.0;
        }

        if (currentIndex < tasks.length) {
            var task = tasks[currentIndex];
            task.fn();
            completedWeight += task.weight;
            currentIndex++;
        }

        if (currentIndex >= tasks.length) {
            isDone = true;
            return 1.0;
        }

        return totalWeight > 0 ? (completedWeight / totalWeight) : 1.0;
    }

    public function runAll():Void {
        while (!isDone) {
            step();
        }
    }

    public inline function getProgress():Float {
        if (isDone) return 1.0;
        return totalWeight > 0 ? (completedWeight / totalWeight) : 0.0;
    }
}
