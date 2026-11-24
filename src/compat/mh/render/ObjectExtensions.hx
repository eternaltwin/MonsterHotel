package mh.render;

#if (hl || heaps)
import h2d.Object;
import h2d.Layers;
import h2d.SpriteBatch;

class ObjectExtensions {
    public static inline function dispose(obj:Null<Object>):Void {
        if (obj != null) {
            obj.remove();
        }
    }

    public static inline function detach(obj:Null<Object>):Void {
        if (obj != null) {
            obj.remove();
        }
    }

    public static inline function setPos(obj:Null<Object>, x:Float, y:Float):Void {
        if (obj != null) {
            obj.setPosition(x, y);
        }
    }

    public static inline function setPivotCoord(obj:Null<Object>, x:Float, y:Float):Void {
        if (obj != null) {
            obj.setPosition(x, y);
        }
    }

    public static inline function disposeAllChildren(obj:Null<Object>):Void {
        if (obj != null) {
            while (obj.numChildren > 0) {
                obj.getChildAt(0).remove();
            }
        }
    }

    public static inline function removeAllElements(sb:Null<SpriteBatch>):Void {
        if (sb != null) {
            sb.clear();
        }
    }

    public static inline function setScale(e:Null<h2d.SpriteBatch.BatchElement>, s:Float):Void {
        if (e != null) {
            e.scaleX = s;
            e.scaleY = s;
        }
    }
}
#else
class ObjectExtensions {
    public static inline function dispose(obj:Dynamic):Void {}
    public static inline function detach(obj:Dynamic):Void {}
    public static inline function setPos(obj:Dynamic, x:Float, y:Float):Void {}
    public static inline function setPivotCoord(obj:Dynamic, x:Float, y:Float):Void {}
    public static inline function disposeAllChildren(obj:Dynamic):Void {}
    public static inline function removeAllElements(sb:Dynamic):Void {}
    public static inline function setScale(e:Dynamic, s:Float):Void {}
}
#end
