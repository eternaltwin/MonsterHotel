package tests.visual;

import h2d.Object;
import h2d.Bitmap;
import h2d.Text;
import h2d.Tile;
import h2d.CachedBitmap;
import h3d.Matrix;
import mh.assets.AssetCatalog;

class CacheSmoke extends Object {
    var frameCount:Int = 0;
    var cached:CachedBitmap;
    var infoText:Text;

    public function new(parent:Object) {
        super(parent);
        initView();
    }

    function initView():Void {
        Sys.println("[CacheSmoke] Initializing CacheSmoke test...");
        AssetCatalog.init();

        var fontSmall = AssetCatalog.getFont("small");
        var fontLarge = AssetCatalog.getFont("large");

        // Background
        var bg = new Bitmap(Tile.fromColor(0x112233), this);
        bg.width = 1024;
        bg.height = 768;

        // Container CachedBitmap
        cached = new CachedBitmap(this, 600, 400);
        cached.x = 50;
        cached.y = 50;
        cached.targetScale = 1.0;

        // Child object inside cached bitmap
        var innerBox = new Bitmap(Tile.fromColor(0x336699), cached);
        innerBox.width = 400;
        innerBox.height = 300;

        var txt = new Text(fontLarge, cached);
        txt.text = "CachedBitmap Content";
        txt.textColor = 0xFFFF55;
        txt.x = 20;
        txt.y = 20;

        infoText = new Text(fontSmall, this);
        infoText.textColor = 0xAAFFFF;
        infoText.x = 50;
        infoText.y = 480;
        infoText.text = "Testing CachedBitmap scaling and color matrix filter...";

        Sys.println('[CacheSmoke] Initial CachedBitmap created: width=${cached.width}, height=${cached.height}, targetScale=${cached.targetScale}');
    }

    public function update(dt:Float):Void {
        frameCount++;

        #if auto_exit
        if (frameCount == 10) {
            Sys.println("[CacheSmoke Auto] Step 1: Testing targetScale = 0.75...");
            cached.targetScale = 0.75;
        } else if (frameCount == 20) {
            Sys.println("[CacheSmoke Auto] Step 2: Testing targetScale = 0.5...");
            cached.targetScale = 0.5;
        } else if (frameCount == 30) {
            Sys.println("[CacheSmoke Auto] Step 3: Testing color matrix application (sepia/grayscale)...");
            var m = new Matrix();
            m.identity();
            // Gray/desaturate weights
            m._11 = 0.33; m._12 = 0.33; m._13 = 0.33;
            m._21 = 0.33; m._22 = 0.33; m._23 = 0.33;
            m._31 = 0.33; m._32 = 0.33; m._33 = 0.33;
            cached.colorMatrix = m;
        } else if (frameCount == 40) {
            Sys.println("[CacheSmoke Auto] Step 4: Testing clearing color matrix...");
            cached.colorMatrix = null;
        } else if (frameCount >= 50) {
            Sys.println("[CacheSmoke Auto] CacheSmoke completed successfully, exiting.");
            hxd.System.exit();
        }
        #end
    }

    static function main() {
        new CacheSmokeApp();
    }
}

class CacheSmokeApp extends hxd.App {
    var smoke:CacheSmoke;

    override function init() {
        s2d.scaleMode = Resize;
        smoke = new CacheSmoke(s2d);
    }

    override function update(dt:Float) {
        if (hxd.Key.isDown(hxd.Key.ESCAPE)) {
            hxd.System.exit();
        }
        if (smoke != null) {
            smoke.update(dt);
        }
    }
}
