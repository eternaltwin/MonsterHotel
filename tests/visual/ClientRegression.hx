package tests.visual;

import com.Protocol;

/** Exercises the production client on an isolated fixture, without changing player saves. */
class ClientRegression extends Boot {
    var frames = 0;
    var index = 0;
    var failures = 0;
    var completed = false;
    var cases = [
        {w:1280,h:720,mode:"game"}, {w:800,h:600,mode:"game"},
        {w:640,h:360,mode:"game"}, {w:1024,h:768,mode:"game"}, {w:720,h:1280,mode:"game"},
        {w:1920,h:1080,mode:"game"}, {w:2560,h:1080,mode:"game"},
        {w:3840,h:2160,mode:"game"}, {w:640,h:360,mode:"lowquality"}, {w:640,h:360,mode:"friends"},
        {w:640,h:360,mode:"settings"}, {w:1280,h:720,mode:"beginner"}, {w:640,h:360,mode:"beginner"}
    ];

    function check(ok:Bool, message:String) {
        Sys.println((ok ? "PASS " : "FAIL ") + message);
        if (!ok) failures++;
    }

    override function init() {
        try {
            hxd.Res.initLocal();
            var session = new mh.core.OfflineSession();
            session.newGame(false);
            sys.io.File.saveContent("cm2.sav", haxe.Serializer.run({
                hotel:haxe.Serializer.run(session.state), version:Protocol.DATA_VERSION,
                settings:{sfx:false,music:false,lowq:false,confirmGems:true,showStocks:false,showStay:false,forcedLang:"fr",hideNotifs:false}
            }));
            super.init();
            check(Main.ME.baseFps == 30, "process frame rate matches 30 Hz scheduler");
            check(!Main.ME.settings.sfx && Main.ME.settings.confirmGems, "saved settings restored");
            check(Lang.LANG == "fr", "saved language restored before initialization");
            var probe = new mt.Process();
            var fired = false;
            probe.delayer.addMs(function() fired = true, 1000);
            for (_ in 0...31) probe.delayer.update(1);
            check(fired, "1000 ms delay expires after one simulated second");
            probe.destroy();
            var batch = Assets.newBatch(Assets.fontHuge.tile);
            var text = new h2d.TextBatchElement(Assets.fontHuge, batch);
            text.text = "A";
            text.dropShadow = {color:0,alpha:0.5,dx:2,dy:3};
            var glyphs = [for (e in batch.getElements()) e];
            check(glyphs.length == 2, "text shadow emits a shadow glyph immediately");
            text.dispose();
            var element = batch.alloc(h2d.Tile.fromColor(0xffffff));
            element.x = 5; element.y = 7;
            var group = new BatchGroup(batch, batch);
            group.add(element);
            group.setPos(10,20);
            check(element.x == 15 && element.y == 27, "BatchGroup moves once");
            group.dispose(); batch.remove();
            router.showGame();
            check(Game.ME != null, "full Game opens");
            ui.Question.clear();
            configure();
        } catch (error:Dynamic) fail(error);
    }

    function fail(error:Dynamic) {
        Sys.println("FAIL unhandled client exception: " + Std.string(error));
        Sys.println(haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
        hxd.System.exit();
    }

    function configure() {
        var c = cases[index];
        hxd.Window.getInstance().resize(c.w,c.h);
        Main.ME.settings.lowq = c.mode == "lowquality";
        Main.ME.applyQuality();
        if (c.mode == "beginner") {
            var session = new mh.core.OfflineSession();
            session.newGame(true);
            Game.ME.resetSave(false,true,session.state);
            ui.Question.clear();
        }
        if (c.mode == "friends") new ui.Friends(HFR_SendGold);
        if (c.mode == "settings") {
            if (ui.Friends.CURRENT != null) ui.Friends.CURRENT.destroy();
            new ui.Settings("options");
        }
        frames = 0;
    }

    override function update(dt:Float) {
        if (completed) {
            mh.audio.AudioMixer.stopAll();
            var manager = @:privateAccess hxd.snd.Manager.instance;
            if (manager != null) manager.dispose();
            Sys.exit(failures == 0 ? 0 : 1);
        }
        try { super.update(dt); frames++; } catch (error:Dynamic) fail(error);
    }

    override function render(e:h3d.Engine) {
        try {
            super.render(e);
            if (completed) return;
            if (frames < 100) return;
            var c = cases[index];
            var b = ui.HudMenu.CURRENT.root.getBounds(s2d);
            check(b.yMin >= -1 && b.yMax <= s2d.height + 1, 'HUD fits ${c.w}x${c.h}: ${b.yMin}..${b.yMax}');
            if (c.mode == "beginner") {
                var status = ui.MainStatus.CURRENT;
                check(!(@:privateAccess status.gems.g.visible) && !(@:privateAccess status.love.g.visible),"beginner hides locked currencies");
                check(Math.abs(status.root.scaleX-1)<0.001 && Math.abs(status.root.x-(c.w*0.5-115))<0.001,
                    "beginner gold keeps historical scale and centering");
            } else {
                var status = ui.MainStatus.CURRENT.root.getBounds(s2d);
                var quests = ui.QuestLog.CURRENT.root.getBounds(s2d);
                check(!ui.QuestLog.CURRENT.root.visible || status.xMin>=quests.xMax+4,
                    'status does not overlap quest log ${c.w}x${c.h}: ${status.xMin} >= ${quests.xMax+4}');
                check(status.xMax<=ui.CornerMenu.CURRENT.root.x-4,"status stays clear of settings button");
            }
            var viewport = Game.ME.viewport;
            var minimum = @:privateAccess viewport.getMinZoom();
            var maximum = @:privateAccess viewport.getMaxZoom();
            check(minimum <= maximum, 'camera zoom range ordered ${c.w}x${c.h}: $minimum..$maximum');
            var hotel = Game.ME.hotelRender;
            var left = hotel.left + viewport.wid * 0.5 + 30;
            var right = hotel.right - viewport.wid * 0.5 - 30;
            if (left > right) check(Math.abs(viewport.x - (left+right)*0.5) < 1, "camera centers when horizontal view exceeds hotel bounds");
            if (c.mode == "friends") {
                var friends = ui.Friends.CURRENT;
                friends.onResize();
                var scale = @:privateAccess friends.wrapper.scaleX;
                friends.onResize();
                check(Math.abs(scale - (@:privateAccess friends.wrapper.scaleX)) < 0.0001, "Friends resize is idempotent");
                b = (@:privateAccess friends.wrapper).getBounds(s2d);
                check(b.width <= s2d.width && b.height <= s2d.height, "Friends fits small viewport");
                var count = (@:privateAccess friends.allFriends).length;
                check(count == 0, "offline Friends does not fabricate players");
            }
            var bitmap = s2d.captureBitmap();
            var pixels = bitmap.tile.getTexture().capturePixels();
            sys.io.File.saveBytes('${c.mode}-${c.w}x${c.h}.png', pixels.toPNG());
            bitmap.tile.getTexture().dispose(); bitmap.remove();
            index++;
            if (index < cases.length) { configure(); return; }
            var old = Game.ME;
            old.saveCookieState();
            old.reboot();
            var games = [for(p in mt.Process.ROOTS) if(Std.isOfType(p,Game) && !p.destroyed) p];
            check(games.length == 1 && old.destroyed, "reboot leaves one Game");
            var owner:SceneRouter.GameScene = cast @:privateAccess router.currentScene;
            check(owner.game == Game.ME, "router owns current Game after reboot");
            for (_ in 0...3) {
                old = Game.ME;
                Main.ME.gotoTitle();
                check(old.destroyed && Game.ME == null, "return to title disposes Game");
                router.showGame();
                games = [for(p in mt.Process.ROOTS) if(Std.isOfType(p,Game) && !p.destroyed) p];
                check(games.length == 1, "title/game cycle leaves one Game");
            }
            var point = new h2d.col.Point(100,-100);
            var before = Game.ME.scroller.localToGlobal(point.clone());
            Main.ME.settings.lowq = true;
            Main.ME.applyQuality();
            check(Main.ME.gameScale == 0.65 && Main.ME.gameWrapper.filter != null
                && Main.ME.gameWrapper.filter.resolutionScale == 0.65, "low quality changes render target resolution");
            var after = Game.ME.scroller.localToGlobal(point.clone());
            var back = Game.ME.scroller.globalToLocal(after.clone());
            check(Math.abs(before.x-after.x)<0.001 && Math.abs(before.y-after.y)<0.001
                && Math.abs(back.x-point.x)<0.001 && Math.abs(back.y-point.y)<0.001, "quality preserves world/screen input coordinates");
            Main.ME.gameWrapper.filter = new h2d.filter.ColorMatrix();
            Main.ME.settings.lowq = false;
            Main.ME.applyQuality();
            check(Std.isOfType(Main.ME.gameWrapper.filter,h2d.filter.ColorMatrix)
                && Main.ME.gameWrapper.filter.resolutionScale == 1, "high quality preserves existing color filter");
            var write = hxd.Save.writeSaveData;
            var manager = @:privateAccess hxd.snd.Manager.instance;
            Game.ME.shotel.money++; // Force a changed state so Save.save must attempt a write.
            hxd.Save.writeSaveData = function(_,_) throw "Simulated close write refusal";
            var loop = hxd.System.getCurrentLoop();
            check(!hxd.Window.getInstance().onClose() && Game.ME!=null && !Game.ME.destroyed
                && (@:privateAccess hxd.snd.Manager.instance)==manager && hxd.System.getCurrentLoop()==loop,
                "failed close save keeps game, loop and native audio active");
            hxd.Save.writeSaveData = write;
            check(hxd.Window.getInstance().onClose() && (@:privateAccess hxd.snd.Manager.instance)==null
                && hxd.System.getCurrentLoop()==null, "close saves progress, releases native audio and disables final tick");
            hxd.System.setLoop(loop); // The harness resumes only to report its exit code next update.
            Sys.println('CLIENT REGRESSION COMPLETE failures=$failures');
            completed = true;
        } catch (error:Dynamic) fail(error);
    }

    static function main() new ClientRegression();
}
