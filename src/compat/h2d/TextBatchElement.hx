package h2d;

import h2d.SpriteBatch;
import h2d.Font;

/**
 * TextBatchElement renders text strings as glyph BatchElements inside a SpriteBatch.
 * Replaces the historical TextBatchElement for high-performance batched text rendering
 * on modern Heaps 2.1.0 while maintaining full API parity with legacy UI and entities.
 */
class TextBatchElement {
    public var font(default, null) : Font;
    public var sp(default, null) : SpriteBatch;

    public var x(default, set) : Float = 0.0;
    public var y(default, set) : Float = 0.0;
    public var scaleX(default, set) : Float = 1.0;
    public var scaleY(default, set) : Float = 1.0;
    public var alpha(default, set) : Float = 1.0;
    public var visible(default, set) : Bool = true;
    public var textColor(default, set) : Int = 0xFFFFFF;
    public var text(default, set) : String = "";
    public var maxWidth(default, set) : Null<Float> = null;

    public var textWidth(default, null) : Float = 0.0;
    public var textHeight(default, null) : Float = 0.0;
    public var dropShadow(default, set) : Null<{ color:Int, alpha:Float, dx:Float, dy:Float }> = null;

    var elements : Array<BatchElement> = [];
    var shadows : Array<BatchElement> = [];
    var relativeCoords : Array<{ dx:Float, dy:Float }> = [];
    var layout : Text;
    var isDisposed : Bool = false;

    public function new(font:Font, sb:SpriteBatch) {
        this.font = font;
        this.sp = sb;
        layout = new Text(font);
        if (this.sp != null) {
            this.sp.hasRotationScale = true;
        }
    }

    public function setScale(s:Float):Void {
        this.scaleX = s;
        this.scaleY = s;
    }

    public inline function scale(s:Float):Void {
        this.scaleX *= s;
        this.scaleY *= s;
    }

    public function setPos(newX:Float, newY:Float):Void {
        this.x = newX;
        this.y = newY;
    }

    function set_x(v:Float):Float {
        if (x != v) {
            x = v;
            updateTransforms();
        }
        return x;
    }

    function set_y(v:Float):Float {
        if (y != v) {
            y = v;
            updateTransforms();
        }
        return y;
    }

    function set_scaleX(v:Float):Float {
        if (scaleX != v) {
            scaleX = v;
            updateTransforms();
        }
        return scaleX;
    }

    function set_scaleY(v:Float):Float {
        if (scaleY != v) {
            scaleY = v;
            updateTransforms();
        }
        return scaleY;
    }

    function set_alpha(v:Float):Float {
        alpha = Math.max(0.0, Math.min(1.0, v));
        for (e in elements) {
            e.alpha = alpha;
        }
        for (e in shadows) e.alpha = alpha * dropShadow.alpha;
        return alpha;
    }

    function set_visible(v:Bool):Bool {
        visible = v;
        for (e in elements) {
            e.visible = visible;
        }
        for (e in shadows) e.visible = visible;
        return visible;
    }

    function set_textColor(c:Int):Int {
        textColor = c;
        var r = ((textColor >> 16) & 0xFF) / 255.0;
        var g = ((textColor >> 8) & 0xFF) / 255.0;
        var b = (textColor & 0xFF) / 255.0;
        for (e in elements) {
            e.r = r;
            e.g = g;
            e.b = b;
        }
        return textColor;
    }

    function set_text(str:String):String {
        if (str == null) str = "";
        if (text != str) {
            text = str;
            rebuild();
        }
        return text;
    }

    function set_maxWidth(v:Null<Float>):Null<Float> {
        if (maxWidth != v) {
            maxWidth = v;
            rebuild();
        }
        return maxWidth;
    }

    function set_dropShadow(v) {
        dropShadow = v;
        rebuild();
        return v;
    }

    function updateTransforms():Void {
        for (i in 0...elements.length) {
            var e = elements[i], p = relativeCoords[i];
            e.x = x + p.dx * scaleX;
            e.y = y + p.dy * scaleY;
            e.scaleX = scaleX;
            e.scaleY = scaleY;
            if (shadows.length > 0) {
                var shadow = shadows[i];
                shadow.x = e.x + dropShadow.dx * scaleX;
                shadow.y = e.y + dropShadow.dy * scaleY;
                shadow.scaleX = scaleX;
                shadow.scaleY = scaleY;
            }
        }
    }

    function rebuild():Void {
        if (isDisposed || sp == null || font == null) return;

        // Clear old glyph elements
        for (e in elements) {
            e.remove();
        }
        for (e in shadows) e.remove();
        elements = [];
        shadows = [];
        relativeCoords = [];

        textWidth = 0.0;
        textHeight = 0.0;

        if (text == null || text.length == 0) {
            return;
        }

        var cr = ((textColor >> 16) & 0xFF) / 255.0;
        var cg = ((textColor >> 8) & 0xFF) / 255.0;
        var cb = (textColor & 0xFF) / 255.0;

        // Let the installed Text own wrapping/metrics, including its charset rules.
        layout.text = text;
        layout.maxWidth = maxWidth;
        textWidth = layout.textWidth;
        textHeight = layout.textHeight;
        var wrapped = layout.splitText(text);
        var tiles : Array<Tile> = [];
        var px = 0.0, py = 0.0, prevChar = -1;
        for (i in 0...wrapped.length) {
            var code = StringTools.fastCodeAt(wrapped, i);
            if (code == 10) {
                px = 0;
                py += font.lineHeight;
                prevChar = -1;
                continue;
            }
            var fc = font.getChar(code);
            var kerning = fc.getKerningOffset(prevChar);
            if (fc.t != null && fc.t.width > 0 && fc.t.height > 0) {
                tiles.push(fc.t);
                relativeCoords.push({dx:px + kerning, dy:py});
            }
            px += fc.width + kerning;
            prevChar = code;
        }

        // Render the whole shadow first so later shadow glyphs cannot cover text.
        if (dropShadow != null) for (tile in tiles) {
            var e = sp.alloc(tile);
            e.r = ((dropShadow.color >> 16) & 0xFF) / 255.0;
            e.g = ((dropShadow.color >> 8) & 0xFF) / 255.0;
            e.b = (dropShadow.color & 0xFF) / 255.0;
            e.alpha = alpha * dropShadow.alpha;
            e.visible = visible;
            shadows.push(e);
        }
        for (tile in tiles) {
            var e = sp.alloc(tile);
            e.r = cr;
            e.g = cg;
            e.b = cb;
            e.alpha = alpha;
            e.visible = visible;
            elements.push(e);
        }
        updateTransforms();
    }

    public function dispose():Void {
        if (isDisposed) return;
        isDisposed = true;
        for (e in elements) {
            e.remove();
        }
        for (e in shadows) e.remove();
        elements = [];
        shadows = [];
        relativeCoords = [];
        layout.remove();
        layout = null;
        sp = null;
        font = null;
    }

    public inline function remove():Void {
        dispose();
    }
}
