package mt.deepnight.slb;

import mt.MLib;
#if (hl || heaps)
import h2d.Tile;
import h2d.SpriteBatch;
import h3d.mat.Texture;
#else
import mh.render.CompatBatch.MockTile as Tile;
import mh.render.CompatBatch;
#end

import mh.assets.Atlas;
import mh.assets.AtlasParser;
import mh.assets.AssetCatalog;
import mh.render.CompatBatch;

typedef FrameData = {
    x : Int,
    y : Int,
    wid : Int,
    hei : Int,
    realFrame : {x:Int, y:Int, realWid:Int, realHei:Int},
    ?rect : {x:Int, y:Int, width:Int, height:Int},
    ?pX : Float,
    ?pY : Float,
}

typedef LibGroup = {
    id : String,
    maxWid : Int,
    maxHei : Int,
    frames : Array<FrameData>,
    anim : Array<Int>,
}

enum SLBError {
    NoGroupSelected;
    GroupAlreadyExists(g:String);
    InvalidFrameDuration(s:String);
    EndFrameLower(s:String);
    UnknownGroup(g:String);
    AssetImportFailed(msg:Dynamic);
    NotSameSLBFromBatch;
}

class BLib {
    public var groups(default, null) : Map<String, LibGroup>;
    public var defaultCenterX(default, null) : Float;
    public var defaultCenterY(default, null) : Float;

    #if (hl || heaps)
    public var tile : Null<Tile>;
    public var texture : Null<Texture>;
    #else
    public var tile : Dynamic;
    public var texture : Dynamic;
    #end

    public var children : Array<SpriteInterface>;

    var sliceGridW : Int = 0;
    var sliceGridH : Int = 0;

    public function new(?tile:Dynamic) {
        this.tile = tile;
        #if (hl || heaps)
        if (tile != null && Std.isOfType(tile, Tile)) {
            this.texture = (cast tile : Tile).getTexture();
        }
        #end
        groups = new Map();
        children = [];
        defaultCenterX = 0.0;
        defaultCenterY = 0.0;
    }

    public static function fromAtlas(atlas:Atlas, ?rootTile:Dynamic):BLib {
        var lib = new BLib(rootTile);
        for (seqName in atlas.getSequenceNames()) {
            var frames = atlas.getFrames(seqName);
            var anim = [for (i in 0...frames.length) i];
            for (i in 0...frames.length) {
                var f = frames[i];
                lib.sliceCustom(seqName, i, f.x, f.y, f.width, f.height, {
                    x: f.frameX,
                    y: f.frameY,
                    realWid: f.frameWidth,
                    realHei: f.frameHeight
                });
                if (f.name != seqName) {
                    lib.sliceCustom(f.name, 0, f.x, f.y, f.width, f.height, {
                        x: f.frameX,
                        y: f.frameY,
                        realWid: f.frameWidth,
                        realHei: f.frameHeight
                    });
                }
            }
            if (anim.length > 0) {
                lib.__defineAnim(seqName, anim);
            }
        }
        return lib;
    }

    public static function fromCatalog(nameOrAlias:String):BLib {
        if (!AssetCatalog.isInitialized) {
            AssetCatalog.init();
        }
        var realName = AssetCatalog.resolveAtlasName(nameOrAlias);
        var atlas = AssetCatalog.getAtlas(realName);
        if (atlas == null) {
            throw 'Atlas "$nameOrAlias" not found in AssetCatalog';
        }
        #if (hl || heaps)
        var rootTile = @:privateAccess AssetCatalog.rootTiles.get(realName);
        return fromAtlas(atlas, rootTile);
        #else
        return fromAtlas(atlas, null);
        #end
    }

    public inline function setDefaultCenter(xr:Float, yr:Float):Void {
        defaultCenterX = xr;
        defaultCenterY = yr;
    }

    public function setSliceGrid(w:Int, h:Int):Void {
        sliceGridW = w;
        sliceGridH = h;
    }

    public inline function exists(k:String):Bool {
        return groups.exists(k);
    }

    public inline function hasGroup(k:String):Bool {
        return groups.exists(k);
    }

    public inline function getGroup(k:String):Null<LibGroup> {
        return groups.get(k);
    }

    public function createGroup(k:String):LibGroup {
        if (groups.exists(k))
            throw GroupAlreadyExists(k);
        var g:LibGroup = {
            id: k,
            maxWid: 0,
            maxHei: 0,
            frames: [],
            anim: [],
        };
        groups.set(k, g);
        return g;
    }

    public function getFrameData(k:String, ?frame:Int = 0):Null<FrameData> {
        var g = groups.get(k);
        if (g == null) return null;
        var f = frame == null ? 0 : frame;
        if (f < 0 || f >= g.frames.length) return null;
        return g.frames[f];
    }

    public function getRandomFrame(k:String, ?rndFunc:Int->Int):Int {
        var g = groups.get(k);
        if (g == null || g.frames.length == 0) return 0;
        if (rndFunc != null) {
            return rndFunc(g.frames.length);
        }
        return Std.random(g.frames.length);
    }

    public function sliceCustom(groupName:String, frame:Int, x:Int, y:Int, wid:Int, hei:Int,
            ?realFrame:{x:Int, y:Int, realWid:Int, realHei:Int}, ?pX:Float, ?pY:Float):Void {
        var g = groups.get(groupName);
        if (g == null) {
            g = {
                id: groupName,
                maxWid: 0,
                maxHei: 0,
                frames: [],
                anim: [],
            };
            groups.set(groupName, g);
        }

        if (realFrame == null) {
            realFrame = {x: 0, y: 0, realWid: wid, realHei: hei};
        }

        var fd:FrameData = {
            x: x,
            y: y,
            wid: wid,
            hei: hei,
            realFrame: realFrame,
            pX: pX,
            pY: pY,
        };

        while (g.frames.length <= frame) {
            g.frames.push(fd);
        }
        g.frames[frame] = fd;

        if (realFrame.realWid > g.maxWid) g.maxWid = realFrame.realWid;
        if (realFrame.realHei > g.maxHei) g.maxHei = realFrame.realHei;
    }

    public function slice(groupName:String, x:Int, y:Int, wid:Int, hei:Int, ?repeatX:Int = 1, ?repeatY:Int = 1):Void {
        var rx = repeatX == null ? 1 : repeatX;
        var ry = repeatY == null ? 1 : repeatY;
        var frame = 0;
        for (iy in 0...ry) {
            for (ix in 0...rx) {
                sliceCustom(groupName, frame++, x + ix * wid, y + iy * hei, wid, hei);
            }
        }
    }

    public function sliceGrid(groupName:String, gx:Int, gy:Int, ?repeatX:Int = 1, ?repeatY:Int = 1):Void {
        slice(groupName, gx * sliceGridW, gy * sliceGridH, sliceGridW, sliceGridH, repeatX, repeatY);
    }

    public function sliceAnim(groupName:String, frameDuration:Int, x:Int, y:Int, wid:Int, hei:Int, ?repeatX:Int = 1, ?repeatY:Int = 1):Void {
        var rx = repeatX == null ? 1 : repeatX;
        var ry = repeatY == null ? 1 : repeatY;
        slice(groupName, x, y, wid, hei, rx, ry);
        var total = rx * ry;
        var anim:Array<Int> = [];
        for (i in 0...total) {
            for (_ in 0...frameDuration) {
                anim.push(i);
            }
        }
        __defineAnim(groupName, anim);
    }

    public function sliceAnimGrid(groupName:String, frameDuration:Int, gx:Int, gy:Int, ?repeatX:Int = 1, ?repeatY:Int = 1):Void {
        sliceAnim(groupName, frameDuration, gx * sliceGridW, gy * sliceGridH, sliceGridW, sliceGridH, repeatX, repeatY);
    }

    public function __defineAnim(?group:String, anim:Array<Int>):Void {
        var g = groups.get(group);
        if (g != null) {
            g.anim = anim;
        }
    }

    public function getAnimDuration(?group:String):Int {
        if (group == null) return 0;
        var g = groups.get(group);
        return g != null && g.anim != null ? g.anim.length : 0;
    }

    public function getTile(g:String, ?frame:Int = 0, ?px:Float = 0.0, ?py:Float = 0.0):Tile {
        var fd = getFrameData(g, frame);
        if (fd == null) {
            throw 'Unknown group $g#$frame!';
        }
        #if (hl || heaps)
        if (tile == null) {
            throw 'BLib backing tile is null for group $g';
        }
        var t = tile.clone();
        t.setPosition(fd.x, fd.y);
        t.setSize(fd.wid, fd.hei);
        t.dx = -Std.int((fd.realFrame.realWid + fd.realFrame.x) * px);
        t.dy = -Std.int((fd.realFrame.realHei + fd.realFrame.y) * py);
        return t;
        #else
        var t = new Tile(fd.wid, fd.hei);
        t.setPosition(fd.x, fd.y);
        t.dx = -Std.int((fd.realFrame.realWid + fd.realFrame.x) * px);
        t.dy = -Std.int((fd.realFrame.realHei + fd.realFrame.y) * py);
        return cast t;
        #end
    }

    public function getTileWithPivot(g:String, ?frame:Int = 0):Tile {
        var fd = getFrameData(g, frame);
        if (fd == null) {
            throw 'Unknown group $g#$frame!';
        }
        if (fd.pX == null && fd.pY == null) {
            return getTile(g, frame);
        }
        #if (hl || heaps)
        var t = tile.clone();
        t.setPosition(fd.x, fd.y);
        t.setSize(fd.wid, fd.hei);
        t.setCenterRatio(fd.pX == null ? 0 : fd.pX, fd.pY == null ? 0 : fd.pY);
        return t;
        #else
        return getTile(g, frame);
        #end
    }

    public inline function getRandomTile(g:String, ?px:Float = 0.0, ?py:Float = 0.0, ?rndFunc:Int->Int):Tile {
        return getTile(g, getRandomFrame(g, rndFunc), px, py);
    }

    public inline function getTileRandom(g:String, ?px:Float = 0.0, ?py:Float = 0.0, ?rndFunc:Int->Int):Tile {
        return getRandomTile(g, px, py, rndFunc);
    }

    public function h_get(k:String, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic, ?a4:Dynamic, ?a5:Dynamic):HSprite {
        var frame:Int = 0;
        var xr:Float = 0.0;
        var yr:Float = 0.0;
        var filter:Null<Bool> = null;
        var parent:Null<h2d.Object> = null;

        var args:Array<Dynamic> = [];
        if (a1 != null) args.push(a1);
        if (a2 != null) args.push(a2);
        if (a3 != null) args.push(a3);
        if (a4 != null) args.push(a4);
        if (a5 != null) args.push(a5);

        var numArgs:Array<Float> = [];
        for (arg in args) {
            if (Std.isOfType(arg, h2d.Object)) {
                parent = cast arg;
            } else if (Std.isOfType(arg, Bool)) {
                filter = cast arg;
            } else if (Std.isOfType(arg, Float) || Std.isOfType(arg, Int)) {
                numArgs.push(cast arg);
            }
        }

        if (numArgs.length == 1) {
            frame = Std.int(numArgs[0]);
        } else if (numArgs.length == 2) {
            xr = numArgs[0];
            yr = numArgs[1];
        } else if (numArgs.length >= 3) {
            frame = Std.int(numArgs[0]);
            xr = numArgs[1];
            yr = numArgs[2];
        }

        var s = new HSprite(this, k, frame, parent);
        s.setCenterRatio(xr, yr);
        if (filter != null) s.filter = filter;
        return s;
    }

    public function h_getAndPlay(k:String, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic):HSprite {
        var parent:Null<h2d.Object> = null;
        var plays:Int = 99999;
        var killAfterPlay:Bool = false;

        var args:Array<Dynamic> = [];
        if (a1 != null) args.push(a1);
        if (a2 != null) args.push(a2);
        if (a3 != null) args.push(a3);

        for (arg in args) {
            if (Std.isOfType(arg, h2d.Object)) {
                parent = cast arg;
            } else if (Std.isOfType(arg, Bool)) {
                killAfterPlay = cast arg;
            } else if (Std.isOfType(arg, Int) || Std.isOfType(arg, Float)) {
                plays = Std.int(arg);
            }
        }

        var s = new HSprite(this, k, 0, parent);
        s.a.play(k, plays);
        if (killAfterPlay) s.a.killAfterPlay();
        return s;
    }

    public inline function h_getRandom(k:String, ?rndFunc:Int->Int):HSprite {
        return h_get(k, getRandomFrame(k, rndFunc));
    }

    public function getH2dBitmap(k:String, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic, ?a4:Dynamic, ?a5:Dynamic):h2d.Bitmap {
        var frame:Int = 0;
        var xr:Float = 0.0;
        var yr:Float = 0.0;
        var stopAllAnims:Bool = false;
        var parent:Null<h2d.Object> = null;

        if (Std.isOfType(a1, h2d.Object)) {
            parent = a1;
        } else if (Std.isOfType(a1, Bool)) {
            stopAllAnims = a1;
            if (Std.isOfType(a2, h2d.Object)) parent = a2;
            else if (Std.isOfType(a3, h2d.Object)) parent = a3;
        } else if (Std.isOfType(a1, Float) && a2 != null && Std.isOfType(a2, Float) && !Std.isOfType(a1, Int) && !Std.isOfType(a2, Int)) {
            xr = cast a1;
            yr = cast a2;
            if (Std.isOfType(a3, Bool)) stopAllAnims = a3;
            if (Std.isOfType(a3, h2d.Object)) parent = a3;
            if (Std.isOfType(a4, h2d.Object)) parent = a4;
        } else {
            if (a1 != null && (Std.isOfType(a1, Int) || !Std.isOfType(a1, Float))) frame = cast a1;
            else if (a1 != null) xr = cast a1;
            if (a2 != null && Std.isOfType(a2, Float)) {
                if (xr == 0.0 && yr == 0.0 && a1 != null && Std.isOfType(a1, Float) && !Std.isOfType(a1, Int)) {
                    yr = cast a2;
                } else if (a3 != null && Std.isOfType(a3, Float)) {
                    xr = cast a2;
                    yr = cast a3;
                }
            }
            if (Std.isOfType(a2, h2d.Object)) parent = a2;
            if (Std.isOfType(a3, h2d.Object)) parent = a3;
            if (Std.isOfType(a4, Bool)) stopAllAnims = a4;
            if (Std.isOfType(a4, h2d.Object)) parent = a4;
            if (Std.isOfType(a5, h2d.Object)) parent = a5;
        }

        var t = getTileWithPivot(k, frame);
        if (xr != 0.0 || yr != 0.0) {
            t.setCenterRatio(xr, yr);
        }
        var bmp = new h2d.Bitmap(t, parent);
        return bmp;
    }

    public function getColoredH2dBitmap(k:String, ?col:Dynamic, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic):h2d.Bitmap {
        var parent:h2d.Object = null;
        var alpha:Float = 1.0;
        if (Std.isOfType(a1, h2d.Object)) parent = cast a1;
        else if (Std.isOfType(a1, Float) || Std.isOfType(a1, Int)) alpha = cast a1;

        if (Std.isOfType(a2, h2d.Object)) parent = cast a2;
        else if (Std.isOfType(a2, Float) || Std.isOfType(a2, Int)) alpha = cast a2;

        if (Std.isOfType(a3, h2d.Object)) parent = cast a3;

        var bmp = getH2dBitmap(k, parent);
        if (col != null && Std.isOfType(col, Int)) {
            bmp.color = h3d.Vector.fromColor(cast col);
        }
        bmp.alpha = alpha;
        return bmp;
    }

    public function hbe_get(sb:Dynamic, k:String, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic):HSpriteBE {
        var frame:Int = 0;
        var xr:Float = 0.0;
        var yr:Float = 0.0;
        if (a1 != null && !Std.isOfType(a1, Bool)) frame = cast a1;
        if (a2 != null) xr = cast a2;
        if (a3 != null) yr = cast a3;
        var e = new HSpriteBE(sb, this, k, frame);
        e.setCenterRatio(xr, yr);
        return e;
    }

    public inline function hbe_getAndPlay(sb:Dynamic, k:String, plays:Int = 99999, ?killAfterPlay:Bool = false):HSpriteBE {
        var s = hbe_get(sb, k);
        s.a.play(k, plays);
        if (killAfterPlay)
            s.a.killAfterPlay();
        return s;
    }

    public inline function hbe_getRandom(sb:Dynamic, k:String, ?rndFunc:Int->Int):HSpriteBE {
        return hbe_get(sb, k, getRandomFrame(k, rndFunc));
    }

    public function addBatchElement(sb:Dynamic, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic, ?a4:Dynamic, ?a5:Dynamic):h2d.SpriteBatch.BatchElement {
        var priority:Int = 0;
        var k:String = "";
        var frame:Int = 0;
        var xr:Float = 0.0;
        var yr:Float = 0.0;

        if (Std.isOfType(a1, Int)) {
            priority = cast a1;
            k = cast a2;
            if (a3 != null) frame = cast a3;
            if (a4 != null) xr = cast a4;
            if (a5 != null) yr = cast a5;
        } else {
            k = cast a1;
            if (a2 != null) frame = cast a2;
            if (a3 != null) xr = cast a3;
            if (a4 != null) yr = cast a4;
        }

        var t = getTileWithPivot(k, frame);
        var be = new h2d.SpriteBatch.BatchElement(t);
        be.priority = priority;
        if (sb != null) {
            if (Std.isOfType(sb, h2d.SpriteBatch)) {
                (cast sb : h2d.SpriteBatch).add(be);
            } else {
                sb.add(be);
            }
        }
        if (xr != 0.0 || yr != 0.0) {
            be.t.setCenterRatio(xr, yr);
        }
        return be;
    }

    public function addColoredBatchElement(sb:Dynamic, ?priority=0, k:String, col:UInt, ?alpha:Float = 1.0):h2d.SpriteBatch.BatchElement {
        var e = addBatchElement(sb, priority, k, 0);
        var r = ((col >> 16) & 255) / 255.0;
        var g = ((col >> 8) & 255) / 255.0;
        var b = (col & 255) / 255.0;
        e.r = r;
        e.g = g;
        e.b = b;
        e.alpha = alpha;
        return e;
    }

    public function addBatchElementRandom(sb:Dynamic, k:String, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic):h2d.SpriteBatch.BatchElement {
        var xr:Float = 0.0;
        var yr:Float = 0.0;
        var rndFunc:Int->Int = null;

        if (Reflect.isFunction(a1)) {
            rndFunc = cast a1;
        } else if (a1 != null) {
            xr = cast a1;
            if (Reflect.isFunction(a2)) {
                rndFunc = cast a2;
            } else if (a2 != null) {
                yr = cast a2;
                if (Reflect.isFunction(a3)) {
                    rndFunc = cast a3;
                }
            }
        }

        return addBatchElement(sb, k, getRandomFrame(k, rndFunc), xr, yr);
    }

    public function addChild(s:SpriteInterface):Void {
        if (children.indexOf(s) < 0) {
            children.push(s);
        }
    }

    public function removeChild(s:SpriteInterface):Void {
        children.remove(s);
    }

    public function updateChildren():Void {
        var i = 0;
        while (i < children.length) {
            var s = children[i];
            if (s.destroyed) {
                children.splice(i, 1);
            } else {
                s.a.update();
                if (s.beforeRender != null)
                    s.beforeRender();
                i++;
            }
        }
    }

    public function destroy():Void {
        for (s in children.copy()) {
            s.dispose();
        }
        children = [];
        groups = new Map();
        tile = null;
        texture = null;
    }

    public function toString():String {
        return 'BLib(groups=${[for (k in groups.keys()) k].length})';
    }
}
