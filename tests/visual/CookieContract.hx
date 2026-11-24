package tests.visual;

import mt.deepnight.Lib;

class CookieContract {
    static var failures = 0;
    static function check(ok:Bool, message:String) {
        Sys.println((ok ? "PASS " : "FAIL ") + message);
        if (!ok) failures++;
    }
    static function rejects(callback:Void->Void):Bool { try callback() catch (_:Dynamic) return true; return false; }
    static function clearCache() { @:privateAccess Lib._cookies = new Map(); }

    static function main() {
        mh.core.OfflineSession.initData();
        var state = com.SHotel.makeNewHotelState(1000000.0);
        var raw = haxe.Serializer.run({hotel:haxe.Serializer.run(state),version:999});
        hxd.Save.readSaveData = function(_) return raw;
        hxd.Save.writeSaveData = function(_,content) raw = content;
        clearCache();
        check(rejects(function() Lib.getCookie("cm2","hotel")), "future cookie rejected before gameplay");
        raw = "TRUNCATED";
        clearCache();
        check(rejects(function() Lib.getCookie("cm2","hotel")), "corrupt cookie is not an absent hotel");
        raw = haxe.Serializer.run({settings:{sfx:true}});
        clearCache();
        check(Lib.getCookie("cm2","settings").sfx, "original settings loaded");
        hxd.Save.writeSaveData = function(_,_) throw "simulated disk failure";
        check(!Lib.setCookie("cm2","settings",{sfx:false}), "write failure reported");
        var retained:Bool = Lib.getCookie("cm2","settings").sfx;
        check(retained, "failed save does not publish changed cookie cache");
        Sys.println('COOKIE CONTRACT COMPLETE failures=$failures');
        Sys.exit(failures == 0 ? 0 : 1);
    }
}
