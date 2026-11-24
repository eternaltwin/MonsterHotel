package mh.input;

#if js
/** Two-finger gestures share the tested pointer tracker; single-touch input stays in Game. */
class GameGestures {
    var input:PointerInput;
    var point = {x:0.0,y:0.0};
    public var position(get,never):Null<{x:Float,y:Float}>;
    function get_position():Null<{x:Float,y:Float}> {
        if (Boot.ME==null || Boot.ME.sevents==null) return null;
        // Heaps 2.1 exposes no getter for its dispatched pointer. Reading Window.mouseX
        // loses touches; tracking raw events here would read a later queued move on push.
        var events=Boot.ME.sevents;
        var x:Float = @:privateAccess events.mouseX;
        var y:Float = @:privateAccess events.mouseY;
        if (x==-1 && y==-1) return null;
        point.x=x;
        point.y=y;
        return point;
    }
    public function new(game:Game) {
        input = new PointerInput();
        input.onPinchStart = function(_,_,_) {
            game.pinching = true;
            game.cancelDrag();
            game.viewport.zoomLocked = false;
            game.viewport.cancelTweens();
        };
        input.onPinch = function(cx,cy,_,delta) {
            if (game.destroyed || game.paused || game.hasCinematicLock() || BrowserGame.isNavigating || game.cd.has("camLock")) return;
            var x = game.uiToSceneX(cx), y = game.uiToSceneY(cy);
            game.viewport.deltaZoomRatio(delta);
            game.viewport.curZoom = game.viewport.getTargetZoom();
            game.updateScale();
            game.updateScroller();
            var point = game.sceneToUi(x,y);
            game.viewport.x += (point.x-cx)/game.totalScale;
            game.viewport.y += (point.y-cy)/game.totalScale;
            game.updateScroller();
        };
        input.onPinchEnd = function() {
            game.cancelDrag();
            game.pinching = false;
        };
        input.attachToWindow();
    }
    public function dispose():Void {
        input.cancelAll();
        input.detachFromWindow();
    }
}
#end
