package mt.deepnight.slb;

import mt.MLib;
import mt.deepnight.slb.SpriteInterface;
import mt.deepnight.slb.SpritePivot;
import mt.deepnight.slb.AnimManager;
import mt.deepnight.slb.BLib;
import mh.render.CompatBatch;

#if (hl || heaps)
import h2d.Tile;
import h3d.Vector4;

class HSpriteBE extends h2d.SpriteBatch.BatchElement implements SpriteInterface {
    public var be(get, never) : HSpriteBE;
    inline function get_be():HSpriteBE return this;

    public var a : AnimManager;
    public var lib : BLib;
    public var groupName : Null<String>;
    public var group : Null<LibGroup>;
    public var frame : Int = 0;
    public var frameData : FrameData;
    public var pivot : SpritePivot;
    public var destroyed : Bool = false;

    public var beforeRender : Null<Void->Void>;
    public var onFrameChange : Null<Void->Void>;

    public function new(sb:Dynamic, l:BLib, g:String, ?f:Int = 0) {
        var baseTile = (l != null && l.tile != null) ? l.tile.clone() : Tile.fromColor(0, 1, 1, 0);
        super(baseTile);
        destroyed = false;

        pivot = new SpritePivot();
        a = new AnimManager(this);

        if (sb != null) {
            if (Std.isOfType(sb, h2d.SpriteBatch)) {
                (cast sb : h2d.SpriteBatch).add(this);
            } else if (Reflect.hasField(sb, "add")) {
                sb.add(this);
            }
        }
        set(l, g, f);
    }

    public function toString():String {
        return "HSpriteBE_" + groupName + "[" + frame + "]";
    }

    public inline function set(?l:BLib, ?g:String, ?frame:Int = 0, ?stopAllAnims:Bool = false):Void {
        if (l != null) {
            if (g == null) {
                groupName = null;
                group = null;
                frameData = null;
            }

            if (lib != null)
                lib.removeChild(this);
            lib = l;
            lib.addChild(this);
            if (pivot.isUndefined)
                setCenterRatio(lib.defaultCenterX, lib.defaultCenterY);
        }

        if (g != null && g != groupName)
            groupName = g;

        if (isReady()) {
            if (stopAllAnims)
                a.stopWithoutStateAnims();

            group = lib.getGroup(groupName);
            frameData = lib.getFrameData(groupName, frame);
            if (frameData == null)
                throw 'Unknown frame: $groupName($frame)';
            setFrame(frame);
        }
    }

    public inline function setRandom(?l:BLib, g:String, rndFunc:Int->Int):Void {
        set(l, g, lib.getRandomFrame(g, rndFunc));
    }

    public inline function setRandomFrame(?rndFunc:Int->Int):Void {
        if (isReady())
            setRandom(groupName, rndFunc == null ? Std.random : rndFunc);
    }

    public function getAnimDuration():Int {
        var an = getAnim();
        return an != null ? an.length : 0;
    }

    inline function getAnim():Null<Array<Int>> {
        return isReady() && group != null && group.anim != null && group.anim.length >= 0 ? group.anim : null;
    }

    inline function hasAnim():Bool {
        return getAnim() != null;
    }

    public inline function isGroup(k:String):Bool {
        return groupName == k;
    }

    public inline function is(k:String, f:Int):Bool {
        return groupName == k && frame == f;
    }

    public inline function isReady():Bool {
        return !destroyed && lib != null && groupName != null;
    }

    /** Visible frame width (trimmed frame), never the raw atlas size. */
    inline function frameWid():Float {
        if (frameData != null && frameData.wid > 0) return frameData.wid;
        return t != null ? t.width : 0.0;
    }

    /** Visible frame height (trimmed frame), never the raw atlas size. */
    inline function frameHei():Float {
        if (frameData != null && frameData.hei > 0) return frameData.hei;
        return t != null ? t.height : 0.0;
    }

    public function constraintSize(maxWidth:Float, ?maxHeight:Float):Void {
        var targetH = (maxHeight == null || maxHeight <= 0) ? maxWidth : maxHeight;
        if (frameData != null && frameData.realFrame != null && frameData.realFrame.realWid > 0 && frameData.realFrame.realHei > 0) {
            setScale(MLib.fmin(maxWidth / frameData.realFrame.realWid, targetH / frameData.realFrame.realHei));
        } else {
            var fw = frameWid();
            var fh = frameHei();
            if (fw > 0 && fh > 0)
                setScale(MLib.fmin(maxWidth / fw, targetH / fh));
        }
    }

    public function setFrame(f:Int):Void {
        frame = f;

        if (isReady()) {
            frameData = lib.getFrameData(groupName, frame);
            if (frameData == null)
                throw 'Unknown frame: $groupName($frame)';

            if (onFrameChange != null)
                onFrameChange();

            updateTile();
        }
    }

    public inline function setPivotCoord(x:Float, y:Float):Void {
        pivot.setCoord(x, y);
        updateTile();
    }

    public inline function setCenterRatio(xRatio:Float, yRatio:Float):Void {
        pivot.setCenterRatio(xRatio, yRatio);
        updateTile();
    }

    public function totalFrames():Int {
        return group != null ? group.frames.length : 0;
    }

    override public function setSize(w:Float, h:Float):Void {
        var fw = frameWid();
        var fh = frameHei();
        if (fw > 0) scaleX = w / fw;
        if (fh > 0) scaleY = h / fh;
    }

    public inline function colorize(col:UInt, ?alpha:Float = 1.0, ?scale:Float = 1.0):Void {
        r = ((col >> 16) & 0xFF) / 255.0 * (scale != null ? scale : 1.0);
        g = ((col >> 8) & 0xFF) / 255.0 * (scale != null ? scale : 1.0);
        b = (col & 0xFF) / 255.0 * (scale != null ? scale : 1.0);
        if (alpha != null) this.alpha = alpha;
    }

    public function createHSprite():HSprite {
        return new HSprite(lib, groupName, frame);
    }

    public function clone<T>(?s:T):T {
        var targetBatch:Dynamic = batch;
        var e = lib.hbe_get(targetBatch, groupName, frame);
        e.setPos(x, y);
        e.rotation = rotation;
        e.scaleX = scaleX;
        e.scaleY = scaleY;
        e.skewX = skewX;
        e.skewY = skewY;
        e.pivot = pivot.clone();
        e.alpha = alpha;
        e.visible = visible;
        e.changePriority(priority);
        if (color != null)
            e.color = color.clone();
        return cast e;
    }

    function updateTile():Void {
        if (!isReady() || frameData == null || t == null)
            return;

        var fd = frameData;
        t.setPosition(fd.x, fd.y);
        t.setSize(fd.wid, fd.hei);

        if (pivot.isUsingCoord()) {
            t.dx = MLib.round(-pivot.coordX - fd.realFrame.x);
            t.dy = MLib.round(-pivot.coordY - fd.realFrame.y);
        } else if (pivot.isUsingFactor()) {
            t.dx = -Std.int(fd.realFrame.realWid * pivot.centerFactorX + fd.realFrame.x);
            t.dy = -Std.int(fd.realFrame.realHei * pivot.centerFactorY + fd.realFrame.y);
        }
    }

    public inline function dispose():Void remove();

    override public function remove():Void {
        super.remove();

        if (!destroyed) {
            if (lib != null)
                lib.removeChild(this);

            destroyed = true;

            if (a != null) {
                a.destroy();
                a = null;
            }

            lib = null;
            frameData = null;
            group = null;
            groupName = null;
            pivot = null;
            beforeRender = null;
            onFrameChange = null;
        }
    }
}
#else
class HSpriteBE implements SpriteInterface {
    public var be(default, null) : CompatBatchElement;
    public var a : AnimManager;
    public var lib : BLib;
    public var groupName : Null<String>;
    public var group : Null<LibGroup>;
    public var frame : Int = 0;
    public var frameData : FrameData;
    public var pivot : SpritePivot;
    public var destroyed : Bool = false;

    public var beforeRender : Null<Void->Void>;
    public var onFrameChange : Null<Void->Void>;

    public function new(sb:CompatBatch, l:BLib, g:String, ?f:Int = 0) {
        be = new CompatBatchElement(null, 0);
        destroyed = false;
        pivot = new SpritePivot();
        a = new AnimManager(this);
        if (sb != null) {
            sb.addElement(be);
        }
        set(l, g, f);
    }

    public function toString():String return "HSpriteBE_" + groupName + "[" + frame + "]";

    public var x(get, set) : Float;
    inline function get_x():Float return be.x;
    inline function set_x(v:Float):Float return be.x = v;

    public var y(get, set) : Float;
    inline function get_y():Float return be.y;
    inline function set_y(v:Float):Float return be.y = v;

    public var scaleX(get, set) : Float;
    inline function get_scaleX():Float return be.scaleX;
    inline function set_scaleX(v:Float):Float return be.scaleX = v;

    public var scaleY(get, set) : Float;
    inline function get_scaleY():Float return be.scaleY;
    inline function set_scaleY(v:Float):Float return be.scaleY = v;

    public var rotation(get, set) : Float;
    inline function get_rotation():Float return be.rotation;
    inline function set_rotation(v:Float):Float return be.rotation = v;

    public var visible(get, set) : Bool;
    inline function get_visible():Bool return be.visible;
    inline function set_visible(v:Bool):Bool return be.visible = v;

    public var alpha(get, set) : Float;
    inline function get_alpha():Float return be.alpha;
    inline function set_alpha(v:Float):Float return be.alpha = v;

    public var priority(get, set) : Int;
    inline function get_priority():Int return be.priority;
    inline function set_priority(v:Int):Int return be.priority = v;

    public var batch(get, never) : Null<CompatBatch>;
    inline function get_batch():Null<CompatBatch> return be.batch;

    public inline function set(?l:BLib, ?g:String, ?frame:Int = 0, ?stopAllAnims:Bool = false):Void {
        if (l != null) {
            if (lib != null) lib.removeChild(this);
            lib = l;
            lib.addChild(this);
            if (pivot.isUndefined)
                setCenterRatio(lib.defaultCenterX, lib.defaultCenterY);
        }
        if (g != null && g != groupName)
            groupName = g;

        if (isReady()) {
            if (stopAllAnims) a.stopWithoutStateAnims();
            group = lib.getGroup(groupName);
            frameData = lib.getFrameData(groupName, frame);
            setFrame(frame);
        }
    }

    public inline function setRandom(?l:BLib, g:String, rndFunc:Int->Int):Void {
        set(l, g, lib.getRandomFrame(g, rndFunc));
    }

    public inline function setRandomFrame(?rndFunc:Int->Int):Void {
        if (isReady()) setRandom(groupName, rndFunc == null ? Std.random : rndFunc);
    }

    public function getAnimDuration():Int return (group != null && group.anim != null) ? group.anim.length : 0;
    public inline function isGroup(k:String):Bool return groupName == k;
    public inline function is(k:String, f:Int):Bool return groupName == k && frame == f;
    public inline function isReady():Bool return !destroyed && lib != null && groupName != null;

    public function constraintSize(maxWidth:Float, ?maxHeight:Float):Void {
        var targetH = (maxHeight == null || maxHeight <= 0) ? maxWidth : maxHeight;
        if (frameData != null)
            setScale(MLib.fmin(maxWidth / frameData.realFrame.realWid, targetH / frameData.realFrame.realHei));
    }

    public function setFrame(f:Int):Void {
        frame = f;
        if (isReady()) {
            frameData = lib.getFrameData(groupName, frame);
            if (onFrameChange != null) onFrameChange();
        }
    }

    public inline function setPivotCoord(x:Float, y:Float):Void pivot.setCoord(x, y);
    public inline function setCenterRatio(xRatio:Float, yRatio:Float):Void pivot.setCenterRatio(xRatio, yRatio);
    public function totalFrames():Int return group != null ? group.frames.length : 0;
    public function createHSprite():HSprite return new HSprite(lib, groupName, frame);

    public function clone<T>(?s:T):T {
        var e = new HSpriteBE(batch, lib, groupName, frame);
        e.setPos(x, y);
        e.rotation = rotation;
        e.scaleX = scaleX;
        e.scaleY = scaleY;
        e.pivot = pivot.clone();
        return cast e;
    }

    public function changePriority(p:Int):Void be.changePriority(p);
    public inline function scale(s:Float):Void be.scale(s);
    public inline function setScale(s:Float):Void be.setScale(s);
    public inline function setPos(x:Float, y:Float):Void be.setPos(x, y);
    public inline function setSize(w:Float, h:Float):Void { scaleX = w; scaleY = h; }

    public inline function dispose():Void remove();

    public function remove():Void {
        be.remove();
        if (!destroyed) {
            if (lib != null) lib.removeChild(this);
            destroyed = true;
            if (a != null) { a.destroy(); a = null; }
            lib = null;
            frameData = null;
            group = null;
            groupName = null;
            pivot = null;
        }
    }
}
#end
