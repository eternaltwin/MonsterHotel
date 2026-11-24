package mh.render;

#if (hl || heaps)
import h2d.SpriteBatch;
import h2d.Tile;
import h3d.Vector4;

class InnerElement extends h2d.SpriteBatch.BatchElement {
    public var compat(get, never) : CompatBatchElement;
    inline function get_compat():CompatBatchElement return cast this;
    public function new(t:Tile, ?compat:CompatBatchElement) {
        super(t);
    }
}

class CompatBatchElement extends h2d.SpriteBatch.BatchElement {
    public var compat(get, never) : CompatBatchElement;
    inline function get_compat():CompatBatchElement return this;

    public function new(t:Tile, ?priority:Int = 0) {
        super(t);
        this.priority = priority == null ? 0 : priority;
    }

    public function colorize(col:UInt, ?alpha:Float = 1.0, ?scale:Float = 1.0):Void {
        var ca = (col >>> 24) & 255;
        var cr = (col >> 16) & 255;
        var cg = (col >> 8) & 255;
        var cb = col & 255;
        var fa = (ca == 0 ? alpha : (ca / 255.0) * alpha);
        r = (cr / 255.0) * (scale != null ? scale : 1.0);
        g = (cg / 255.0) * (scale != null ? scale : 1.0);
        b = (cb / 255.0) * (scale != null ? scale : 1.0);
        this.alpha = fa;
    }
}

class CompatBatch extends SpriteBatch {
    public function new(?tile:Tile, ?parent:h2d.Object) {
        super(tile, parent);
        this.hasRotationScale = true;
        this.hasUpdate = false;
    }

    public function allocElement(t:Tile, ?priority:Int = 0):CompatBatchElement {
        var p = priority == null ? 0 : priority;
        var e = new CompatBatchElement(t, p);
        BatchOrder.insert(this, e, p);
        return e;
    }

    public function allocCompat(t:Tile, ?priority:Int = 0):CompatBatchElement {
        return allocElement(t, priority);
    }

    public function allocPriority(t:Tile, priority:Int):CompatBatchElement {
        return allocElement(t, priority);
    }

    override public function addElement(e:h2d.SpriteBatch.BatchElement, before:Bool = false):h2d.SpriteBatch.BatchElement {
        var ce:CompatBatchElement = Std.isOfType(e, CompatBatchElement) ? cast e : null;
        if (ce != null) {
            if (before) {
                var firstElem = @:privateAccess this.first;
                var minPri = firstElem != null ? BatchOrder.getPriority(firstElem) - 1 : ce.priority;
                BatchOrder.insert(this, ce, minPri);
            } else {
                BatchOrder.insert(this, ce, ce.priority);
            }
            return ce;
        }
        return super.addElement(e, before);
    }

    public function changeElementPriority(e:CompatBatchElement, newPriority:Int):Void {
        BatchOrder.changePriority(this, e, newPriority);
    }

    override public function removeElement(e:h2d.SpriteBatch.BatchElement):Void {
        var ce:CompatBatchElement = Std.isOfType(e, CompatBatchElement) ? cast e : null;
        if (ce != null) {
            BatchOrder.remove(this, ce);
        } else {
            super.removeElement(e);
        }
    }

    public function toArray():Array<CompatBatchElement> {
        return BatchOrder.toArray(this);
    }

    public function count():Int {
        return BatchOrder.count(this);
    }
}
#else
class MockTile {
    public var width : Float;
    public var height : Float;
    public var dx : Float = 0;
    public var dy : Float = 0;
    public var x : Float = 0;
    public var y : Float = 0;

    public function new(w:Float = 32, h:Float = 32) {
        this.width = w;
        this.height = h;
    }

    public function clone():MockTile {
        var t = new MockTile(width, height);
        t.dx = dx;
        t.dy = dy;
        t.x = x;
        t.y = y;
        return t;
    }

    public function setPosition(x:Float, y:Float):Void {
        this.x = x;
        this.y = y;
    }

    public function setPos(x:Float, y:Float):Void {
        this.x = x;
        this.y = y;
    }

    public function setSize(w:Float, h:Float):Void {
        this.width = w;
        this.height = h;
    }

    public function sub(x:Float, y:Float, w:Float, h:Float):MockTile {
        return new MockTile(w, h);
    }

    public static function fromColor(c:Int, ?w:Int = 1, ?h:Int = 1, ?a:Float = 1.0):MockTile {
        return new MockTile(w, h);
    }
}

class CompatBatchElement {
    public var x : Float = 0.0;
    public var y : Float = 0.0;
    public var scaleX : Float = 1.0;
    public var scaleY : Float = 1.0;
    public var rotation : Float = 0.0;
    public var r : Float = 1.0;
    public var g : Float = 1.0;
    public var b : Float = 1.0;
    public var a : Float = 1.0;
    public var alpha(get, set) : Float;
    public var visible : Bool = true;
    public var tile : Dynamic;
    public var t(get, set) : Dynamic;
    public var priority : Int = 0;
    public var skewX : Float = 0.0;
    public var skewY : Float = 0.0;

    var _color : Dynamic = null;
    public var color(get, set) : Dynamic;

    public var batch(default, null) : Null<CompatBatch> = null;
    public var prev : Null<CompatBatchElement> = null;
    public var next : Null<CompatBatchElement> = null;

    public function new(t:Dynamic, ?priority:Int = 0) {
        this.tile = t;
        this.priority = priority == null ? 0 : priority;
    }

    inline function get_t():Dynamic return tile;
    inline function set_t(v:Dynamic):Dynamic return tile = v;

    function get_alpha():Float return a;
    function set_alpha(v:Float):Float return a = v;

    function get_color():Dynamic return _color;
    /**
     * Accepts heaps-style tints in either layout:
     *  - x/y/z/w (h3d.Vector4 / h3d.Vector, where w is optional and defaults to 1)
     *  - r/g/b/a (plain objects or color records)
     * Anything else is stored as-is and leaves the current tint untouched.
     */
    function set_color(v:Dynamic):Dynamic {
        _color = v;
        if (v == null) return v;
        if (Reflect.hasField(v, "x") && Reflect.hasField(v, "y") && Reflect.hasField(v, "z")) {
            this.r = Reflect.field(v, "x");
            this.g = Reflect.field(v, "y");
            this.b = Reflect.field(v, "z");
            this.a = Reflect.hasField(v, "w") ? Reflect.field(v, "w") : 1.0;
        } else if (Reflect.hasField(v, "r") && Reflect.hasField(v, "g") && Reflect.hasField(v, "b")) {
            this.r = Reflect.field(v, "r");
            this.g = Reflect.field(v, "g");
            this.b = Reflect.field(v, "b");
            this.a = Reflect.hasField(v, "a") ? Reflect.field(v, "a") : 1.0;
        }
        return v;
    }

    public function scale(s:Float):Void {
        this.scaleX = s;
        this.scaleY = s;
    }

    public function setScale(s:Float):Void {
        this.scaleX = s;
        this.scaleY = s;
    }

    public function setPos(x:Float, y:Float):Void {
        this.x = x;
        this.y = y;
    }

    public var width : Float = 0.0;
    public var height : Float = 0.0;

    public function changePriority(newPriority:Int):Void {
        if (batch != null) {
            batch.changeElementPriority(this, newPriority);
        } else {
            this.priority = newPriority;
        }
    }

    public function colorize(col:UInt, ?alpha:Float = 1.0, ?scale:Float = 1.0):Void {
        var ca = (col >>> 24) & 255;
        var cr = (col >> 16) & 255;
        var cg = (col >> 8) & 255;
        var cb = col & 255;
        var fa = (ca == 0 ? alpha : (ca / 255.0) * alpha);
        this.r = (cr / 255.0) * scale;
        this.g = (cg / 255.0) * scale;
        this.b = (cb / 255.0) * scale;
        this.a = fa;
    }

    public function remove():Void {
        if (batch != null) {
            batch.removeElement(this);
        }
    }
}

class CompatBatch {
    public var tile : Dynamic;
    public var hasRotationScale : Bool = true;
    public var hasUpdate : Bool = false;
    public var first : Null<CompatBatchElement> = null;
    public var last : Null<CompatBatchElement> = null;

    public function new(?tile:Dynamic, ?parent:Dynamic) {
        this.tile = tile;
        this.hasRotationScale = true;
        this.hasUpdate = false;
    }

    public function alloc(t:Dynamic):CompatBatchElement {
        return allocElement(t, 0);
    }

    public function allocElement(t:Dynamic, ?priority:Int = 0):CompatBatchElement {
        var p = priority == null ? 0 : priority;
        var e = new CompatBatchElement(t, p);
        BatchOrder.insert(this, e, p);
        return e;
    }

    public function allocCompat(t:Dynamic, ?priority:Int = 0):CompatBatchElement {
        return allocElement(t, priority);
    }

    public function allocPriority(t:Dynamic, priority:Int):CompatBatchElement {
        return allocElement(t, priority);
    }

    public function add(e:Dynamic, before:Bool = false):Dynamic {
        if (Std.isOfType(e, CompatBatchElement)) {
            var ce:CompatBatchElement = cast e;
            if (before) {
                var minPri = first != null ? first.priority - 1 : ce.priority;
                BatchOrder.insert(this, ce, minPri);
            } else {
                BatchOrder.insert(this, ce, ce.priority);
            }
            return ce;
        }
        return e;
    }

    public function addElement(e:CompatBatchElement, before:Bool = false):CompatBatchElement {
        return add(e, before);
    }

    public function changeElementPriority(e:CompatBatchElement, newPriority:Int):Void {
        BatchOrder.changePriority(this, e, newPriority);
    }

    public function removeElement(e:CompatBatchElement):Void {
        if (e != null) {
            BatchOrder.remove(this, e);
        }
    }

    public function clear():Void {
        var cur = first;
        while (cur != null) {
            var n = cur.next;
            cur.prev = null;
            cur.next = null;
            @:privateAccess cur.batch = null;
            cur = n;
        }
        first = null;
        last = null;
    }

    public function toArray():Array<CompatBatchElement> {
        return BatchOrder.toArray(this);
    }

    public function count():Int {
        return BatchOrder.count(this);
    }
}
#end
