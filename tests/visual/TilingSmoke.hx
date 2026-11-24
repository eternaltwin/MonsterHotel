package tests.visual;

import hxd.App;
import mh.assets.AssetCatalog;
import mh.input.PointerInput;
import mh.render.CompatBatch;
import mt.deepnight.slb.BLib;
import TiledTexture;
import Viewport;

class TilingSmoke extends App {
    var lib : BLib;
    var batch : CompatBatch;
    var tiledTex : TiledTexture;
    var tiledTexForeground : TiledTexture;
    var viewport : Viewport;
    var pointerInput : PointerInput;

    var frameCount : Int = 0;
    var assertionsPassed : Bool = false;

    override function init() {
        super.init();
        Sys.println("[TilingSmoke] Initializing TilingSmoke test...");

        engine.backgroundColor = 0xFF14141E;

        // 1. Initialize AssetCatalog and load atlas
        AssetCatalog.init();
        lib = BLib.fromCatalog("monsters0");
        if (lib == null || lib.tile == null) {
            throw "Failed to load BLib atlas monsters0";
        }

        // 2. Setup CompatBatch
        batch = new CompatBatch(lib.tile, s2d);

        // 3. Setup TiledTexture
        tiledTex = new TiledTexture(batch, lib, 50, 50, 400, 300);
        tiledTex.fill("ghostMaskIdle", 0, 0.5, 0.9);

        if (tiledTex.elements.length <= 1) {
            throw "TiledTexture should generate multiple repeated tile elements";
        }

        var initialCount = tiledTex.elements.length;
        Sys.println('[TilingSmoke] TiledTexture generated $initialCount elements.');

        // Test priority change
        tiledTex.setPriority(5);
        for (e in tiledTex.elements) {
            if (Std.isOfType(e, CompatBatchElement)) {
                var ce:CompatBatchElement = cast e;
                if (ce.priority != 5) throw "TiledTexture setPriority failed";
            }
        }

        // 4. Setup second TiledTexture with different dimensions and priority
        tiledTexForeground = new TiledTexture(batch, lib, 200, 150, 300, 200);
        tiledTexForeground.setPriority(10);
        tiledTexForeground.fill("groomWalk", 0, 0.4, 0.8);

        // 5. Setup Viewport and PointerInput
        viewport = new Viewport();
        pointerInput = new PointerInput();
        viewport.attachPointerInput(pointerInput);
        viewport.setBounds(0, 0, 2000, 2000);
        viewport.x = 250;
        viewport.y = 200;

        // Test zoom delta
        var prevZoom = viewport.getZoom();
        viewport.deltaZoom(0.2);
        if (viewport.userZoom <= prevZoom) {
            throw "deltaZoom should increase userZoom";
        }

        // Test pointer drag simulation
        var oldCamX = viewport.x;
        var oldCamY = viewport.y;
        pointerInput.simulateDown(0, 300, 300);
        pointerInput.simulateMove(0, 350, 340);
        pointerInput.simulateUp(0, 350, 340);

        if (viewport.x == oldCamX && viewport.y == oldCamY) {
            throw "Pointer drag should have shifted viewport x/y";
        }

        // Test pointer wheel simulation
        var zoomBeforeWheel = viewport.userZoom;
        pointerInput.simulateWheel(1.0, 300, 300);
        if (viewport.userZoom == zoomBeforeWheel) {
            throw "Pointer wheel should have altered viewport userZoom";
        }

        // Test pointer pinch simulation
        var zoomBeforePinch = viewport.userZoom;
        pointerInput.simulateDown(0, 200, 200);
        pointerInput.simulateDown(1, 300, 200);
        pointerInput.simulateMove(1, 400, 200);
        pointerInput.simulateUp(1, 400, 200);
        pointerInput.simulateUp(0, 200, 200);

        if (viewport.userZoom == zoomBeforePinch) {
            throw "Pointer pinch should have altered viewport userZoom";
        }

        // Test focus tween
        viewport.focus(400, 350, 200);

        assertionsPassed = true;
        Sys.println("[TilingSmoke] Initial assertions for TiledTexture and Viewport passed.");
    }

    override function update(dt:Float) {
        super.update(dt);
        frameCount++;

        if (viewport != null) {
            viewport.update();

            // Apply camera view to scene
            var zoom = viewport.getZoom();
            s2d.setScale(zoom);
            s2d.x = -viewport.x * zoom + s2d.width * 0.5;
            s2d.y = -viewport.y * zoom + s2d.height * 0.5;
        }

        #if auto_exit
        if (frameCount >= 60) {
            if (!assertionsPassed) {
                Sys.println("FAIL: TilingSmoke assertions not verified.");
                Sys.exit(1);
            }
            // Verify disposal
            tiledTex.dispose();
            tiledTexForeground.dispose();
            viewport.destroy();

            Sys.println('[TilingSmoke] Smoke test passed successfully after $frameCount frames.');
            hxd.System.exit();
        }
        #end
    }

    public static function main() {
        new TilingSmoke();
    }
}
