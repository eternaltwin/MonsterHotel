package tests;

import hxd.App;
import mh.assets.AssetCatalog;
import mh.render.BatchOrder;
import mh.render.CompatBatch;
import mt.deepnight.slb.BLib;
import mt.deepnight.slb.HSprite;
import mt.deepnight.slb.HSpriteBE;

class BLibTest extends App {
    var lib : BLib;
    var tilesLib : BLib;
    var batch : CompatBatch;
    var standaloneSprite : HSprite;
    var batchedSprite1 : HSpriteBE;
    var batchedSprite2 : HSpriteBE;
    var frameCount : Int = 0;
    var passedAssertions : Int = 0;

    function assert(cond:Bool, msg:String):Void {
        if (!cond) {
            throw "Assertion failed in BLibTest: " + msg;
        }
        passedAssertions++;
    }

    override function init() {
        super.init();
        Sys.println("[BLibTest] Initializing BLibTest...");

        // 1. Initialize AssetCatalog
        AssetCatalog.init();
        assert(AssetCatalog.isInitialized, "AssetCatalog initialized");

        // 2. Load BLib from catalog
        lib = BLib.fromCatalog("monsters0");
        assert(lib != null, "BLib monsters0 created");
        assert(lib.tile != null, "BLib tile is non-null");
        assert(lib.exists("groomWalk"), "groomWalk exists in monsters0");
        assert(lib.exists("ghostMaskIdle"), "ghostMaskIdle exists in monsters0");

        tilesLib = BLib.fromCatalog("tilesheet1");
        assert(tilesLib != null, "BLib tilesheet1 created");
        assert(tilesLib.exists("logo"), "logo exists in tilesheet1");

        // 3. Inspect frame data and tiles
        var group = lib.getGroup("groomWalk");
        assert(group != null, "groomWalk group found");
        assert(group.frames.length == 26, 'groomWalk frames length == 26 (got ${group.frames.length})');

        var fd0 = lib.getFrameData("groomWalk", 0);
        assert(fd0 != null, "FrameData 0 found");
        assert(fd0.wid > 0 && fd0.hei > 0, "Frame dimensions positive");

        var tile = lib.getTile("groomWalk", 0, 0.5, 0.5);
        assert(tile != null, "Tile obtained from BLib");

        // 4. Test HSprite standalone creation
        standaloneSprite = lib.h_get("groomWalk", 0);
        s2d.addChild(standaloneSprite);
        standaloneSprite.setCenterRatio(0.5, 0.5);
        standaloneSprite.scale(1.5);
        standaloneSprite.setPos(200, 300);
        standaloneSprite.a.play("groomWalk");
        assert(standaloneSprite.isReady(), "HSprite is ready");
        assert(standaloneSprite.a.isPlayingAnim("groomWalk"), "HSprite is playing groomWalk");

        // 5. Test CompatBatch and HSpriteBE
        batch = new CompatBatch(lib.tile, s2d);
        assert(batch.hasRotationScale, "batch.hasRotationScale enabled");
        assert(!batch.hasUpdate, "batch.hasUpdate disabled to avoid double update");

        batchedSprite1 = lib.hbe_get(batch, "ghostMaskIdle", 0);
        batchedSprite1.setCenterRatio(0.5, 0.5);
        batchedSprite1.setPos(450, 300);
        batchedSprite1.changePriority(10);
        batchedSprite1.colorize(0x80FFFF, 0.9);

        batchedSprite2 = lib.hbe_get(batch, "groomWalk", 0);
        batchedSprite2.setCenterRatio(0.5, 0.5);
        batchedSprite2.setPos(650, 300);
        batchedSprite2.changePriority(-5);
        batchedSprite2.scale(1.2);
        batchedSprite2.a.play("groomWalk");

        assert(batch.count() == 2, "Batch count == 2");
        assert(BatchOrder.verifyOrder(batch), "BatchOrder correctly maintains priority -5 before 10");
        assert(@:privateAccess batch.first == batchedSprite2.be.inner, "batchedSprite2 (-5) is first");
        assert(@:privateAccess batch.last == batchedSprite1.be.inner, "batchedSprite1 (10) is last");

        // 6. Test priority modification
        batchedSprite2.changePriority(20);
        assert(BatchOrder.verifyOrder(batch), "BatchOrder verified after priority change");
        assert(@:privateAccess batch.first == batchedSprite1.be.inner, "batchedSprite1 (10) is now first");
        assert(@:privateAccess batch.last == batchedSprite2.be.inner, "batchedSprite2 (20) is now last");

        batchedSprite2.changePriority(-5); // Restore

        Sys.println('[BLibTest] Initial validations passed ($passedAssertions assertions). Running frames...');
    }

    override function update(dt:Float) {
        super.update(dt);
        frameCount++;

        if (lib != null) {
            lib.updateChildren();
        }

        if (frameCount == 15) {
            assert(standaloneSprite.frame > 0 || standaloneSprite.a.getAnimCursor() > 0, "Animation cursor progressed on HSprite");
            assert(batchedSprite2.frame > 0 || batchedSprite2.a.getAnimCursor() > 0, "Animation cursor progressed on HSpriteBE");
        }

        if (frameCount >= 30) {
            Sys.println('[BLibTest] Visual test completed successfully after $frameCount frames!');
            Sys.exit(0);
        }
    }

    public static function main() {
        new BLibTest();
    }
}
