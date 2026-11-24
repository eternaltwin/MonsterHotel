package tests.visual;

class TestWindowRender extends hxd.App {
    var frame:Int = 0;
    var checked:Bool = false;

    var startTime:Float = 0;

    override function init() {
        startTime = haxe.Timer.stamp();
        Sys.println("[TestWindowRender] init started");
        engine.backgroundColor = 0xFF00FF00; // Bright Green

        var redTile = h2d.Tile.fromColor(0xFFFF0000, 200, 200);
        var bmp = new h2d.Bitmap(redTile, s2d);
        bmp.x = 100;
        bmp.y = 100;

        var g = new h2d.Graphics(s2d);
        g.beginFill(0x0000FF);
        g.drawRect(350, 100, 200, 200);
        g.endFill();

        Sys.println("[TestWindowRender] init completed with green background, red square, blue square.");
    }

    override function render(e:h3d.Engine) {
        super.render(e);
        if (!checked && frame >= 5) {
            checked = true;
            try {
                var target = s2d.captureBitmap();
                var pix = target.tile.getTexture().capturePixels();
                Sys.println('[TestRender] captureBitmap size: ' + pix.width + 'x' + pix.height);
                var redPixel = pix.getPixel(150, 150);
                var bgPixel = pix.getPixel(10, 10);
                var bluePixel = pix.getPixel(400, 150);
                Sys.println('[TestRender] Pixel at red (150,150): 0x' + StringTools.hex(redPixel, 8));
                Sys.println('[TestRender] Pixel at bg (10,10): 0x' + StringTools.hex(bgPixel, 8));
                Sys.println('[TestRender] Pixel at blue (400,150): 0x' + StringTools.hex(bluePixel, 8));
                
                // Also save PNG
                var pngBytes = pix.toPNG();
                sys.io.File.saveBytes("scratch/test_render_fbo.png", pngBytes);
                Sys.println('[TestRender] Saved scratch/test_render_fbo.png successfully (' + pngBytes.length + ' bytes)');
            } catch (err:Dynamic) {
                Sys.println('[TestRender] captureBitmap error: ' + err);
            }
        }
    }

    override function update(dt:Float) {
        frame++;
        if (haxe.Timer.stamp() - startTime > 10.0) {
            hxd.System.exit();
        }
    }

    static function main() {
        new TestWindowRender();
    }
}
