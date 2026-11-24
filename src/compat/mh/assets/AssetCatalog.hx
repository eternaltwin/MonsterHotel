package mh.assets;

import h2d.Tile;
import h2d.Font;
import mh.assets.Atlas;
import mh.assets.AtlasParser;
import mh.assets.PixelMask;

/**
 * Centralized catalog for game assets:
 * - TexturePacker atlases (sharing root GPU textures across sprites)
 * - Offline BMFonts (small, large, roof)
 * - Direct background textures (paris, introCity)
 * - CPU pixel sampling masks (titleLogoMask)
 */
class AssetCatalog {
    public static var isInitialized(default, null):Bool = false;

    static var atlases:Map<String, Atlas> = new Map();
    static var rootTiles:Map<String, Tile> = new Map();
    static var directTextures:Map<String, Tile> = new Map();
    static var fonts:Map<String, Font> = new Map();
    static var masks:Map<String, PixelMask> = new Map();

    static final ATLAS_ALIASES:Map<String, String> = [
        "bg" => "bgAssets.hd",
        "bgAssets" => "bgAssets.hd",
        "bgAssets.hd" => "bgAssets.hd",
        "custo0" => "custo0.hd",
        "custo0.hd" => "custo0.hd",
        "intro" => "intro",
        "monsters0" => "monsters0.hd",
        "monsters0.hd" => "monsters0.hd",
        "monsters1" => "monsters1.hd",
        "monsters1.hd" => "monsters1.hd",
        "monsters2" => "monsters2.hd",
        "monsters2.hd" => "monsters2.hd",
        "preloader" => "preloader",
        "rooms" => "rooms0",
        "rooms0" => "rooms0",
        "tiles" => "tilesheet0",
        "tilesheet0" => "tilesheet0",
        "tiles1" => "tilesheet1",
        "tilesheet1" => "tilesheet1"
    ];

    public static function resolveAtlasName(nameOrAlias:String):String {
        if (ATLAS_ALIASES.exists(nameOrAlias)) {
            return ATLAS_ALIASES.get(nameOrAlias);
        }
        return nameOrAlias;
    }

    public static function init():Void {
        if (isInitialized) return;

        #if (heaps && sys)
        try {
            hxd.Res.initLocal();
        } catch (e:Dynamic) {
            // Already initialized
        }
        #end

        // 1. Load Atlases
        var atlasNames = [
            "bgAssets.hd", "custo0.hd", "intro", "monsters0.hd",
            "monsters1.hd", "monsters2.hd", "preloader", "rooms0",
            "tilesheet0", "tilesheet1"
        ];

        for (name in atlasNames) {
            loadAtlas(name);
        }

        // 2. Load Fonts
        loadFont("small_26", "small");
        loadFont("large_36", "large");
        loadFont("large_72", "large_72");
        loadFont("roof_72", "roof");

        // Alias standard roles
        if (fonts.exists("small_26")) fonts.set("fontTiny", fonts.get("small_26"));
        if (fonts.exists("large_36")) fonts.set("fontNormal", fonts.get("large_36"));
        if (fonts.exists("large_72")) fonts.set("fontHuge", fonts.get("large_72"));
        if (fonts.exists("roof_72")) fonts.set("fontRoof", fonts.get("roof_72"));

        // 3. Load Direct Textures
        loadDirectTexture("paris", "res/atlas/directTextures/paris.png");
        loadDirectTexture("city", "res/atlas/directTextures/introCity.png");
        loadDirectTexture("introCity", "res/atlas/directTextures/introCity.png");

        // 4. Load CPU Masks
        loadMask("titleLogoMask", "res/atlas/titleLogoMask.png");

        isInitialized = true;
    }

    public static function getResPath(subPath:String):String {
        #if sys
        if (sys.FileSystem.exists(subPath)) return subPath;
        try {
            var exe = Sys.programPath();
            if (exe != null && exe != "") {
                var exeDir = haxe.io.Path.directory(exe);
                var p1 = haxe.io.Path.join([exeDir, subPath]);
                if (sys.FileSystem.exists(p1)) return p1;
                var parentDir = haxe.io.Path.directory(exeDir);
                var p2 = haxe.io.Path.join([parentDir, subPath]);
                if (sys.FileSystem.exists(p2)) return p2;
            }
        } catch (e:Dynamic) {}
        #end
        return subPath;
    }

    static function loadAtlas(name:String):Void {
        #if sys
        var xmlPath = getResPath("res/atlas/" + name + ".xml");
        if (!sys.FileSystem.exists(xmlPath)) {
            throw 'Atlas XML not found: $xmlPath';
        }

        var xmlStr = sys.io.File.getContent(xmlPath);
        #else
        var xmlStr = hxd.Res.loader.load("atlas/" + name + ".xml").entry.getText();
        #end

        #if heaps
        var imgRes = hxd.Res.loader.load("atlas/" + name + ".png").toImage();
        var tile = imgRes.toTile();
        rootTiles.set(name, tile);
        var atlas = AtlasParser.parse(xmlStr, Std.int(tile.width), Std.int(tile.height));
        #else
        var atlas = AtlasParser.parse(xmlStr, 2048, 2048);
        #end

        atlases.set(name, atlas);
    }

    static function loadFont(id:String, alias:String):Void {
        #if heaps
        var fntEntry = hxd.Res.loader.load("font/" + id + ".fnt");
        var bfnt = fntEntry.to(hxd.res.BitmapFont);
        var font = bfnt.toFont();
        fonts.set(id, font);
        fonts.set(alias, font);
        #end
    }

    static function loadDirectTexture(id:String, filePath:String):Void {
        #if heaps
        {
            // Strip leading "res/" for loader
            var resPath = filePath.indexOf("res/") == 0 ? filePath.substr(4) : filePath;
            var tile = hxd.Res.loader.load(resPath).toImage().toTile();
            directTextures.set(id, tile);
        }
        #end
    }

    static function loadMask(id:String, filePath:String):Void {
        #if heaps
        var resPath = StringTools.startsWith(filePath, "res/") ? filePath.substr(4) : filePath;
        masks.set(id, PixelMask.fromPngBytes(hxd.Res.loader.load(resPath).entry.getBytes()));
        #else
        var resolved = getResPath(filePath);
        if (sys.FileSystem.exists(resolved)) masks.set(id, PixelMask.fromFile(resolved));
        #end
    }

    public static function hasAtlas(nameOrAlias:String):Bool {
        var realName = resolveAtlasName(nameOrAlias);
        return atlases.exists(realName);
    }

    public static function getAtlas(nameOrAlias:String):Atlas {
        var realName = resolveAtlasName(nameOrAlias);
        return atlases.get(realName);
    }

    public static function hasFrame(nameOrAlias:String, frameName:String, ?index:Int):Bool {
        var atlas = getAtlas(nameOrAlias);
        if (atlas == null) return false;
        return atlas.hasFrame(frameName, index);
    }

    public static function getTile(atlasNameOrAlias:String, frameName:String, ?index:Int, ?pivotX:Float = 0.0, ?pivotY:Float = 0.0):Null<Tile> {
        var realName = resolveAtlasName(atlasNameOrAlias);
        var atlas = atlases.get(realName);
        if (atlas == null) {
            return null;
        }

        if (!atlas.hasFrame(frameName, index)) {
            return null;
        }

        var frame = atlas.getFrame(frameName, index);
        if (frame == null) {
            return null;
        }

        #if heaps
        var root = rootTiles.get(realName);
        if (root == null) {
            return null;
        }

        // TexturePacker trim: frameX is -trimLeft, frameY is -trimTop.
        // Heaps tile.dx / tile.dy adjusts quad rendering position.
        var dx = -frame.frameX - (frame.originalWidth * pivotX);
        var dy = -frame.frameY - (frame.originalHeight * pivotY);

        return root.sub(frame.x, frame.y, frame.width, frame.height, dx, dy);
        #else
        return null;
        #end
    }

    public static function getAnimTiles(atlasNameOrAlias:String, seqName:String, ?pivotX:Float = 0.0, ?pivotY:Float = 0.0):Array<Tile> {
        var realName = resolveAtlasName(atlasNameOrAlias);
        var atlas = atlases.get(realName);
        if (atlas == null) {
            throw 'Unknown atlas "$atlasNameOrAlias" (resolved: "$realName")';
        }

        var frames = atlas.getFrames(seqName);
        if (frames == null || frames.length == 0) {
            throw 'Animation sequence "$seqName" not found in atlas "$realName"';
        }

        #if heaps
        var root = rootTiles.get(realName);
        if (root == null) {
            throw 'Root tile not loaded for atlas: "$realName"';
        }

        var result:Array<Tile> = [];
        for (f in frames) {
            var dx = -f.frameX - (f.originalWidth * pivotX);
            var dy = -f.frameY - (f.originalHeight * pivotY);
            result.push(root.sub(f.x, f.y, f.width, f.height, dx, dy));
        }
        return result;
        #else
        return [];
        #end
    }

    public static function getFont(aliasOrId:String):Font {
        var f = fonts.get(aliasOrId);
        if (f == null) {
            throw 'Font not found: "$aliasOrId"';
        }
        return f;
    }

    public static function getDirectTexture(id:String):Tile {
        var t = directTextures.get(id);
        if (t == null) {
            throw 'Direct texture not found: "$id"';
        }
        return t;
    }

    public static function getMask(id:String):PixelMask {
        var m = masks.get(id);
        if (m == null) {
            throw 'PixelMask not found: "$id"';
        }
        return m;
    }
}
