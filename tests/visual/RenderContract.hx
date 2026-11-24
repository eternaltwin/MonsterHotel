package tests.visual;

import com.Protocol;
import h2d.SpriteBatch;
import h2d.TextBatchElement;

/** Runs against real Heaps glyphs and historical atlases, without loading a game/save. */
class RenderContract extends hxd.App {
    var failures = 0;
    var assertions = 0;
    var frames = 0;
    var reference:h2d.Text;
    var sample:TextBatchElement;
    var sampleBatch:SpriteBatch;

    function check(ok:Bool, message:String) {
        assertions++;
        if (!ok) failures++;
        Sys.println((ok ? "PASS " : "FAIL ") + message);
    }

    function near(a:Float, b:Float):Bool return Math.abs(a - b) < 0.0001;
    function glyphs(batch:SpriteBatch) return [for (e in batch.getElements()) e];

    override function init() {
        hxd.Res.initLocal();
        Assets.init();
        testGroup();
        testNativeDispose();
        testShadow();
        testLayout();
        testIcons();
        reference = new h2d.Text(Assets.fontHuge, s2d);
        reference.text = "AV Ééàçœ €\nOmbre";
        reference.setPosition(30,30);
        reference.setScale(0.75);
        reference.textColor = 0xffdd88;
        reference.alpha = 0.8;
        reference.dropShadow = {color:0x2266aa,alpha:0.6,dx:3,dy:4};
        sampleBatch = new SpriteBatch(Assets.fontHuge.tile, s2d);
        sample = new TextBatchElement(Assets.fontHuge, sampleBatch);
        sample.text = reference.text;
        sample.setPos(30,30);
        sample.setScale(0.75);
        sample.textColor = reference.textColor;
        sample.alpha = reference.alpha;
        sample.dropShadow = reference.dropShadow;
        sampleBatch.visible = false;
    }

    function testGroup() {
        var batch = new SpriteBatch(Assets.fontHuge.tile);
        var element = batch.alloc(Assets.fontHuge.getChar(65).t);
        element.x = 5; element.y = 7;
        var text = new TextBatchElement(Assets.fontHuge,batch);
        text.text = "A"; text.setPos(5,7);
        var drawable = Assets.tiles.h_get("moneyGem");
        drawable.setPosition(5,7);
        var group = new BatchGroup(batch,batch);
        group.add(element,text,drawable);
        group.setPos(10,20);
        check(element.x == 15 && element.y == 27, "group moves batch element once");
        check(text.x == 15 && text.y == 27, "group moves text once");
        check(drawable.x == 15 && drawable.y == 27, "group moves drawable once");
        group.setPos(10,20);
        group.x = -2; group.y = 3;
        check(element.x == 3 && element.y == 10 && text.x == 3 && drawable.y == 10,
            "group repeat and independent setters preserve local positions");
        group.dispose();
        check(glyphs(batch).length == 0, "group dispose removes text and batch elements");
        check(drawable.destroyed && drawable.a == null && drawable.lib == null,
            "group dispose releases sprite library and animation");
        batch.remove();
    }

    function testNativeDispose() {
        for (removeOne in [false,true]) {
            var group = new BatchGroup(null,null);
            var bitmap = new h2d.Bitmap(Assets.fontHuge.getChar(65).t,s2d);
            group.add(bitmap);
            try {
                if (removeOne) group.remove(null,null,bitmap); else group.dispose();
                check(bitmap.parent == null, 'native Bitmap detaches (removeOne=$removeOne)');
            } catch (error:Dynamic) {
                check(false, 'native Bitmap cleanup throws (removeOne=$removeOne): $error');
                bitmap.remove();
            }
        }
    }

    function testShadow() {
        var batch = new SpriteBatch(Assets.fontHuge.tile);
        var t = new TextBatchElement(Assets.fontHuge,batch);
        t.text = "AV";
        var width = t.textWidth, height = t.textHeight;
        t.dropShadow = {color:0x224466,alpha:0.5,dx:2,dy:3};
        var es = glyphs(batch);
        check(es.length == 4, "shadow assignment emits glyphs immediately");
        check(t.textWidth == width && t.textHeight == height, "shadow preserves text metrics");
        if (es.length == 4) {
            check(near(es[0].r,0x22/255) && near(es[1].b,0x66/255) && es[2].r == 1,
                "all shadow glyphs precede all foreground glyphs");
            t.alpha = 0.4;
            t.textColor = 0xff8800;
            check(near(es[0].alpha,0.2) && near(es[2].alpha,0.4), "shadow alpha multiplies text alpha");
            check(near(es[0].r,0x22/255) && near(es[2].g,0x88/255), "text color preserves shadow tint");
            t.visible = false;
            check(!es[0].visible && !es[3].visible, "visibility includes shadow");
            t.visible = true;
            t.setPos(10,20); t.setScale(2); t.scale(0.5);
            t.scaleX = 1.5; t.scaleY = 0.75;
            check(glyphs(batch)[0] == es[0] && glyphs(batch)[2] == es[2], "position and scale reuse glyphs");
            check(near(es[0].x-es[2].x,3) && near(es[0].y-es[2].y,2.25), "shadow offset follows nonuniform scale");
            check(es[2].x == 10 && es[2].y == 20 && es[2].scaleX == 1.5 && es[2].scaleY == 0.75,
                "position and scale update foreground");
            check(t.textWidth == width && t.textHeight == height, "scale preserves unscaled metrics");
        }
        t.dropShadow = null;
        check(glyphs(batch).length == 2, "removing shadow preserves foreground");
        t.text = "";
        t.dropShadow = {color:0,alpha:1,dx:1,dy:1};
        check(glyphs(batch).length == 0, "empty text creates no shadow");
        t.text = "A";
        check(glyphs(batch).length == 2, "text assigned after shadow emits both layers");
        t.dispose(); t.dispose(); t.text = "B"; t.setScale(2);
        check(glyphs(batch).length == 0 && t.sp == null, "dispose is idempotent and prevents resurrection");
        batch.remove();
    }

    function testLayout() {
        var font = Assets.fontHuge;
        var batch = new SpriteBatch(font.tile);
        var t = new TextBatchElement(font,batch);
        var native = new h2d.Text(font);
        for (value in ["AVATAR", "Ééàçœ € ¥", "a\u00a0b c", "a\nb\n", "a\r\nb", "\u6f22\u5b57"])
            for (limit in ([null,130.0]:Array<Null<Float>>)) {
                native.text = value; native.maxWidth = limit;
                t.text = value; t.maxWidth = limit;
                check(near(t.textWidth,native.textWidth) && near(t.textHeight,native.textHeight),
                    'native metrics for ${haxe.Json.stringify(value)}, maxWidth=$limit');
            }
        var kerned = font.clone();
        kerned.getChar(86).addKerning(65,-7);
        var kerningBatch = new SpriteBatch(kerned.tile);
        var kt = new TextBatchElement(kerned,kerningBatch);
        kt.text = "AV";
        var expected = kerned.getChar(65).width - 7;
        check(near(glyphs(kerningBatch)[1].x,expected), "glyph position applies pair kerning");
        check(near(kt.textWidth,expected+kerned.getChar(86).width), "metrics include pair kerning");
        t.dispose(); kt.dispose(); native.remove(); batch.remove(); kerningBatch.remove();
    }

    function testIcons() {
        var items:Array<{item:Item,id:String,custom:Bool}> = [
            {item:I_Bath(1),id:"bath",custom:true}, {item:I_Bed(1),id:"bed",custom:true},
            {item:I_Ceil(1),id:"ceil",custom:true}, {item:I_Furn(1),id:"furn",custom:true},
            {item:I_Wall(1),id:"wall",custom:true}, {item:I_Heat,id:"iconHeat",custom:false},
            {item:I_Cold,id:"iconCold",custom:false}, {item:I_Odor,id:"iconOdor",custom:false},
            {item:I_Noise,id:"iconNoise",custom:false}, {item:I_Light,id:"iconMoonlight",custom:false},
            {item:I_Gem,id:"moneyGem",custom:false}
        ];
        for (entry in items) {
            var icon:Null<mt.deepnight.slb.HSprite> = Assets.getItemHSprite(entry.item,100,0.5,0.75);
            check(icon != null, 'reward icon exists: ${entry.item}');
            if (icon == null) continue;
            check(icon.lib == (entry.custom ? Assets.custo0 : Assets.tiles) && icon.groupName == entry.id
                && icon.frame == (entry.custom ? 1 : 0), 'historical atlas/group/frame: ${entry.item}');
            check(icon.smooth == true && icon.pivot.centerFactorX == 0.5 && icon.pivot.centerFactorY == 0.75,
                'reward filter and pivot: ${entry.item}');
            check(near(Math.max(icon.width,icon.height),100), 'reward constraintSize: ${entry.item}');
            icon.dispose();
        }
        for (item in [I_Money(12),I_Color("red"),I_Texture(0),I_LunchBoxAll,I_LunchBoxCusto,I_EventGift(I_Gem)])
            check(Assets.getItemHSprite(item,100) == null, 'unsupported legacy reward remains null: $item');
    }

    override function render(engine:h3d.Engine) {
        super.render(engine);
        if (++frames < 2) return;
        var a = s2d.captureBitmap();
        var expected = a.tile.getTexture().capturePixels();
        reference.visible = false; sampleBatch.visible = true;
        var b = s2d.captureBitmap();
        var actual = b.tile.getTexture().capturePixels();
        var different = 0;
        for (y in 0...expected.height) for (x in 0...expected.width)
            if (expected.getPixel(x,y) != actual.getPixel(x,y)) different++;
        check(different == 0, 'native/batch raster parity with shadow ($different different pixels)');
        sys.io.File.saveBytes("out/patch-client-render/native.png",expected.toPNG());
        sys.io.File.saveBytes("out/patch-client-render/batched.png",actual.toPNG());
        a.tile.getTexture().dispose(); a.remove(); b.tile.getTexture().dispose(); b.remove();
        Sys.println('RENDER CONTRACT COMPLETE assertions=$assertions failures=$failures');
        Sys.exit(failures == 0 ? 0 : 1);
    }

    static function main() new RenderContract();
}
