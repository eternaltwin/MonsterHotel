package tests.visual;

import com.Protocol;

/** Real command/effect playback, followed by a fixture covering every room/client renderer. */
class GameplayRegression extends Boot {
    var failures = 0;
    var frames = 0;
    var step = 0;
    var cid:Int;
    var heatBefore:Int;
    var moneyBefore:Int;
    var boxesBefore:Int;
    var roomCost:Int;
    var savedMoney:Int;
    var savedInventory:String;
    var completed = false;
    var galleryClients:Array<Int> = [];

    function check(ok:Bool, message:String) {
        Sys.println((ok ? "PASS " : "FAIL ") + message);
        if (!ok) failures++;
    }
    function fail(error:Dynamic) {
        check(false,Std.string(error));
        Sys.println(haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
        completed = true;
    }
    override function init() {
        try {
            hxd.Res.initLocal();
            var session = new mh.core.OfflineSession();
            session.newGame(false);
            var hotel = new com.SHotel(session.state);
            var client = hotel.generateWaitingClient(C_Liker,false);
            client.likes = [Heat]; client.dislikes = []; client.emit = null;
            cid = client.id;
            sys.io.File.saveContent("cm2.sav",haxe.Serializer.run({hotel:haxe.Serializer.run(hotel.getState()),
                version:Protocol.DATA_VERSION,settings:{sfx:false,music:false,forcedLang:"fr"}}));
            hotel.destroy();
            super.init();
            hxd.Window.getInstance().resize(1280,720);
            router.showGame();
            ui.Question.clear();
        } catch (error:Dynamic) fail(error);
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
    function command(value:GameCommand) {
        Sys.println('COMMAND $value');
        Game.ME.runSolverCommand(value);
    }
    function capture(name:String) {
        var bitmap = s2d.captureBitmap();
        sys.io.File.saveBytes(name+".png",bitmap.tile.getTexture().capturePixels().toPNG());
        bitmap.tile.getTexture().dispose(); bitmap.remove();
    }
    function checkTransforms() {
        var game = Game.ME;
        for (zoom in [0.5,1.0,2.0]) {
            game.viewport.setUserZoom(zoom);
            game.viewport.curZoom = game.viewport.getTargetZoom();
            game.updateScale(); game.updateScroller();
            for (room in game.hotelRender.rooms) {
                var sx = room.globalCenterX, sy = room.globalCenterY;
                var point = game.scroller.localToGlobal(new h2d.col.Point(sx,sy));
                var ui = game.sceneToUi(sx,sy);
                var x = game.uiToSceneX(point.x), y = game.uiToSceneY(point.y);
                check(Math.abs(point.x-ui.x)<0.01 && Math.abs(point.y-ui.y)<0.01
                    && game.sceneToRoomX(x)>=room.rx && game.sceneToRoomX(x)<room.rx+room.rwid && game.sceneToRoomY(y)==room.ry,
                    'room hit coordinates agree with rendered center at zoom $zoom: ${room.rx},${room.ry}');
            }
        }
    }
    function gallery() {
        // Rendering fixture only: no claim that this layout is attainable at this player level.
        var hotel = Game.ME.shotel;
        var i = 0;
        for (type in Type.allEnums(ClientType)) {
            var x = i%6, y = 4+Std.int(i/6);
            var room = hotel.addRoom(x,y,R_Bedroom);
            var client = hotel.generateWaitingClient(type,false);
            client.room = room;
            galleryClients.push(client.id);
            i++;
        }
        i = 0;
        for (type in Type.allEnums(RoomType)) {
            if (type == R_Lobby || type == R_Bedroom) continue;
            hotel.addRoom(i%6,9+Std.int(i/6),type);
            i++;
        }
        Game.ME.attach();
        hxd.Window.getInstance().resize(2560,1440);
        Game.ME.viewport.setUserZoom(0.5);
        Game.ME.viewport.curZoom = Game.ME.viewport.userZoom;
        Game.ME.viewport.x = Const.ROOM_WID*3;
        Game.ME.viewport.y = -Const.ROOM_HEI*5;
    }
    function checkGallery() {
        for (id in galleryClients) {
            var live = [for (e in en.Client.ALL) if (e.id==id && !e.destroyAsked) e];
            check(live.length==1,'client factory creates one entity: ${Game.ME.shotel.getClient(id).type}');
            if (live.length==0) continue;
            var sprite = live[0].spr;
            check(sprite != null && sprite.group != null && sprite.frameData != null && sprite.tile != null
                && sprite.tile.width>1 && sprite.tile.height>1 && sprite.tile.getTexture()!=null
                && !sprite.tile.getTexture().isDisposed(), 'client has a live atlas frame: ${live[0].type}');
        }
        for (type in Type.allEnums(RoomType)) {
            var rooms = Game.ME.hotelRender.getRooms(type);
            check(rooms.length>0,'room renderer exists: $type');
            for (room in rooms) {
                var wall = @:privateAccess room.wall;
                check(wall != null && wall.tile != null && wall.tile.width>1 && wall.tile.height>1
                    && wall.tile.getTexture()!=null && !wall.tile.getTexture().isDisposed(), 'room wall has a live atlas frame: $type');
            }
        }
        for (batch in [Game.ME.monstersSb0,Game.ME.monstersSb1,Game.ME.monstersSb2,Game.ME.roomsSb,
            Game.ME.customsSb,Game.ME.tilesSb,Game.ME.tilesFrontSb,Game.ME.textSbHuge]) {
            var count = 0;
            var invalid = 0;
            for (element in batch.getElements()) {
                count++;
                if (!(element.tile!=null && element.tile.getTexture()!=null && !element.tile.getTexture().isDisposed()
                    && Math.isFinite(element.x) && Math.isFinite(element.y) && Math.isFinite(element.scaleX)
                    && Math.isFinite(element.scaleY))) invalid++;
            }
            check(invalid==0, 'batch textures/transforms: $count checked, $invalid invalid');
        }
    }
    override function render(engine:h3d.Engine) {
        try {
            super.render(engine);
            if (completed || frames<100 || Game.ME.isPlayingLogs) return;
            var game = Game.ME, hotel = game.shotel;
            ui.Question.clear();
            switch (step) {
                case 0:
                    check(hotel.getClient(cid)!=null && hotel.getClient(cid).isWaiting(),"fixture client waits in lobby");
                    command(DoInstallClient(cid,0,1));
                case 1:
                    check(hotel.getClient(cid).room==hotel.getRoom(0,1),"installation updates model");
                    check([for(c in en.Client.ALL) if(c.id==cid && c.room.rx==0 && c.room.ry==1 && !c.destroyAsked) c].length==1,"installation updates rendered entity");
                    capture("installed"); command(DoMoveClient(0,1,1,1));
                case 2:
                    check(hotel.getClient(cid).room==hotel.getRoom(1,1) && hotel.getClient(cid).getHappinessMod(HM_Moved)==-2,"move preserves historical -2 penalty");
                    heatBefore = hotel.countInventoryItem(I_Heat);
                    command(DoUseItemOnRoom(1,1,I_Heat));
                case 3:
                    check(hotel.countInventoryItem(I_Heat)==heatBefore-1,"equipment consumed once");
                    moneyBefore = hotel.money;
                    roomCost = com.GameData.getRoomCost(R_Bedroom,hotel.countRooms(R_Bedroom));
                    command(DoCreateRoom(0,3,R_Bedroom));
                case 4:
                    check(hotel.getRoom(0,3)!=null && hotel.getRoom(0,3).constructing,"new bedroom is constructing");
                    check(hotel.money==moneyBefore-roomCost,"construction charges historical exact cost");
                    check(game.hotelRender.getRoomAt(0,3)!=null,"construction has rendered room");
                    capture("construction"); command(DoSkipConstruction(0,3));
                case 5:
                    check(!hotel.getRoom(0,3).constructing,"construction completion updates model and effects");
                    // Advance only this isolated fixture's client clock past the normal stay task.
                    var task = hotel.getClientCompleteTask(cid);
                    check(task!=null,"installed client has a completion task");
                    @:privateAccess game.setServerTime(task.end+1000);
                    command(DoPing);
                case 6:
                    check(hotel.getClient(cid).done,"client becomes ready for checkout");
                    moneyBefore = hotel.money; command(DoValidateClient(cid));
                case 7:
                    check(hotel.getClient(cid)==null && !hotel.getRoom(1,1).hasClient(),"checkout removes client and frees room");
                    check(hotel.money>moneyBefore,"checkout credits gold");
                    boxesBefore = hotel.countInventoryItem(I_LunchBoxAll); command(DoUseItem(I_LunchBoxAll));
                case 8:
                    check(hotel.countInventoryItem(I_LunchBoxAll)==boxesBefore-1,"reward box consumed once");
                    capture("rewards"); checkTransforms();
                    check(game.saveCookieState(),"gameplay state saves");
                    savedMoney = hotel.money; savedInventory = haxe.Serializer.run(hotel.inventory);
                    game.reboot();
                case 9:
                    check(hotel.money==savedMoney && haxe.Serializer.run(hotel.inventory)==savedInventory
                        && hotel.getRoom(0,3)!=null && !hotel.getRoom(0,3).constructing,"reboot restores gameplay progress");
                    gallery();
                case 10:
                    checkGallery(); capture("all-renderers");
                    check(prepareClose() && (@:privateAccess hxd.snd.Manager.instance)==null,"gameplay exit saves and releases native audio");
                    Sys.println('GAMEPLAY REGRESSION COMPLETE failures=$failures'); completed = true;
            }
            step++; frames = 0;
        } catch (error:Dynamic) fail(error);
    }
    static function main() new GameplayRegression();
}
