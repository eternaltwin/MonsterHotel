package tests.visual;

import hxd.App;
import mh.assets.AssetCatalog;
import mt.deepnight.slb.BLib;
import mt.deepnight.slb.HSprite;

class HSpriteSmoke extends App {
    var monstersLib : BLib;
    var tilesLib : BLib;

    var groom : HSprite;
    var groomFlipped : HSprite;
    var ghost : HSprite;
    var logo : HSprite;

    var frameCount : Int = 0;

    override function init() {
        super.init();
        Sys.println("[HSpriteSmoke] Initializing HSpriteSmoke...");

        AssetCatalog.init();

        monstersLib = BLib.fromCatalog("monsters0");
        tilesLib = BLib.fromCatalog("tilesheet1");

        // 1. Walking Groom
        groom = monstersLib.h_get("groomWalk", 0);
        s2d.addChild(groom);
        groom.setCenterRatio(0.5, 1.0); // bottom center pivot
        groom.setPos(250, 450);
        groom.scale(1.5);
        groom.a.play("groomWalk");

        // 2. Flipped Groom (facing opposite direction without anchor jump)
        groomFlipped = monstersLib.h_get("groomWalk", 0);
        s2d.addChild(groomFlipped);
        groomFlipped.setCenterRatio(0.5, 1.0);
        groomFlipped.setPos(450, 450);
        groomFlipped.scaleX = -1.5;
        groomFlipped.scaleY = 1.5;
        groomFlipped.a.play("groomWalk");

        // 3. Floating Ghost
        ghost = monstersLib.h_get("ghostMaskIdle", 0);
        s2d.addChild(ghost);
        ghost.setCenterRatio(0.5, 0.5);
        ghost.setPos(650, 300);
        ghost.scale(1.2);
        ghost.colorize(0x66FFCC, 0.85);
        ghost.a.play("ghostMaskIdle");

        // 4. Tilesheet Logo
        if (tilesLib.exists("logo")) {
            logo = tilesLib.h_get("logo", 0);
            s2d.addChild(logo);
            logo.setCenterRatio(0.5, 0.5);
            logo.setPos(450, 100);
            logo.scale(0.8);
        }

        Sys.println("[HSpriteSmoke] Sprites created and added to scene.");
    }

    override function update(dt:Float) {
        super.update(dt);
        frameCount++;

        if (monstersLib != null)
            monstersLib.updateChildren();
        if (tilesLib != null)
            tilesLib.updateChildren();

        // Slight hovering motion for the ghost
        if (ghost != null) {
            ghost.y = 300 + Math.sin(frameCount * 0.1) * 15;
        }

        if (frameCount >= 60) {
            Sys.println('[HSpriteSmoke] Test executed $frameCount frames successfully.');
            Sys.exit(0);
        }
    }

    public static function main() {
        new HSpriteSmoke();
    }
}
