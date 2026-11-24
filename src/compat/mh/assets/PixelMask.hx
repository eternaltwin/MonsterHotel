package mh.assets;

import haxe.io.Bytes;

/**
 * CPU pixel mask sampler replacing legacy BitmapData for pixel sampling (e.g. titleLogoMask in Fx).
 * Supports bounds checking, ARGB 0xAARRGGBB sampling, and memory release.
 */
class PixelMask {
    public var width(default, null):Int;
    public var height(default, null):Int;

    var bgraBytes:Null<Bytes>;

    public function new(width:Int, height:Int, bgraBytes:Bytes) {
        this.width = width;
        this.height = height;
        this.bgraBytes = bgraBytes;
    }

    /**
     * Decode a PixelMask from PNG bytes using format.png.
     */
    public static function fromPngBytes(pngBytes:Bytes):PixelMask {
        var reader = new format.png.Reader(new haxe.io.BytesInput(pngBytes));
        var data = reader.read();
        var header = format.png.Tools.getHeader(data);
        var extracted = format.png.Tools.extract32(data);
        return new PixelMask(header.width, header.height, extracted);
    }

    /**
     * Load a PixelMask directly from a PNG file path.
     */
    #if sys
    public static function fromFile(filePath:String):PixelMask {
        var fileBytes = sys.io.File.getBytes(filePath);
        return fromPngBytes(fileBytes);
    }
    #end

    /**
     * Get ARGB 32-bit pixel value (0xAARRGGBB).
     * Returns 0 if coordinates are out of bounds or mask has been disposed.
     */
    public function getArgb(x:Int, y:Int):Int {
        if (bgraBytes == null || x < 0 || x >= width || y < 0 || y >= height) {
            return 0;
        }
        var idx = (x + y * width) * 4;
        var b = bgraBytes.get(idx);
        var g = bgraBytes.get(idx + 1);
        var r = bgraBytes.get(idx + 2);
        var a = bgraBytes.get(idx + 3);
        return (a << 24) | (r << 16) | (g << 8) | b;
    }

    /**
     * Legacy BitmapData API compatibility alias.
     */
    public inline function getPixel32(x:Int, y:Int):Int {
        return getArgb(x, y);
    }

    /**
     * Dispose pixel buffer.
     */
    public function dispose():Void {
        bgraBytes = null;
    }
}
