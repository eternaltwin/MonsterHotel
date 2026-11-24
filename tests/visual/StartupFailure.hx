package tests.visual;

/** A failed first write must leave a stable error screen, with no partially registered Game. */
class StartupFailure extends Boot {
    var failures = 0;
    var frames = 0;
    var completed = false;
    function check(ok:Bool, message:String) {
        Sys.println((ok ? "PASS " : "FAIL ") + message);
        if (!ok) failures++;
    }
    override function init() {
        hxd.Res.initLocal();
        // A valid settings-only cookie means there is no hotel to load yet.
        sys.io.File.saveContent("cm2.sav", haxe.Serializer.run({settings:{sfx:false}}));
        super.init();
        hxd.Save.writeSaveData = function(_,_) throw "Simulated disk write refusal";
        router.showGame();
        var games = [for(p in mt.Process.ROOTS) if(Std.isOfType(p,Game)) p];
        check(games.length == 0 && Game.ME == null && Main.ME.currentProc == null,
            "failed first save leaves no Game registered");
        check(ui.Notification.NotificationManager.CURRENT == null, "failure does not create a notification before its manager");
    }
    override function update(dt:Float) {
        if (completed) Sys.exit(failures == 0 ? 0 : 1);
        try super.update(dt) catch (error:Dynamic) {
            check(false,"error screen update threw: " + Std.string(error));
            completed = true;
        }
        frames++;
    }
    override function render(e:h3d.Engine) {
        if (completed) return;
        try super.render(e) catch (error:Dynamic) {
            check(false,"error screen render threw: " + Std.string(error));
            completed = true;
        }
        if (frames < 10) return;
        check(true,"error screen remains stable for ten frames");
        Sys.println('STARTUP FAILURE COMPLETE failures=$failures');
        completed = true;
    }
    static function main() new StartupFailure();
}
