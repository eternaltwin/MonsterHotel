package tests;

import com.Protocol;
import mh.save.AtomicFile;
import mh.save.CookieStore;

class SaveCompatibilityTest {
    static function check(ok:Bool, message:String) { if (!ok) throw message; }
    static function rejects(callback:Void->Void):Bool { try callback() catch (_:Dynamic) return true; return false; }

    static function main() {
        try run() catch (error:Dynamic) {
            Sys.println("FAIL SaveCompatibilityTest: " + Std.string(error));
            Sys.exit(1);
        }
    }

    static function run() {
        mh.core.OfflineSession.initData();
        var directory = "out/save-compatibility-" + #if hl "hl" #else "interp" #end;
        sys.FileSystem.createDirectory(directory);
        var path = directory + "/cm2.sav";
        for (p in [path,path+".bak",path+".tmp",path+".previous"]) if (sys.FileSystem.exists(p)) sys.FileSystem.deleteFile(p);
        var state = com.SHotel.makeNewHotelState(1000000.0);
        var oldState = haxe.Serializer.run(state);
        check(haxe.Serializer.run(CookieStore.hotel(oldState,43)) == oldState,"version 43 migrates without state changes");
        var cookie = {hotel:haxe.Serializer.run(state),version:Protocol.DATA_VERSION,settings:{sfx:false},slot1:"untouched"};
        var first = haxe.Serializer.run(cookie);
        AtomicFile.write(path, first, CookieStore.validate);
        state.money = 7777;
        cookie.hotel = haxe.Serializer.run(state);
        AtomicFile.write(path, haxe.Serializer.run(cookie), CookieStore.validate);
        check(CookieStore.hotel(CookieStore.decode(AtomicFile.read(path,CookieStore.validate)).hotel,43).money == 7777,"latest state loaded");
        sys.io.File.saveContent(path,"TRUNCATED");
        var recovered = CookieStore.decode(AtomicFile.read(path,CookieStore.validate));
        check(recovered.hotel == haxe.Unserializer.run(first).hotel,"backup recovered");
        check(recovered.slot1 == "untouched" && !recovered.settings.sfx,"slots/settings preserved");
        var unreadable = directory + "/unreadable.sav";
        sys.FileSystem.createDirectory(unreadable);
        sys.io.File.saveContent(unreadable+".bak",first);
        check(AtomicFile.read(unreadable,CookieStore.validate) == first,"unreadable primary recovers backup");
        sys.FileSystem.deleteDirectory(unreadable);
        sys.FileSystem.deleteFile(unreadable+".bak");
        cookie.version = 999;
        var future = haxe.Serializer.run(cookie);
        sys.io.File.saveContent(path,future);
        check(rejects(function() AtomicFile.read(path,CookieStore.validate)),"future primary must not fall back to older backup");
        check(rejects(function() AtomicFile.write(path,first,CookieStore.validate)),"future primary must not be overwritten");
        check(sys.io.File.getContent(path) == future,"future bytes preserved");
        check(rejects(function() CookieStore.decode(haxe.Serializer.run({hotel:"TRUNCATED",version:43}))),"invalid inner state rejected");
        check(rejects(function() AtomicFile.write(path,"TRUNCATED",CookieStore.validate)),"invalid write rejected");
        for (p in [path,path+".bak",path+".tmp",path+".previous"]) if (sys.FileSystem.exists(p)) sys.FileSystem.deleteFile(p);
        Sys.println("SaveCompatibilityTest passed (replacement, recovery, future rejection, slots/settings)");
    }
}
