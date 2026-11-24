package;

import h2d.Object;
import h2d.Scene;

interface IScene {
    function update(dt:Float):Void;
    function onResize(width:Int, height:Int):Void;
    function dispose():Void;
}

class SceneRouter {
    public static var ME:SceneRouter;

    var s2d:Scene;
    var currentSceneObject:Null<Object>;
    var currentScene:Null<IScene>;

    public function new(s2d:Scene) {
        ME = this;
        this.s2d = s2d;
    }

    public function showTitle():Void {
        clearCurrent();
        var title = new TitleScene(s2d, function() {
            showGame();
        });
        currentSceneObject = title.root;
        currentScene = title;
        title.onResize(Std.int(s2d.width), Std.int(s2d.height));
    }

    public function showGame():Void {
        try {
        clearCurrent();
        #if port_core
        // Route to M2 slice CoreGameScene if compiled under port_core
        mh.platform.Log.println("[Router] Transitioning to CoreGameScene (M2 slice)...");
        var game = new tests.visual.CoreGameScene(s2d);
        currentSceneObject = game;
        currentScene = game;
        game.onResize(Std.int(s2d.width), Std.int(s2d.height));
        #else
        mh.platform.Log.println("[Router] Transitioning to full Game client...");
        if (Main.ME == null) {
            new Main(s2d, Boot.ME != null ? Boot.ME.clock : null);
        }
        if (!Assets.READY) {
            Assets.initComplete();
            Main.ME.onAssetsReady();
        }
        var gameScene = new GameScene();
        Main.ME.applyQuality();
        currentScene = gameScene;
        currentSceneObject = gameScene.game.root;
        gameScene.onResize(Std.int(s2d.width), Std.int(s2d.height));
        #end
        } catch (e:Dynamic) {
            mh.platform.Log.println("[Router] showGame FAILED: " + Std.string(e));
            mh.platform.Log.println(haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
            showError("showGame failed: " + Std.string(e), haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
        }
    }

    public function showError(message:String, ?stack:String):Void {
        clearCurrent();
        mh.platform.Log.println('[Router ERROR] $message');
        if (stack != null) mh.platform.Log.println(stack);

        var errRoot = new h2d.Object(s2d);
        var bg = new h2d.Bitmap(h2d.Tile.fromColor(0x990000), errRoot);
        bg.width = s2d.width;
        bg.height = s2d.height;

        var txt = new h2d.Text(mh.assets.AssetCatalog.getFont("small"), errRoot);
        txt.text = 'FATAL ERROR:\n$message' + (stack != null ? '\n\n$stack' : '');
        txt.textColor = 0xFFFFFF;
        txt.x = 20;
        txt.y = 20;
        txt.maxWidth = s2d.width - 40;

        currentSceneObject = errRoot;
    }

    public function update(dt:Float):Void {
        if (currentScene != null) {
            currentScene.update(dt);
        }
    }

    public function onResize(w:Int, h:Int):Void {
        if (currentScene != null) {
            currentScene.onResize(w, h);
        }
    }

    function clearCurrent():Void {
        if (currentScene != null) {
            currentScene.dispose();
            currentScene = null;
        }
        if (currentSceneObject != null) {
            currentSceneObject.remove();
            currentSceneObject = null;
        }
    }
}

class GameScene implements IScene {
    public var game(default, null):Game;

    public function new() {
        game = new Game();
        Main.ME.currentProc = game;
    }

    public function update(dt:Float):Void {
    }

    public function onResize(w:Int, h:Int):Void {
        if (game != null && !game.destroyed) {
            game.onResize();
        }
    }

    public function dispose():Void {
        if (game != null) {
            if (Main.ME != null && Main.ME.currentProc == game) Main.ME.currentProc = null;
            game.dispose();
            game = null;
        }
    }
}
