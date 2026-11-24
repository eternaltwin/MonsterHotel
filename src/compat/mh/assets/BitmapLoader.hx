package mh.assets;

#if (hl || heaps)
import h2d.Tile;
#end

enum ResizeMode {
    NoResize;
    FitSquare(px:Int);
    FitCropSquare(px:Int);
}

class BitmapLoader {
    public static var MAX_CACHE : Int = 60;
    public static var MAX_CONCURRENT_DOWNLOADS : Int = 2;

    #if (hl || heaps)
    static var CACHE : Map<String, Null<Tile>> = new Map();

    public static function isValid(t:Null<Tile>):Bool {
        return t != null && t.getTexture() != null;
    }

    public static function download(url:String, onLoad:Tile->Void, ?shouldLoad:Void->Bool, ?resize:ResizeMode):Void {
        if (url == null || url.length == 0) return;
        if (shouldLoad != null && !shouldLoad()) return;

        var cached = CACHE.get(url);
        if (cached != null) {
            onLoad(cached);
            return;
        }

        // Offline / native fallback: provide a placeholder tile
        var fallbackTile = Tile.fromColor(0x334466, 64, 64);
        CACHE.set(url, fallbackTile);
        onLoad(fallbackTile);
    }
    #else
    public static function isValid(t:Dynamic):Bool return false;
    public static function download(url:String, onLoad:Dynamic->Void, ?shouldLoad:Void->Bool, ?resize:ResizeMode):Void {}
    #end
}
