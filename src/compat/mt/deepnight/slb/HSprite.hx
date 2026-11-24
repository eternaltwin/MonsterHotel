package mt.deepnight.slb;

import mt.MLib;
import mt.deepnight.slb.SpriteInterface;
import mt.deepnight.slb.SpritePivot;
import mt.deepnight.slb.AnimManager;
import mt.deepnight.slb.BLib;

#if (hl || heaps)
import h2d.Drawable;
import h2d.Tile;
import h2d.RenderContext;
import h3d.Vector4;

class HSprite extends Drawable implements SpriteInterface {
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

    var mTile : Tile;

    public var tile(get, null) : Tile;

    public function new(?l:BLib, ?g:String, ?f:Int = 0, ?parent:h2d.Object) {
        super(parent);
        destroyed = false;

        pivot = new SpritePivot();
        a = new AnimManager(this);

        if (l != null) {
            set(l, g, f);
        } else {
            setEmptyTexture();
        }
    }

    override public function toString():String {
        return "HSprite_" + groupName + "[" + frame + "]";
    }

    public function setEmptyTexture():Void {
        mTile = Tile.fromColor(0, 1, 1, 0);
    }

    public function set(?l:BLib, ?g:String, ?frame:Int = 0, ?stopAllAnims:Bool = false):Void {
        if (l != null) {
            if (l.tile == null)
                throw "BLib sprite sheet has no backing texture";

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
            mTile = lib.tile.clone();

            if (stopAllAnims)
                a.stopWithoutStateAnims();

            group = lib.getGroup(groupName);
            frameData = lib.getFrameData(groupName, frame);
            if (frameData == null)
                throw 'Unknown frame: $groupName($frame)';
            setFrame(frame);
        } else {
            setEmptyTexture();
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

    public function setFrame(f:Int):Void {
        frame = f;

        if (isReady()) {
            frameData = lib.getFrameData(groupName, frame);
            if (frameData == null)
                throw 'Unknown frame: $groupName($frame)';

            if (onFrameChange != null)
                onFrameChange();
        }
    }

    override public function constraintSize(maxWidth:Float, ?maxHeight:Float):Void {
        var targetH = (maxHeight == null || maxHeight <= 0) ? maxWidth : maxHeight;
        if (tile != null) {
            setScale(MLib.fmin(maxWidth / tile.width, targetH / tile.height));
        }
    }

    /**
     * Size of the current frame in pixels. mTile is cloned from the whole atlas, so its own
     * width/height are the atlas size until get_tile() refreshes it: refresh first, then prefer
     * the frame's own dimensions.
     */
    function frameWidth():Float {
        var t = get_tile();
        if (frameData != null && frameData.wid > 0) return frameData.wid;
        return t != null ? t.width : 0.0;
    }
    function frameHeight():Float {
        var t = get_tile();
        if (frameData != null && frameData.hei > 0) return frameData.hei;
        return t != null ? t.height : 0.0;
    }

    override function get_width():Float {
        if (_rawWidth != null) return _rawWidth;
        return frameWidth() * scaleX;
    }
    override function set_width(v:Float):Float {
        var fw = frameWidth();
        if (fw > 0) scaleX = v / fw;
        return _rawWidth = v;
    }
    override function get_height():Float {
        if (_rawHeight != null) return _rawHeight;
        return frameHeight() * scaleY;
    }
    override function set_height(v:Float):Float {
        var fh = frameHeight();
        if (fh > 0) scaleY = v / fh;
        return _rawHeight = v;
    }

    public inline function setPivotCoord(x:Float, y:Float):Void {
        pivot.setCoord(x, y);
    }

    public inline function setCenterRatio(xRatio:Float, yRatio:Float):Void {
        pivot.setCenterRatio(xRatio, yRatio);
    }

    public function totalFrames():Int {
        return group != null ? group.frames.length : 0;
    }

    public function colorize(col:UInt, ?alpha:Float = 1.0, ?scale:Float = 1.0):Void {
        var ca = (col >>> 24) & 255;
        var cr = (col >> 16) & 255;
        var cg = (col >> 8) & 255;
        var cb = col & 255;
        var fa = (ca == 0 ? alpha : (ca / 255.0) * alpha);
        color = new Vector4((cr / 255.0) * scale, (cg / 255.0) * scale, (cb / 255.0) * scale, fa);
    }

    public inline function setPos(x:Float, y:Float):Void {
        setPosition(x, y);
    }

    public inline function setSize(w:Float, h:Float):Void {
        if (tile != null) {
            scaleX = w / tile.width;
            scaleY = h / tile.height;
        }
    }

    public function get_tile():Tile {
        if (!isReady() || frameData == null || mTile == null)
            return mTile;

        var fd = frameData;
        mTile.setPosition(fd.x, fd.y);
        mTile.setSize(fd.wid, fd.hei);

        if (pivot.isUsingCoord()) {
            mTile.dx = -Std.int(pivot.coordX + fd.realFrame.x);
            mTile.dy = -Std.int(pivot.coordY + fd.realFrame.y);
        } else if (pivot.isUsingFactor()) {
            mTile.dx = -Std.int(fd.realFrame.realWid * pivot.centerFactorX + fd.realFrame.x);
            mTile.dy = -Std.int(fd.realFrame.realHei * pivot.centerFactorY + fd.realFrame.y);
        }
        return mTile;
    }

    override public function getBoundsRec(relativeTo:h2d.Object, out:h2d.col.Bounds, forSize:Bool):Void {
        super.getBoundsRec(relativeTo, out, forSize);
        if (tile != null) {
            addBounds(relativeTo, out, tile.dx, tile.dy, tile.width, tile.height);
        }
    }

    override public function draw(ctx:RenderContext):Void {
        emitTile(ctx, tile);
    }

    public function dispose():Void {
        remove();

        if (!destroyed) {
            if (lib != null)
                lib.removeChild(this);

            mTile = null;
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

    public function clone<T>(?s:T):T {
        var hs:HSprite = (s == null) ? new HSprite(lib, groupName, frame, parent) : cast s;
        hs.pivot = pivot.clone();
        return cast hs;
    }
}
#else
class HSprite implements SpriteInterface {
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

    public var x : Float = 0.0;
    public var y : Float = 0.0;
    public var scaleX : Float = 1.0;
    public var scaleY : Float = 1.0;
    public var alpha : Float = 1.0;
    public var visible : Bool = true;

    public function new(?l:BLib, ?g:String, ?f:Int = 0, ?parent:Dynamic) {
        destroyed = false;
        pivot = new SpritePivot();
        a = new AnimManager(this);
        if (l != null) {
            set(l, g, f);
        }
    }

    public function toString():String return "HSprite_" + groupName + "[" + frame + "]";

    public function set(?l:BLib, ?g:String, ?frame:Int = 0, ?stopAllAnims:Bool = false):Void {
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

    public function getAnimDuration():Int {
        return (group != null && group.anim != null) ? group.anim.length : 0;
    }

    public inline function isGroup(k:String):Bool return groupName == k;
    public inline function is(k:String, f:Int):Bool return groupName == k && frame == f;
    public inline function isReady():Bool return !destroyed && lib != null && groupName != null;

    public function setFrame(f:Int):Void {
        frame = f;
        if (isReady()) {
            frameData = lib.getFrameData(groupName, frame);
            if (onFrameChange != null) onFrameChange();
        }
    }

    public function constraintSize(maxWidth:Float, ?maxHeight:Float):Void {
        var targetH = (maxHeight == null || maxHeight <= 0) ? maxWidth : maxHeight;
        if (frameData != null) {
            setScale(MLib.fmin(maxWidth / frameData.realFrame.realWid, targetH / frameData.realFrame.realHei));
        }
    }

    public inline function setPivotCoord(x:Float, y:Float):Void pivot.setCoord(x, y);
    public inline function setCenterRatio(xRatio:Float, yRatio:Float):Void pivot.setCenterRatio(xRatio, yRatio);
    public function totalFrames():Int return group != null ? group.frames.length : 0;

    public function colorize(col:UInt, ?alpha:Float = 1.0, ?scale:Float = 1.0):Void {}

    public inline function scale(v:Float):Void { scaleX = v; scaleY = v; }
    public inline function setScale(v:Float):Void { scaleX = v; scaleY = v; }
    public inline function setPos(x:Float, y:Float):Void { this.x = x; this.y = y; }
    public inline function setSize(w:Float, h:Float):Void { scaleX = w; scaleY = h; }

    public function dispose():Void {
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

    public function clone<T>(?s:T):T {
        var hs:HSprite = new HSprite(lib, groupName, frame);
        hs.pivot = pivot.clone();
        return cast hs;
    }
}
#end
