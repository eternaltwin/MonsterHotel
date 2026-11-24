package tests;

import sys.FileSystem;
import sys.io.File;
import mh.assets.Atlas;
import mh.assets.AtlasParser;

class AtlasTest {
    static function main() {
        Sys.println("Running AtlasTest...");

        testTilesheet1();
        testMonsters0();
        testBorderFrames();
        testOutOfBoundsRejection();
        testMissingFramesExplicitError();
        testManifestCoherence();

        Sys.println("All AtlasTest assertions passed successfully!");
    }

    static function assert(cond:Bool, msg:String) {
        if (!cond) {
            throw 'Assertion failed: $msg';
        }
    }

    static function testTilesheet1() {
        Sys.println(" - Testing tilesheet1.xml parsing...");
        var xmlContent = File.getContent("res/atlas/tilesheet1.xml");
        var atlas = AtlasParser.parse(xmlContent, 2048, 2048);

        assert(atlas.imagePath == "tilesheet1.png", "imagePath matches");
        assert(atlas.imageWidth == 2048, "imageWidth matches");
        assert(atlas.imageHeight == 2048, "imageHeight matches");

        // Test logo frame
        var logo = atlas.getFrame("logo");
        assert(logo != null, "Logo frame exists");
        assert(logo.x == 2, 'Logo x is 2, got ${logo.x}');
        assert(logo.y == 2, 'Logo y is 2, got ${logo.y}');
        assert(logo.width == 1120, 'Logo width is 1120, got ${logo.width}');
        assert(logo.height == 333, 'Logo height is 333, got ${logo.height}');
        assert(logo.frameX == -74, 'Logo frameX is -74, got ${logo.frameX}');
        assert(logo.frameY == -42, 'Logo frameY is -42, got ${logo.frameY}');
        assert(logo.frameWidth == 1280, 'Logo frameWidth is 1280, got ${logo.frameWidth}');
        assert(logo.frameHeight == 400, 'Logo frameHeight is 400, got ${logo.frameHeight}');
        assert(logo.originalWidth == 1280, "originalWidth equals frameWidth");
        assert(logo.originalHeight == 400, "originalHeight equals frameHeight");

        // Test btnConsortium sequence (2 frames)
        var btnFrames = atlas.getFrames("btnConsortium");
        assert(btnFrames.length == 2, 'btnConsortium has 2 frames, got ${btnFrames.length}');
        assert(btnFrames[0].frameX == -7 && btnFrames[0].frameY == -6, "btnConsortium frame 0 trim");
        assert(btnFrames[1].frameX == -7 && btnFrames[1].frameY == -6, "btnConsortium frame 1 trim");
        assert(atlas.getFrame("btnConsortium", 0) == btnFrames[0], "getFrame with index 0");
        assert(atlas.getFrame("btnConsortium", 1) == btnFrames[1], "getFrame with index 1");

        // Test single frames without trim
        var banner = atlas.getFrame("bannerBlue");
        assert(banner.width == 128 && banner.height == 128, "bannerBlue dimensions");
        assert(banner.frameWidth == 132 && banner.frameHeight == 132, "bannerBlue frameWidth/Height");
    }

    static function testMonsters0() {
        Sys.println(" - Testing monsters0.hd.xml parsing (groom and ghost)...");
        var xmlContent = File.getContent("res/atlas/monsters0.hd.xml");
        var atlas = AtlasParser.parse(xmlContent, 2048, 2048);

        // Test groomWalk animation sequence
        var groomWalkFrames = atlas.getFrames("groomWalk");
        assert(groomWalkFrames.length == 26, 'groomWalk has 26 frames, got ${groomWalkFrames.length}');

        // Verify sequence order
        for (i in 0...groomWalkFrames.length) {
            var f = groomWalkFrames[i];
            assert(f.index == i, 'groomWalk frame $i index matches ($f.index)');
            assert(atlas.getFrame("groomWalk", i) == f, 'getFrame("groomWalk", $i) matches');
            assert(f.originalWidth == 150 && f.originalHeight == 200, "groomWalk original size is 150x200");
        }

        // Test ghostMaskIdle animation sequence (with duplicates preserved)
        var ghostFrames = atlas.getFrames("ghostMaskIdle");
        assert(ghostFrames.length == 14, 'ghostMaskIdle has 14 frames, got ${ghostFrames.length}');

        // In monsters0.hd.xml, frame 0 and frame 1 share identical rect (1351, 825, 97, 132)
        // Both frames MUST be preserved in order without deduplication
        var f0 = ghostFrames[0];
        var f1 = ghostFrames[1];
        assert(f0.x == 1351 && f0.y == 825, "ghostMaskIdle f0 coordinates");
        assert(f1.x == 1351 && f1.y == 825, "ghostMaskIdle f1 coordinates (duplicate preserved)");
        assert(f0.width == f1.width && f0.height == f1.height, "ghostMaskIdle dimensions identical");
        assert(f0.index == 0 && f1.index == 1, "ghostMaskIdle sequential indices preserved");

        // Test monsterBomb
        var bombFrames = atlas.getFrames("monsterBombWalk");
        assert(bombFrames.length == 20, 'monsterBombWalk has 20 frames, got ${bombFrames.length}');
        assert(atlas.hasFrame("monsterBomb"), "monsterBomb frame exists");
    }

    static function testBorderFrames() {
        Sys.println(" - Testing frames touching borders...");
        var xml = '<?xml version="1.0" encoding="UTF-8"?>
        <TextureAtlas imagePath="test.png">
            <SubTexture name="topLeft" x="0" y="0" width="100" height="100" />
            <SubTexture name="bottomRight" x="1948" y="1948" width="100" height="100" />
            <SubTexture name="fullWidth" x="0" y="50" width="2048" height="50" />
            <SubTexture name="fullHeight" x="50" y="0" width="50" height="2048" />
        </TextureAtlas>';

        var atlas = AtlasParser.parse(xml, 2048, 2048);
        assert(atlas.getFrame("topLeft").x == 0, "Top-left border frame accepted");
        assert(atlas.getFrame("bottomRight").x + atlas.getFrame("bottomRight").width == 2048, "Bottom-right border frame accepted");
        assert(atlas.getFrame("fullWidth").width == 2048, "Full width border frame accepted");
        assert(atlas.getFrame("fullHeight").height == 2048, "Full height border frame accepted");
    }

    static function testOutOfBoundsRejection() {
        Sys.println(" - Testing out of bounds rejection...");

        // Exceeds width
        var xmlExceedWidth = '<?xml version="1.0"?>
        <TextureAtlas imagePath="test.png">
            <SubTexture name="bad" x="2000" y="0" width="100" height="100" />
        </TextureAtlas>';

        var threw = false;
        try {
            AtlasParser.parse(xmlExceedWidth, 2048, 2048);
        } catch (e:Dynamic) {
            threw = true;
        }
        assert(threw, "Rejects SubTexture exceeding width");

        // Exceeds height
        var xmlExceedHeight = '<?xml version="1.0"?>
        <TextureAtlas imagePath="test.png">
            <SubTexture name="bad" x="0" y="2000" width="100" height="100" />
        </TextureAtlas>';

        threw = false;
        try {
            AtlasParser.parse(xmlExceedHeight, 2048, 2048);
        } catch (e:Dynamic) {
            threw = true;
        }
        assert(threw, "Rejects SubTexture exceeding height");

        // Negative coordinate
        var xmlNegative = '<?xml version="1.0"?>
        <TextureAtlas imagePath="test.png">
            <SubTexture name="bad" x="-5" y="0" width="50" height="50" />
        </TextureAtlas>';

        threw = false;
        try {
            AtlasParser.parse(xmlNegative, 2048, 2048);
        } catch (e:Dynamic) {
            threw = true;
        }
        assert(threw, "Rejects negative coordinates");

        // Zero dimension
        var xmlZeroDim = '<?xml version="1.0"?>
        <TextureAtlas imagePath="test.png">
            <SubTexture name="bad" x="0" y="0" width="0" height="50" />
        </TextureAtlas>';

        threw = false;
        try {
            AtlasParser.parse(xmlZeroDim, 2048, 2048);
        } catch (e:Dynamic) {
            threw = true;
        }
        assert(threw, "Rejects zero width");
    }

    static function testMissingFramesExplicitError() {
        Sys.println(" - Testing explicit error on missing frames...");
        var xml = '<?xml version="1.0"?>
        <TextureAtlas imagePath="test.png">
            <SubTexture name="item_0000" x="0" y="0" width="50" height="50" />
        </TextureAtlas>';

        var atlas = AtlasParser.parse(xml, 1024, 1024);

        var threw = false;
        try {
            atlas.getFrame("nonExistent");
        } catch (e:Dynamic) {
            threw = true;
        }
        assert(threw, "Throws on non-existent frame");

        threw = false;
        try {
            atlas.getFrame("item", 5);
        } catch (e:Dynamic) {
            threw = true;
        }
        assert(threw, "Throws on frame index out of bounds");
    }

    static function testManifestCoherence() {
        Sys.println(" - Testing manifest.json coherence with atlases...");
        var manifestContent = File.getContent("res/manifest.json");
        if (manifestContent.charCodeAt(0) == 0xFEFF) {
            manifestContent = manifestContent.substr(1);
        }
        var manifest:Dynamic = haxe.Json.parse(manifestContent);
        var atlases:Array<Dynamic> = manifest.atlases;
        assert(atlases != null && atlases.length == 10, 'Manifest contains 10 atlases, got ${atlases.length}');

        for (a in atlases) {
            assert(FileSystem.exists(a.imagePath), 'Atlas image exists: ${a.imagePath}');
            assert(FileSystem.exists(a.xmlPath), 'Atlas xml exists: ${a.xmlPath}');
            var xmlData = File.getContent(a.xmlPath);
            var parsed = AtlasParser.parse(xmlData, a.width, a.height);
            assert(parsed != null, 'Atlas ${a.alias} parsed successfully');
            assert(parsed.getAllFrames().length > 0, 'Atlas ${a.alias} has frames');
        }
    }
}
