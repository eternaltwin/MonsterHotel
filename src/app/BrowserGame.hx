package;

import mh.net.WireCodec;
import net.OnlineSession;
import com.Protocol;

/** Small browser shell bridge; the hotel remains the production Heaps Game scene. */
@:expose("MonsterHotel")
class BrowserGame {
    public static var isNavigating(default,null) = false;
    static var lockedGame:Game;
    static var shouldResume = false;
    static var lockedIntro:page.IntroCinematic;
    static var shouldResumeIntro = false;
    public static function beginNavigation():Bool {
        if (isNavigating || (Game.ME != null && Game.ME.isPlayingLogs)) return false;
        isNavigating = true;
        lockedGame = Game.ME;
        shouldResume = lockedGame != null && !lockedGame.paused;
        if (lockedGame != null) lockedGame.pause();
        lockedIntro = page.IntroCinematic.CURRENT;
        shouldResumeIntro = lockedIntro != null && !lockedIntro.paused;
        if (lockedIntro != null) lockedIntro.pause();
        return true;
    }
    public static function endNavigation():Void {
        isNavigating = false;
        if (lockedGame != null && !lockedGame.destroyed && shouldResume) lockedGame.resume();
        if (lockedIntro != null && !lockedIntro.destroyed && shouldResumeIntro) lockedIntro.resume();
        lockedGame = null;
        lockedIntro = null;
    }
    public static function ready():Bool return SceneRouter.ME != null && Main.ME != null && Assets.READY;
    public static function connect(session:Dynamic, snapshot:Dynamic):Void {
        if (!ready()) throw "The game is still loading";
        OnlineSession.connect(session,snapshot);
        isNavigating = false;
        SceneRouter.ME.showGame();
    }
    public static function own(snapshot:Dynamic):Void {
        OnlineSession.useOwn(snapshot);
        isNavigating = false;
        SceneRouter.ME.showGame();
    }
    public static function visit(snapshot:Dynamic):Void {
        OnlineSession.useVisit(snapshot);
        isNavigating = false;
        SceneRouter.ME.showGame();
    }
    public static function logout():Void {
        OnlineSession.disconnect();
        isNavigating = false;
        SceneRouter.ME.showTitle();
    }
    public static function info():Dynamic {
        var game = Game.ME;
        return {ready:ready(),online:OnlineSession.active,visiting:OnlineSession.visiting,
            revision:OnlineSession.revision,playing:game != null && game.isPlayingLogs,
            level:game == null ? -1 : game.shotel.level,
            width:Main.ME == null ? 0 : Main.ME.w(),height:Main.ME == null ? 0 : Main.ME.h()};
    }
    public static function social(section:String = "friends"):Void {
        #if js
        js.Browser.window.dispatchEvent(new js.html.CustomEvent("monsterhotel:social", {detail:section}));
        #end
    }
    #if webtest
    public static function introGeometry():Dynamic {
        var intro = page.IntroCinematic.CURRENT;
        if (intro == null) return null;
        @:privateAccess var groom = intro.groom.getBounds(Main.ME.scene);
        @:privateAccess var bubble = intro.lastSay == null ? null : intro.lastSay.getBounds(Main.ME.scene);
        return {groom:{left:groom.xMin,top:groom.yMin,right:groom.xMax,bottom:groom.yMax},
            bubble:bubble == null ? null : {left:bubble.xMin,top:bubble.yMin,right:bubble.xMax,bottom:bubble.yMax}};
    }
    public static function snapshot():Dynamic return Game.ME == null ? null : WireCodec.encode(Game.ME.shotel.getState());
    public static function frameHotel(x:Float,y:Float,zoom:Float):Void {
        var game = Game.ME;
        game.viewport.setUserZoom(zoom);
        game.viewport.curZoom = game.viewport.getTargetZoom();
        game.viewport.cancelTweens();
        game.viewport.x=x; game.viewport.y=y;
        game.updateScale();game.updateScroller();
    }
    public static function command(value:Dynamic):Void {
        var args:Array<Dynamic> = [for (v in (cast value.args:Array<Dynamic>)) WireCodec.decode(v)];
        var command:GameCommand = Type.createEnum(GameCommand,value.tag,args);
        Game.ME.runSolverCommand(command);
    }
    public static function geometry():Dynamic {
        var game = Game.ME;
        var buttons:Array<Dynamic> = [];
        var bubbles:Array<Dynamic> = [];
        function collect(object:h2d.Object):Void {
            if (!object.visible) return;
            if (object.name == "tutorialContinue") {
                var target:h2d.Interactive = cast object;
                var point = target.localToGlobal(new h2d.col.Point(target.width*0.5,target.height*0.5));
                buttons.push({x:point.x,y:point.y});
            }
            if (object.name == "tutorialBubble") {
                var bounds=object.getBounds(Main.ME.scene);
                bubbles.push({left:bounds.xMin,top:bounds.yMin,right:bounds.xMax,bottom:bounds.yMax});
            }
            for (i in 0...object.numChildren) collect(object.getChildAt(i));
        }
        collect(game.tuto.root);
        var hud = ui.HudMenu.CURRENT.root.getBounds(Main.ME.scene);
        var status = ui.MainStatus.CURRENT.root.getBounds(Main.ME.scene);
        var quests = ui.QuestLog.CURRENT.root.getBounds(Main.ME.scene);
        function boundsOf(object:h2d.Object):Dynamic {
            var b=object.getBounds(Main.ME.scene);
            return {left:b.xMin,top:b.yMin,right:b.xMax,bottom:b.yMax};
        }
        function textOf(object:h2d.Object):String {
            var labels:Array<String>=[];
            if (Std.isOfType(object,h2d.Text)) labels.push((cast object:h2d.Text).text);
            for (i in 0...object.numChildren) labels.push(textOf(object.getChildAt(i)));
            return labels.filter(s->s!="").join(" ");
        }
        var question=ui.Question.CURRENT;
        var blackStar = Assets.tiles.getTile("star", 4);
        var roofStars = [for (sprite in (@:privateAccess game.hotelRender.elements))
            if (sprite.visible && sprite.batch == game.tilesSb && sprite.t.x == blackStar.x && sprite.t.y == blackStar.y)
                {world:{x:sprite.x,y:sprite.y},center:game.sceneToUi(sprite.x,sprite.y)}];
        return {tutorial:{id:game.tuto.id,continueButtons:buttons,bubbles:bubbles},
            roofStars:roofStars,
            menus:[for (menu in ui.SideMenu.ALL) if (menu.isOpen && !menu.destroyed) {
                name:menu.name,bounds:boundsOf(menu.wrapper),
                buttons:[for (button in (@:privateAccess menu.buttons)) if (button.vis && !button.destroyed) {
                    value:WireCodec.encode(button.value),
                    center:(@:privateAccess button.i.localToGlobal(new h2d.col.Point(button.i.width*0.5,button.i.height*0.5))),
                    bounds:boundsOf(@:privateAccess button.i),
                    texts:[for (label in (@:privateAccess button.texts)) label.text]
                }]
            }],
            question:question==null || question.destroyed ? null : {
                bounds:boundsOf(question.wrapper),
                elements:[for (entry in question.elements) {
                    text:textOf(entry.s),bounds:boundsOf(entry.s),
                    center:entry.s.localToGlobal(new h2d.col.Point(entry.wid*0.5,entry.hei*0.5))
                }]
            },
            hudButtons:[for (id in ["inbox","contacts","premium","build","items","custom"]) {id:id,center:ui.HudMenu.CURRENT.getButtonCoord(id)}],
            tips:[for (tip in ui.HudMenuTip.ALL) if (!tip.destroyed) {
                id:tip.btId,visible:tip.root.visible,bounds:tip.root.getBounds(Main.ME.scene),
                text:[for (element in (@:privateAccess tip.tsb.getElements())) {width:element.tile.width,height:element.tile.height,x:element.x,y:element.y}]
            }],
            dragStart:game.drag==null ? null : {x:game.drag.sx,y:game.drag.sy},
            camera:{x:game.viewport.x,y:game.viewport.y,zoom:game.viewport.userZoom,pinching:game.pinching},
            status:{left:status.xMin,right:status.xMax,top:status.yMin,bottom:status.yMax,scale:ui.MainStatus.CURRENT.root.scaleX},
            quests:{left:quests.xMin,right:quests.xMax,top:quests.yMin,bottom:quests.yMax},
            corner:ui.CornerMenu.CURRENT.root.x,
            hud:{left:hud.xMin,top:hud.yMin,right:hud.xMax,bottom:hud.yMax},
            rooms:[for (room in game.hotelRender.rooms) {x:room.rx,y:room.ry,
                center:game.sceneToUi(room.globalCenterX,room.globalCenterY)}],
            clients:[for (client in en.Client.ALL) if (!client.destroyAsked) {id:client.id,type:Type.enumConstructor(client.type),
                sprite:client.spr.groupName,width:client.spr.tile.width,height:client.spr.tile.height,
                world:{x:client.centerX,y:client.centerY},center:game.sceneToUi(client.centerX,client.centerY)}]};
    }
    #end
}
