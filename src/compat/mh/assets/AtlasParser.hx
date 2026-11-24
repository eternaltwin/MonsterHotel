package mh.assets;

import mh.assets.Atlas;

/**
 * Pure parser for TexturePacker Generic XML format.
 * Validates dimensions, extracts frame coordinates, trim data, animations, and sequences.
 * Does not depend on GPU textures or runtime frameworks.
 */
class AtlasParser {
    static var EXT_REGEX = ~/\.(png|gif|jpeg|jpg)$/i;
    static var TRAILING_NUM_REGEX = ~/^(.*?)(?:_)?([0-9]+)$/;

    /**
     * Parses TexturePacker XML string against the known texture image dimensions.
     * Throws an explicit error if dimensions or coordinates are invalid.
     */
    public static function parse(xmlContent:String, imageWidth:Int, imageHeight:Int):Atlas {
        if (xmlContent == null || xmlContent.length == 0) {
            throw "Atlas XML content is empty or null";
        }
        if (imageWidth <= 0 || imageHeight <= 0) {
            throw 'Invalid atlas texture dimensions: ${imageWidth}x${imageHeight}';
        }

        var doc:Xml;
        try {
            doc = Xml.parse(xmlContent);
        } catch (e:Dynamic) {
            throw 'Failed to parse XML: $e';
        }

        return parseXml(doc, imageWidth, imageHeight);
    }

    /**
     * Parses an Xml document instance.
     */
    public static function parseXml(doc:Xml, imageWidth:Int, imageHeight:Int):Atlas {
        var root:Xml = null;
        for (element in doc) {
            if (element.nodeType == Xml.Element) {
                if (element.nodeName == "TextureAtlas") {
                    root = element;
                    break;
                }
            }
        }

        if (root == null) {
            throw "Invalid TexturePacker XML: missing <TextureAtlas> root element";
        }

        var imagePath = root.get("imagePath");
        if (imagePath == null) {
            imagePath = "";
        }

        var atlas = new Atlas(imagePath, imageWidth, imageHeight);

        for (node in root.elements()) {
            if (node.nodeName != "SubTexture") {
                continue;
            }

            var rawName = node.get("name");
            if (rawName == null || rawName.length == 0) {
                throw "Missing or empty 'name' attribute in <SubTexture>";
            }

            var xStr = node.get("x");
            var yStr = node.get("y");
            var wStr = node.get("width");
            var hStr = node.get("height");

            if (xStr == null || yStr == null || wStr == null || hStr == null) {
                throw 'SubTexture "$rawName" missing required coordinate attributes (x, y, width, height)';
            }

            var x = Std.parseInt(xStr);
            var y = Std.parseInt(yStr);
            var width = Std.parseInt(wStr);
            var height = Std.parseInt(hStr);

            if (x == null || y == null || width == null || height == null) {
                throw 'SubTexture "$rawName" has non-numeric coordinates';
            }

            // Reject invalid or out-of-bounds rectangles
            if (width <= 0 || height <= 0) {
                throw 'SubTexture "$rawName" has invalid size: ${width}x${height}';
            }
            if (x < 0 || y < 0) {
                throw 'SubTexture "$rawName" has negative position: ($x, $y)';
            }
            if (x + width > imageWidth || y + height > imageHeight) {
                throw 'SubTexture "$rawName" exceeds atlas bounds: rect=($x, $y, $width, $height), texture=(${imageWidth}x${imageHeight})';
            }

            // Parse trim and original untrimmed dimensions
            var frameX = node.exists("frameX") ? Std.parseInt(node.get("frameX")) : 0;
            var frameY = node.exists("frameY") ? Std.parseInt(node.get("frameY")) : 0;
            var frameWidth = node.exists("frameWidth") ? Std.parseInt(node.get("frameWidth")) : width;
            var frameHeight = node.exists("frameHeight") ? Std.parseInt(node.get("frameHeight")) : height;

            if (frameX == null) frameX = 0;
            if (frameY == null) frameY = 0;
            if (frameWidth == null) frameWidth = width;
            if (frameHeight == null) frameHeight = height;

            // Strip extension
            var cleanName = EXT_REGEX.replace(rawName, "");

            // Decompose folder and filename
            var dirPart = "";
            var filePart = cleanName;
            var slashIdx = cleanName.lastIndexOf("/");
            if (slashIdx >= 0) {
                dirPart = cleanName.substr(0, slashIdx);
                filePart = cleanName.substr(slashIdx + 1);
            }

            // Extract sequence identifier and frame index
            var seqBase = filePart;
            var frameIdx = 0;

            if (TRAILING_NUM_REGEX.match(filePart)) {
                var prefix = TRAILING_NUM_REGEX.matched(1);
                var numStr = TRAILING_NUM_REGEX.matched(2);
                frameIdx = Std.parseInt(numStr);

                if (prefix.length > 0) {
                    while (prefix.length > 0 && prefix.charAt(prefix.length - 1) == "_") {
                        prefix = prefix.substr(0, prefix.length - 1);
                    }
                    seqBase = prefix;
                } else if (dirPart.length > 0) {
                    // e.g. "monsterBomb/0000" -> base is "monsterBomb"
                    seqBase = dirPart;
                }
            }

            var frame:AtlasFrame = {
                name: filePart,
                rawName: rawName,
                x: x,
                y: y,
                width: width,
                height: height,
                frameX: frameX,
                frameY: frameY,
                frameWidth: frameWidth,
                frameHeight: frameHeight,
                originalWidth: frameWidth,
                originalHeight: frameHeight,
                index: frameIdx
            };

            // Build list of aliases for sequence lookup
            var aliases = [seqBase];

            // If inside a folder and folder differs from seqBase, add folder variants
            if (dirPart.length > 0 && dirPart != seqBase) {
                aliases.push(dirPart + "/" + seqBase);
                aliases.push(dirPart + "_" + seqBase);
            }

            // Also register full clean name if it differs from sequence
            if (cleanName != seqBase && !aliases.contains(cleanName)) {
                aliases.push(cleanName);
            }

            atlas.addFrame(frame, aliases);
        }

        return atlas;
    }
}
