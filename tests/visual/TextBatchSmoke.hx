package tests.visual;

import h2d.Object;
import h2d.Bitmap;
import h2d.Text;
import h2d.SpriteBatch;
import h2d.TextBatchElement;
import h2d.Tile;
import mh.assets.AssetCatalog;

class TextBatchSmoke extends Object {
    var frameCount:Int = 0;
    var batchTiny:SpriteBatch;
    var batchLarge:SpriteBatch;

    var t1:TextBatchElement;
    var t2:TextBatchElement;
    var t3:TextBatchElement;

    public function new(parent:Object) {
        super(parent);
        initView();
    }

    function initView():Void {
        Sys.println("[TextBatchSmoke] Initializing TextBatchSmoke test...");
        AssetCatalog.init();

        var fontTiny = AssetCatalog.getFont("small");
        var fontLarge = AssetCatalog.getFont("large");

        // Background
        var bg = new Bitmap(Tile.fromColor(0x221133), this);
        bg.width = 1024;
        bg.height = 768;

        // Batches for fonts
        batchTiny = new SpriteBatch(fontTiny.tile, this);
        batchLarge = new SpriteBatch(fontLarge.tile, this);

        // Header
        t1 = new TextBatchElement(fontLarge, batchLarge);
        t1.textColor = 0xFFEE44;
        t1.text = "Monster Hotel - TextBatchElement Smoke Test";
        t1.setScale(0.8);
        t1.setPos(40, 30);

        // Accents and international characters
        t2 = new TextBatchElement(fontTiny, batchTiny);
        t2.textColor = 0xFFFFFF;
        t2.text = "Accents test: Hôtel de monstres, été, cœur, Noël & 100€ !";
        t2.setScale(0.8);
        t2.setPos(40, 100);

        // Multiline and color testing
        t3 = new TextBatchElement(fontTiny, batchTiny);
        t3.textColor = 0x55EEFF;
        t3.text = "Ligne 1: 123456 Or\nLigne 2: 789 Gemmes\nLigne 3: File d'attente prête";
        t3.setScale(0.8);
        t3.setPos(40, 160);

        Sys.println('[TextBatchSmoke] t1 textWidth: ${t1.textWidth}, textHeight: ${t1.textHeight}');
        Sys.println('[TextBatchSmoke] t2 textWidth: ${t2.textWidth}, textHeight: ${t2.textHeight}');
        Sys.println('[TextBatchSmoke] t3 textWidth: ${t3.textWidth}, textHeight: ${t3.textHeight}');
    }

    public function update(dt:Float):Void {
        frameCount++;

        #if auto_exit
        if (frameCount == 10) {
            Sys.println("[TextBatchSmoke Auto] Step 1: Testing text mutation and repositioning...");
            t2.text = "Texte modifié avec succès !";
            t2.setPos(50, 110);
            t2.textColor = 0x88FFAA;
        } else if (frameCount == 20) {
            Sys.println("[TextBatchSmoke Auto] Step 2: Testing alpha fading...");
            t3.alpha = 0.5;
        } else if (frameCount == 30) {
            Sys.println("[TextBatchSmoke Auto] Step 3: Testing disposal...");
            t3.dispose();
        } else if (frameCount >= 40) {
            Sys.println("[TextBatchSmoke Auto] TextBatchSmoke completed successfully, exiting.");
            hxd.System.exit();
        }
        #end
    }

    static function main() {
        new TextBatchApp();
    }
}

class TextBatchApp extends hxd.App {
    var smoke:TextBatchSmoke;

    override function init() {
        s2d.scaleMode = Resize;
        smoke = new TextBatchSmoke(s2d);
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
