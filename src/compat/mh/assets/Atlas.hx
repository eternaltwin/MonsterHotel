package mh.assets;

/**
 * Representation of a single frame within an atlas texture.
 * Contains texture coordinates (rect), trim offset, and original untrimmed dimensions.
 */
typedef AtlasFrame = {
    var name:String;
    var rawName:String;
    var x:Int;
    var y:Int;
    var width:Int;
    var height:Int;
    var frameX:Int;
    var frameY:Int;
    var frameWidth:Int;
    var frameHeight:Int;
    var originalWidth:Int;
    var originalHeight:Int;
    var index:Int;
}

/**
 * In-memory representation of a TexturePacker atlas.
 * Pure data model without GPU texture dependencies.
 */
class Atlas {
    public var imagePath(default, null):String;
    public var imageWidth(default, null):Int;
    public var imageHeight(default, null):Int;

    var framesByName:Map<String, AtlasFrame>;
    var sequences:Map<String, Array<AtlasFrame>>;
    var allFrames:Array<AtlasFrame>;

    public function new(imagePath:String, imageWidth:Int, imageHeight:Int) {
        this.imagePath = imagePath;
        this.imageWidth = imageWidth;
        this.imageHeight = imageHeight;
        this.framesByName = new Map();
        this.sequences = new Map();
        this.allFrames = [];
    }

    /**
     * Internal method used by AtlasParser to register parsed frames.
     */
    public function addFrame(frame:AtlasFrame, sequenceIds:Array<String>):Void {
        allFrames.push(frame);

        // Register under exact names
        framesByName.set(frame.rawName, frame);
        framesByName.set(frame.name, frame);

        // Register into sequences (preserving XML order and duplicates)
        for (seqId in sequenceIds) {
            if (!sequences.exists(seqId)) {
                sequences.set(seqId, []);
            }
            sequences.get(seqId).push(frame);
        }
    }

    /**
     * Gets a single frame by sequence/frame identifier and optional 0-based frame index.
     * Throws an explicit exception if not found or if the index is out of bounds.
     */
    public function getFrame(id:String, ?index:Int = 0):AtlasFrame {
        if (index == null) index = 0;

        var seq = sequences.get(id);
        if (seq != null) {
            if (index < 0 || index >= seq.length) {
                throw 'Atlas frame index out of bounds: sequence "$id" has ${seq.length} frames, requested index $index';
            }
            return seq[index];
        }

        var direct = framesByName.get(id);
        if (direct != null && index == 0) {
            return direct;
        }

        throw 'Atlas frame not found: "$id" (requested index $index)';
    }

    /**
     * Gets all frames for a sequence in chronological order, preserving repeated/duplicate frames.
     * Throws an explicit exception if the sequence does not exist.
     */
    public function getFrames(id:String):Array<AtlasFrame> {
        var seq = sequences.get(id);
        if (seq != null) {
            return seq.copy();
        }

        var direct = framesByName.get(id);
        if (direct != null) {
            return [direct];
        }

        throw 'Atlas sequence not found: "$id"';
    }

    /**
     * Checks if a frame exists for the given identifier and index.
     */
    public function hasFrame(id:String, ?index:Int = 0):Bool {
        if (index == null) index = 0;
        var seq = sequences.get(id);
        if (seq != null) {
            return index >= 0 && index < seq.length;
        }
        var direct = framesByName.get(id);
        return direct != null && index == 0;
    }

    /**
     * Checks if a sequence exists.
     */
    public function hasSequence(id:String):Bool {
        return sequences.exists(id) || framesByName.exists(id);
    }

    /**
     * Returns the count of frames for a given sequence or single frame identifier.
     */
    public function getFrameCount(id:String):Int {
        var seq = sequences.get(id);
        if (seq != null) return seq.length;
        if (framesByName.exists(id)) return 1;
        return 0;
    }

    /**
     * Returns all registered sequence names.
     */
    public function getSequenceNames():Array<String> {
        var result = [for (k in sequences.keys()) k];
        result.sort(Reflect.compare);
        return result;
    }

    /**
     * Returns all frames in the order they were parsed from the atlas.
     */
    public function getAllFrames():Array<AtlasFrame> {
        return allFrames.copy();
    }
}
