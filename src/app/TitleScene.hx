package;

import h2d.Object;
import h2d.Bitmap;
import h2d.Text;
import h2d.Interactive;
import h2d.Tile;
import mh.assets.AssetCatalog;
import SceneRouter.IScene;

class TitleScene implements IScene {
    /** Height (px) of the actual artwork inside the 2048x2048 introCity texture. */
    static inline var CITY_ART_HEI = 572.0;

    public var root(default, null):Object;

    var bg:Bitmap;
    var city:Bitmap;
    var dark:Bitmap;
    var wrapper:Object;
    var logo:Bitmap;
    var logoShadow:Bitmap;
    var logoBloom:Bitmap;
    var glow1:Bitmap;
    var glow2:Bitmap;
    var clickText:Text;
    var versionText:Text;
    var interactive:Interactive;

    var onPlayCallback:Void->Void;
    var hasClicked:Bool = false;

    public function new(parent:Object, onPlay:Void->Void) {
        this.onPlayCallback = onPlay;
        this.root = new Object(parent);

        // 1. Background color #29032a
        bg = new Bitmap(Tile.fromColor(0x29032a), root);

        // 2. City background
        var cityTile = AssetCatalog.getDirectTexture("city");
        city = new Bitmap(cityTile, root);
        city.filter = true;

        // 3. Dark mask overlay
        var darkTile = AssetCatalog.getTile("tiles", "darkMask");
        dark = new Bitmap(darkTile, root);
        dark.alpha = 0.3;

        // 4. Logo Wrapper
        wrapper = new Object(root);

        // Glow 1
        var glowTile1 = AssetCatalog.getTile("tiles", "glowOverlay", null, 0.5, 0.5);
        glow1 = new Bitmap(glowTile1, wrapper);
        glow1.blendMode = Add;
        glow1.scaleX = 13;
        glow1.scaleY = glow1.scaleX * 0.7;
        glow1.alpha = 0.2;

        // Glow 2
        var glowTile2 = AssetCatalog.getTile("tiles", "glowOverlay", null, 0.5, 0.5);
        glow2 = new Bitmap(glowTile2, wrapper);
        glow2.blendMode = Add;
        glow2.scaleX = 22;
        glow2.scaleY = glow2.scaleX * 0.9;
        glow2.alpha = 0.2;

        // Logo Shadow
        var shadowTile = AssetCatalog.getTile("tiles1", "logo", null, 0.5, 0.5);
        logoShadow = new Bitmap(shadowTile, wrapper);
        logoShadow.y = 10;
        logoShadow.color = new h3d.Vector4(0, 0, 0, 0.4);

        // Main Logo
        var logoTile = AssetCatalog.getTile("tiles1", "logo", null, 0.5, 0.5);
        logo = new Bitmap(logoTile, wrapper);

        // Logo Bloom
        var bloomTile = AssetCatalog.getTile("tiles1", "logoBloom", null, 0.5, 0.5);
        logoBloom = new Bitmap(bloomTile, wrapper);
        logoBloom.blendMode = Add;
        logoBloom.y = 24;
        logoBloom.scale(2.0);

        // 5. Click to Play Text
        var fontLarge = AssetCatalog.getFont("large");
        clickText = new Text(fontLarge, root);
        clickText.text = "CLICK TO PLAY";
        clickText.textColor = 0xFFF0B3;

        // 6. Version Text
        var fontSmall = AssetCatalog.getFont("small");
        versionText = new Text(fontSmall, root);
        versionText.text = "version " + com.Protocol.DATA_VERSION;
        versionText.textColor = 0x8888AA;

        // 7. Full-screen Click Trap / Interactive
        interactive = new Interactive(100, 100, root);
        interactive.onClick = function(_) {
            if (!hasClicked) {
                hasClicked = true;
                handleClick();
            }
        };
    }

    function handleClick():Void {
        mh.platform.Log.println("[TitleScene] Clicked to play!");
        if (onPlayCallback != null) {
            onPlayCallback();
        }
    }

    public function update(dt:Float):Void {
    }

    public function onResize(w:Int, h:Int):Void {
        // Stretch background
        bg.width = w;
        bg.height = h;

        // Fit dark overlay
        dark.width = w;
        dark.height = h;

        // Position city at bottom center. introCity.png is a 2048x2048 texture whose
        // artwork only spans the top CITY_ART_HEI rows, so scale/position must use the
        // artwork height (not tile.height) or the city is pushed off-screen.
        var cityScale = Math.max(w / city.tile.width, h / CITY_ART_HEI);
        city.scaleX = cityScale;
        city.scaleY = cityScale;
        city.x = (w - city.tile.width * cityScale) * 0.5;
        city.y = h - CITY_ART_HEI * cityScale;

        // Responsive logo scaling
        var logoW = logo.tile.width;
        var logoH = logo.tile.height;
        var s = Math.min(0.7 * w / logoW, 0.5 * h / logoH);
        if (s < 0.2) s = 0.2;
        wrapper.setScale(s);
        wrapper.x = Std.int(w * 0.5);
        wrapper.y = Std.int(h * 0.32);

        // Position Click to play prompt
        clickText.x = Std.int(w * 0.5 - clickText.textWidth * 0.5);
        clickText.y = Std.int(h * 0.65 - clickText.textHeight * 0.5);

        // Position Version at bottom right
        versionText.x = Std.int(w - versionText.textWidth - 15);
        versionText.y = Std.int(h - versionText.textHeight - 12);

        // Full screen interactive area
        interactive.width = w;
        interactive.height = h;
    }

    public function dispose():Void {
        if (interactive != null) {
            interactive.remove();
            interactive = null;
        }
        if (root != null) {
            root.remove();
            root = null;
        }
    }
}
