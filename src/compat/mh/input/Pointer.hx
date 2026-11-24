package mh.input;

/**
 * Normalized pointer representation for mouse and multi-touch inputs.
 */
class Pointer {
    public var id:Int;
    public var x:Float;
    public var y:Float;
    public var startX:Float;
    public var startY:Float;
    public var isDown:Bool;
    public var active:Bool;
    public var isDrag:Bool;
    public var isCanceled:Bool;
    public var isLongPressed:Bool;
    public var holdTime:Float;
    public var button:Int;

    public function new(id:Int) {
        this.id = id;
        this.x = 0;
        this.y = 0;
        this.startX = 0;
        this.startY = 0;
        this.isDown = false;
        this.active = false;
        this.isDrag = false;
        this.isCanceled = false;
        this.isLongPressed = false;
        this.holdTime = 0.0;
        this.button = 0;
    }

    public inline function distanceFromStart():Float {
        var dx = x - startX;
        var dy = y - startY;
        return Math.sqrt(dx * dx + dy * dy);
    }
}
