package mh.save;

import com.Protocol;
import mh.save.AtomicFile.FutureSaveVersion;

/** The historical cm2 container, including settings and save slots, keeps its wire format. */
class CookieStore {
    public static function decode(content:String):Dynamic {
        if (content == null || StringTools.trim(content) == "") throw "Empty save";
        var cookie:Dynamic = haxe.Unserializer.run(content);
        if (cookie == null || !Reflect.isObject(cookie) || Std.isOfType(cookie, Array)) throw "Invalid cookie container";
        if (Reflect.hasField(cookie, "version")) checkVersion(Reflect.field(cookie, "version"));
        if (Reflect.hasField(cookie, "hotel")) hotel(Reflect.field(cookie,"hotel"), Reflect.field(cookie,"version"));
        return cookie;
    }

    public static function validate(content:String):Void { decode(content); }

    static function checkVersion(value:Dynamic):Int {
        if (value == null) return 0;
        if (!Std.isOfType(value, Int) || value < 0) throw "Invalid save version";
        var version:Int = value;
        if (version > Protocol.DATA_VERSION) throw new FutureSaveVersion('Save from future data version: $version');
        return version;
    }

    public static function hotel(raw:String, version:Dynamic):HotelState {
        var from = checkVersion(version);
        if (raw == null || raw == "") throw "Missing saved hotel";
        var state:HotelState = haxe.Unserializer.run(raw);
        if (state == null) throw "Missing hotel state";
        for (field in ["rooms","clients","tasks","inventory","flags","clientDeck","cgenDeck","stats","curQuests","customs","messages"]) {
            if (!Std.isOfType(Reflect.field(state,field), Array)) throw 'Invalid hotel field: $field';
        }
        for (field in ["money","gems","love","level","seed","uniqClientId"]) {
            if (!Std.isOfType(Reflect.field(state,field), Int)) throw 'Invalid hotel field: $field';
        }
        com.Solver.patchState(from, Protocol.DATA_VERSION, state);
        return state;
    }
}
