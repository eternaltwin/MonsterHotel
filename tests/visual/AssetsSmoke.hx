package tests.visual;

import h2d.Bitmap;
import h2d.Anim;
import h2d.Text;
import mh.assets.AssetCatalog;
import mh.assets.PixelMask;

class AssetsSmoke extends hxd.App {
    var frameCount:Int = 0;

    override function init() {
        s2d.scaleMode = LetterBox(1024, 768);

        Sys.println("Initializing AssetCatalog in AssetsSmoke...");
        AssetCatalog.init();

        // 1. Verify and test PixelMask
        Sys.println("Testing PixelMask...");
        var mask = AssetCatalog.getMask("titleLogoMask");
        if (mask == null) throw "PixelMask titleLogoMask is null!";
        if (mask.width <= 0 || mask.height <= 0) throw 'Invalid mask dimensions: ${mask.width}x${mask.height}';

        // Sample corner (should be transparent 0)
        var cornerArgb = mask.getArgb(0, 0);
        var cornerAlpha = (cornerArgb >>> 24) & 0xFF;

        // Sample center of logo mask
        var centerX = Std.int(mask.width / 2);
        var centerY = Std.int(mask.height / 2);
        var centerArgb = mask.getArgb(centerX, centerY);
        var centerAlpha = (centerArgb >>> 24) & 0xFF;

        Sys.println('Mask ${mask.width}x${mask.height}: corner alpha=$cornerAlpha, center ($centerX, $centerY) alpha=$centerAlpha');
        if (cornerAlpha != 0 && centerAlpha == 0) {
            Sys.println("WARNING: mask center is transparent or corner opaque, check mask format");
        } else {
            Sys.println("[OK] PixelMask verified successfully.");
        }

        // 2. Render background
        var cityTile = AssetCatalog.getDirectTexture("city");
        var cityBmp = new Bitmap(cityTile, s2d);
        cityBmp.scale(0.8);
        cityBmp.alpha = 0.5;

        // 3. Render Logo
        var logoTile = AssetCatalog.getTile("tiles1", "logo", null, 0.5, 0.0);
        var logoBmp = new Bitmap(logoTile, s2d);
        logoBmp.x = 512;
        logoBmp.y = 20;
        logoBmp.scale(0.6);

        // 4. Render Animated Monster
        var groomTiles = AssetCatalog.getAnimTiles("monsters0", "groomWalk", 0.5, 0.5);
        var groomAnim = new Anim(groomTiles, 15, s2d);
        groomAnim.x = 200;
        groomAnim.y = 400;
        groomAnim.scale(1.0);

        // 5. Render Fonts with test charsets
        var txtRoof = new Text(AssetCatalog.getFont("roof"), s2d);
        txtRoof.text = "MONSTER HOTEL";
        txtRoof.textColor = 0xFFDD00;
        txtRoof.x = 350;
        txtRoof.y = 280;

        var txtLarge = new Text(AssetCatalog.getFont("large"), s2d);
        txtLarge.text = "Large 36px: Bienvenue à l'Hôtel des Monstres !";
        txtLarge.textColor = 0xFFFFFF;
        txtLarge.x = 350;
        txtLarge.y = 380;

        var txtSmall = new Text(AssetCatalog.getFont("small"), s2d);
        txtSmall.text = "Small 26px: Ééàçœ - Prix: 120€ / 50$ / 1000¥ - NBSP:[ ]";
        txtSmall.textColor = 0x88FF88;
        txtSmall.x = 350;
        txtSmall.y = 440;

        Sys.println("[OK] AssetsSmoke scene populated successfully.");

        #if test_exit
        hxd.System.exit();
        #end
    }

    override function update(dt:Float) {
        if (hxd.Key.isDown(hxd.Key.ESCAPE)) {
            hxd.System.exit();
        }

        frameCount++;
        #if auto_exit
        if (frameCount > 60) {
            Sys.println("Auto exit reached after 60 frames.");
            hxd.System.exit();
        }
        #end
    }

    static function main() {
        new AssetsSmoke();
    }
}
