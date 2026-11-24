package;

import mh.core.FixedClock;
import mh.assets.AssetCatalog;
import SceneRouter;

class Boot extends hxd.App {
    public static var ME:Boot;
    public var clock:FixedClock;
    public var router:SceneRouter;

    var frameCount:Int = 0;

    override function init() {
        ME = this;
        clock = new FixedClock(30.0);
        s2d.scaleMode = Resize;

        #if sys
        var prog = Sys.programPath();
        var exeDir = (prog != null && prog != "") ? haxe.io.Path.directory(prog) : "";
        function savePath(name:String):String {
            if (exeDir != "") {
                var exePath = haxe.io.Path.join([exeDir, name + ".sav"]);
                if (sys.FileSystem.exists(exePath) || sys.FileSystem.exists(exePath + ".bak")) return exePath;
            }
            var local = name + ".sav";
            if (sys.FileSystem.exists(local) || sys.FileSystem.exists(local + ".bak")) return local;
            return exeDir != "" ? haxe.io.Path.join([exeDir, local]) : local;
        }
        hxd.Save.readSaveData = function(name:String):String {
            return mh.save.AtomicFile.read(savePath(name), mh.save.CookieStore.validate);
        };
        hxd.Save.writeSaveData = function(name:String, data:String):Void {
            mh.save.AtomicFile.write(savePath(name), data, mh.save.CookieStore.validate);
        };
        #end

        mh.platform.Log.println("[Boot] Initializing AssetCatalog...");
        AssetCatalog.init();

        mh.platform.Log.println("[Boot] Loading CastleDB data...");
        var cdbContent = hxd.Res.loader.load("data/data.cdb").entry.getText();
        Data.load(cdbContent);

        try {
            new Main(s2d, clock);
        } catch (error:Dynamic) {
            router = new SceneRouter(s2d);
            router.showError("Unable to load save. The original file has been preserved.\n" + Std.string(error));
            return;
        }
        Assets.initComplete();
        Main.ME.onAssetsReady();
        new SoundMan();

        mh.platform.Log.println("[Boot] Initializing SceneRouter...");
        router = new SceneRouter(s2d);
        #if test_game
        router.showGame();
        #else
        router.showTitle();
        #end

        mh.platform.Log.println("[Boot] Title scene displayed successfully.");
        mh.platform.Log.println("[Boot] Engine: " + Type.getClassName(Type.getClass(engine.driver)));
        mh.platform.Log.println('[Boot] s2d size: ${s2d.width} x ${s2d.height}, children: ${s2d.numChildren}');

        hxd.Window.getInstance().onClose = function():Bool {
            if (!prepareClose()) return false;
            // Heaps can run one last application tick after dispatching Close.
            hxd.System.setLoop(null);
            return true;
        };

        #if test_exit
        hxd.System.exit();
        #end
    }

    /** Both the window close button and Escape preserve progress before native shutdown. */
    public function prepareClose():Bool {
        #if !connected
        if (Game.ME != null && !Game.ME.saveCookieState()) return false;
        #end
        mh.audio.AudioMixer.stopAll();
        #if (hl && heaps)
        // Do not call Manager.get(): closing an unused audio backend must not create it.
        var manager = @:privateAccess hxd.snd.Manager.instance;
        if (manager != null) manager.dispose();
        #end
        return true;
    }

    override function render(e:h3d.Engine) {
        try {
            super.render(e);
        } catch (err:Dynamic) {
            mh.platform.Log.println("[Boot] render() FAILED: " + Std.string(err));
            mh.platform.Log.println(haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
            try {
                diagnoseScene(s2d);
            } catch (diagErr:Dynamic) {
                mh.platform.Log.println("[Diag] scene diagnosis failed: " + Std.string(diagErr));
            }
            // Never swallow the original failure: this is a diagnostic wrapper only.
            throw err;
        }
    }

    /**
        Diagnostic helper: after a render failure, walks the 2D scene graph and reports the
        first drawables whose `color`/`tile`/`font` would make h2d.RenderContext crash.
        Read-only: it never modifies the scene, the original exception is rethrown by render().
    **/
    static function diagnoseScene(root:h2d.Object) {
        if (root == null) return;
        mh.platform.Log.println("[Diag] ---- scanning s2d tree for invalid drawables ----");

        var scanned = 0;
        var issues = 0;
        var maxIssues = 20;

        function walk(o:h2d.Object, depth:Int, parentPath:String) {
            var cls = Type.getClassName(Type.getClass(o));
            if (cls == null) cls = "?";
            scanned++;

            var label = (o.name != null && o.name != "") ? o.name + " (" + cls + ")" : cls;
            var path = depth == 0 ? label : parentPath + " > " + label;
            var problems = new Array<String>();

            if (Std.isOfType(o, h2d.Drawable)) {
                var d : h2d.Drawable = cast o;

                var col : Dynamic = null;
                try col = Reflect.field(d, "color") catch (e:Dynamic) {}
                if (col == null)
                    problems.push("color == null (crashes RenderContext.setupColor)");

                if (Std.isOfType(o, h2d.Text)) {
                    var font = (cast o : h2d.Text).font;
                    if (font == null)
                        problems.push("font == null");
                    else if (font.tile == null)
                        problems.push("font.tile == null");
                    else if (font.tile.getTexture() == null)
                        problems.push("font.tile.texture == null");
                }
                else if (Std.isOfType(o, h2d.Bitmap) || Std.isOfType(o, h2d.SpriteBatch)) {
                    var rawTile : Dynamic = null;
                    try rawTile = Reflect.field(d, "tile") catch (e:Dynamic) {}
                    if (rawTile == null)
                        problems.push("tile == null");
                    else {
                        var tile : h2d.Tile = cast rawTile;
                        if (tile.getTexture() == null)
                            problems.push("tile.texture == null");
                    }
                }
            }

            if (problems.length > 0) {
                issues++;
                if (issues <= maxIssues) {
                    var d : Null<h2d.Drawable> = Std.isOfType(o, h2d.Drawable) ? cast o : null;
                    var info = d == null ? ""
                        : ' pos=(${Std.int(d.x)},${Std.int(d.y)}) alpha=${d.alpha} visible=${d.visible} filter=${d.filter}';
                    mh.platform.Log.println('[Diag] #$issues ' + problems.join(" + ") + info);
                    mh.platform.Log.println('[Diag]     path: $path');
                }
            }

            for (i in 0...o.numChildren)
                walk(o.getChildAt(i), depth + 1, path);
        }

        walk(root, 0, "");
        mh.platform.Log.println('[Diag] scan done: $scanned node(s), $issues suspect drawable(s).');
    }

    override function update(dt:Float) {
        if (hxd.Key.isPressed(hxd.Key.ESCAPE)) {
            if (prepareClose()) hxd.System.exit();
            return;
        }

        var ticks = clock.advance(dt);
        for (i in 0...ticks) {
            // Fixed 30Hz update logic
            mt.Process.updateAll(1.0);
        }

        if (router != null) {
            router.update(dt);
        }

        frameCount++;
        #if auto_exit
        if (frameCount > 60) {
            mh.platform.Log.println("[Boot] Auto exit reached after 60 frames.");
            hxd.System.exit();
        }
        #end
    }

    override function onResize() {
        super.onResize();
        mt.Process.resizeAll();
        if (router != null && s2d != null) {
            router.onResize(Std.int(s2d.width), Std.int(s2d.height));
        }
    }

    static function initWorkingDirectory() {
        #if sys
        try {
            var exe = Sys.programPath();
            if (exe != null && exe != "") {
                var exeDir = haxe.io.Path.directory(exe);
                // 1. Check if res/ is directly inside exeDir (e.g. out/windows/res)
                if (sys.FileSystem.exists(haxe.io.Path.join([exeDir, "res"]))) {
                    Sys.setCwd(exeDir);
                    return;
                }
                // 2. Check if res/ is in parent directory (e.g. out/MonsterHotel.exe -> ../res)
                var parentDir = haxe.io.Path.directory(exeDir);
                if (sys.FileSystem.exists(haxe.io.Path.join([parentDir, "res"]))) {
                    Sys.setCwd(parentDir);
                    return;
                }
                // 3. Check grandparent directory
                var grandParentDir = haxe.io.Path.directory(parentDir);
                if (sys.FileSystem.exists(haxe.io.Path.join([grandParentDir, "res"]))) {
                    Sys.setCwd(grandParentDir);
                    return;
                }
            }
        } catch (e:Dynamic) {}
        #end
    }

    static function main() {
        initWorkingDirectory();
        new Boot();
    }
}
