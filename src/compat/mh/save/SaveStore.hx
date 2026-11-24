package mh.save;

import com.Protocol;
import com.Solver;
import mh.save.AtomicFile.FutureSaveVersion;

class SaveStore {
    public static function read(filePath:String) : SaveEnvelope {
        var content = AtomicFile.read(filePath, validate);
        if (content == null) throw "Save file not found: " + filePath;
        return parseAndValidate(content);
    }

    static function validate(content:String):Void { parseAndValidate(content); }

    public static function write(filePath:String, envelope:SaveEnvelope) : Void {
        if (envelope == null) throw "Cannot write null envelope";

        // Reject future versions without overwriting backup or primary file
        if (envelope.dataVersion > com.Protocol.DATA_VERSION) {
            throw new FutureSaveVersion("Cannot write save from future data version: " + envelope.dataVersion);
        }
        if (envelope.schemaVersion > SaveEnvelope.CURRENT_SCHEMA_VERSION) {
            throw new FutureSaveVersion("Cannot write save from future schema version: " + envelope.schemaVersion);
        }

        AtomicFile.write(filePath, haxe.Serializer.run(envelope), validate);
    }

    public static function parseAndValidate(content:String) : SaveEnvelope {
        if (content == null || StringTools.trim(content).length == 0) {
            throw "Empty save file content";
        }

        var obj : Dynamic = null;
        try {
            obj = haxe.Unserializer.run(content);
        } catch (e:Dynamic) {
            throw "Save deserialization failed: " + e;
        }

        if (obj == null) {
            throw "Deserialized save is null";
        }

        if (obj.schemaVersion == null || obj.dataVersion == null || obj.state == null) {
            throw "Save missing required envelope fields";
        }

        var dataVersion : Int = obj.dataVersion;
        var schemaVersion : Int = obj.schemaVersion;
        if (!Std.isOfType(obj.dataVersion,Int) || !Std.isOfType(obj.schemaVersion,Int) || dataVersion < 0 || schemaVersion < 1)
            throw "Invalid save version";

        // Future version check
        if (dataVersion > com.Protocol.DATA_VERSION) {
            throw new FutureSaveVersion("Save from future data version: " + dataVersion);
        }
        if (schemaVersion > SaveEnvelope.CURRENT_SCHEMA_VERSION) {
            throw new FutureSaveVersion("Save from future schema version: " + schemaVersion);
        }

        // Older version migration
        if (dataVersion < com.Protocol.DATA_VERSION) {
            Solver.patchState(dataVersion, com.Protocol.DATA_VERSION, obj.state);
            obj.dataVersion = com.Protocol.DATA_VERSION;
        }

        if (Std.isOfType(obj, SaveEnvelope)) {
            return cast obj;
        }

        return new SaveEnvelope(obj.state, obj.settings, obj.schemaVersion, obj.dataVersion, obj.savedAtMs);
    }
}
