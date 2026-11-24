package mt.deepnight.slb.assets;

import mt.deepnight.slb.BLib;
import mh.assets.Atlas;
import mh.assets.AtlasParser;
import mh.assets.AssetCatalog;

#if (hl || heaps)
import h2d.Tile;
#end

/**
 * TexturePacker XML importer and parser adapted for modern Heaps / AssetCatalog.
 * Free of Flash/OpenFL dependencies.
 */
class TexturePacker {
    /**
     * Parses TexturePacker XML content and constructs a populated BLib instance.
     */
    public static function parseXml(xmlString:String, ?source:Dynamic, ?treatFoldersAsPrefixes:Bool = false, ?tile:Dynamic):BLib {
        #if (hl || heaps)
        var w = (tile != null && Std.isOfType(tile, Tile)) ? Std.int((cast tile : Tile).width) : 2048;
        var h = (tile != null && Std.isOfType(tile, Tile)) ? Std.int((cast tile : Tile).height) : 2048;
        #else
        var w = 2048;
        var h = 2048;
        #end

        var atlas = AtlasParser.parse(xmlString, w, h);
        return BLib.fromAtlas(atlas, tile);
    }

    /**
     * Loads an atlas XML by path or alias and returns a BLib instance.
     */
    public static function importXmlMt(xmlUrl:String, ?treatFoldersAsPrefixes:Bool = false, ?texPath:String, ?defer:Bool = false, ?forceRetainTex:Bool = false):BLib {
        // Strip path and extension to resolve name
        var clean = xmlUrl;
        clean = StringTools.replace(clean, "\\", "/");
        if (clean.indexOf("/") >= 0) {
            clean = clean.substr(clean.lastIndexOf("/") + 1);
        }
        if (StringTools.endsWith(clean, ".xml")) {
            clean = clean.substr(0, clean.length - 4);
        }

        // Try catalog first
        if (!AssetCatalog.isInitialized) {
            AssetCatalog.init();
        }

        var realName = AssetCatalog.resolveAtlasName(clean);
        if (AssetCatalog.hasAtlas(realName)) {
            return BLib.fromCatalog(realName);
        }

        #if sys
        // Fallback: read directly from disk
        var xmlPath = AssetCatalog.getResPath("res/atlas/" + clean + ".xml");
        if (!sys.FileSystem.exists(xmlPath)) {
            xmlPath = AssetCatalog.getResPath(xmlUrl);
        }
        if (!sys.FileSystem.exists(xmlPath)) {
            throw 'TexturePacker XML not found: $xmlUrl';
        }

        var xmlStr = sys.io.File.getContent(xmlPath);
        return parseXml(xmlStr, null, treatFoldersAsPrefixes, null);
        #else
        throw 'TexturePacker XML not found: $xmlUrl';
        #end
    }

    /**
     * Legacy async/worker loader compatibility shim. In modern HL Heaps, assets load synchronously.
     */
    public static function importXmlMtDeferred(xmlUrl:String, ?worker:Dynamic, ?onComplete:BLib->Void):Void {
        var lib = importXmlMt(xmlUrl);
        if (onComplete != null) {
            onComplete(lib);
        }
    }

    /**
     * Legacy importXml alias.
     */
    public static function importXml(xmlUrl:String, ?treatFoldersAsPrefixes:Bool = false):BLib {
        return importXmlMt(xmlUrl, treatFoldersAsPrefixes);
    }
}
