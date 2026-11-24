package tests.visual;

import hxd.App;
import mh.assets.AssetCatalog;
import mh.render.BatchOrder;
import mh.render.CompatBatch;
import mt.deepnight.slb.BLib;
import mt.deepnight.slb.HSpriteBE;

class BatchSpriteSmoke extends App {
    var lib : BLib;
    var batch : CompatBatch;

    var bgGhost : HSpriteBE;
    var midGroom : HSpriteBE;
    var fgGroom : HSpriteBE;

    var frameCount : Int = 0;

    override function init() {
        super.init();
        Sys.println("[BatchSpriteSmoke] Initializing BatchSpriteSmoke...");

        AssetCatalog.init();
        lib = BLib.fromCatalog("monsters0");

        batch = new CompatBatch(lib.tile, s2d);

        // 1. Background ghost with priority -10
        bgGhost = lib.hbe_get(batch, "ghostMaskIdle", 0);
        bgGhost.setCenterRatio(0.5, 0.5);
        bgGhost.setPos(400, 300);
        bgGhost.scale(2.5);
        bgGhost.changePriority(-10);
        bgGhost.colorize(0x4488FF, 0.6);
        bgGhost.a.play("ghostMaskIdle");

        // 2. Middle walking groom with priority 0
        midGroom = lib.hbe_get(batch, "groomWalk", 0);
        midGroom.setCenterRatio(0.5, 0.5);
        midGroom.setPos(380, 320);
        midGroom.scale(1.5);
        midGroom.changePriority(0);
        midGroom.a.play("groomWalk");

        // 3. Foreground walking groom with priority 10
        fgGroom = lib.hbe_get(batch, "groomWalk", 0);
        fgGroom.setCenterRatio(0.5, 0.5);
        fgGroom.setPos(430, 340);
        fgGroom.scale(1.2);
        fgGroom.changePriority(10);
        fgGroom.colorize(0xFFCC88, 1.0);
        fgGroom.a.play("groomWalk");

        if (!BatchOrder.verifyOrder(batch)) {
            throw "Initial batch ordering verification failed!";
        }

        Sys.println('[BatchSpriteSmoke] Initialized 3 batched elements (priorities: ${bgGhost.priority}, ${midGroom.priority}, ${fgGroom.priority}).');
    }

    override function update(dt:Float) {
        super.update(dt);
        frameCount++;

        if (lib != null)
            lib.updateChildren();

        // Rotate middle groom slowly
        if (midGroom != null) {
            midGroom.rotation += 0.02;
        }

        // At frame 30, dynamically swap priorities: bring bgGhost to front (priority 20)
        if (frameCount == 30) {
            Sys.println("[BatchSpriteSmoke] Dynamically changing bgGhost priority from -10 to 20 (bringing to front)...");
            bgGhost.changePriority(20);
            if (!BatchOrder.verifyOrder(batch)) {
                throw "BatchOrder verification failed after dynamic priority change!";
            }
        }

        if (frameCount >= 60) {
            Sys.println('[BatchSpriteSmoke] Smoke test passed successfully after $frameCount frames.');
            Sys.exit(0);
        }
    }

    public static function main() {
        new BatchSpriteSmoke();
    }
}
