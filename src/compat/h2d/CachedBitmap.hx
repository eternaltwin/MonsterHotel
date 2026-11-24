package h2d;

import h2d.Object;
import h3d.Matrix;

/**
 * Modern Heaps replacement for legacy h2d.CachedBitmap.
 * Provides targetScale, color matrix filtering, and container management
 * for the historical Monster Hotel game scene wrapper.
 */
class CachedBitmap extends Object {
    public var targetScale(default, set) : Float = 1.0;
    public var width(default, set) : Float = 0.0;
    public var height(default, set) : Float = 0.0;
    public var colorMatrix(default, set) : Null<Matrix> = null;

    var colorMatrixFilter : Null<h2d.filter.ColorMatrix> = null;

    public function new(?parent:Object, ?w:Int, ?h:Int) {
        super(parent);
        if (w != null) this.width = w;
        if (h != null) this.height = h;
    }

    function set_targetScale(s:Float):Float {
        targetScale = s;
        setScale(targetScale);
        return targetScale;
    }

    function set_width(w:Float):Float {
        width = w;
        return width;
    }

    function set_height(h:Float):Float {
        height = h;
        return height;
    }

    function set_colorMatrix(m:Null<Matrix>):Null<Matrix> {
        colorMatrix = m;
        if (colorMatrix == null) {
            if (this.filter == colorMatrixFilter) {
                this.filter = null;
            }
            colorMatrixFilter = null;
        } else {
            colorMatrixFilter = new h2d.filter.ColorMatrix(colorMatrix);
            this.filter = colorMatrixFilter;
        }
        return colorMatrix;
    }
}
