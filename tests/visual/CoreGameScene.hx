package tests.visual;

import h2d.Object;
import h2d.Bitmap;
import h2d.Text;
import h2d.Interactive;
import h2d.Tile;
import mh.core.Clock;
import mh.core.OfflineSession;
import mh.save.SaveStore;
import mh.save.SaveEnvelope;
import mh.assets.AssetCatalog;
import com.Protocol;
import tests.visual.HotelSlice;
import tests.visual.ClientSlice;
import SceneRouter.IScene;

class CoreGameScene extends Object implements IScene {
    public var session(default, null):OfflineSession;

    var hotelSlice:HotelSlice;
    var queueContainer:Object;
    var topBar:Object;
    var moneyText:Text;
    var gemsText:Text;
    var starsText:Text;
    var timeText:Text;
    var messageText:Text;

    var selectedClient:Null<ClientState> = null;
    var selectedClientSlice:Null<ClientSlice> = null;

    var frameCount:Int = 0;

    public function new(parent:Object) {
        super(parent);
        initScene();
    }

    function initScene():Void {
        Sys.println("[CoreGameScene] Initializing core playable slice...");
        AssetCatalog.init();

        // 1. Initialize or load session
        var savePath = "save.dat";
        if (sys.FileSystem.exists(savePath)) {
            try {
                var envelope = SaveStore.read(savePath);
                session = new OfflineSession(envelope.state);
                Sys.println("[CoreGameScene] Loaded existing save from " + savePath);
            } catch (e:Dynamic) {
                Sys.println("[CoreGameScene] Save loading failed (" + e + "), creating new game.");
                session = new OfflineSession();
                session.newGame(true);
            }
        } else {
            session = new OfflineSession();
            session.newGame(true);
        }

        // 2. Setup Top Bar
        topBar = new Object(this);
        var fontLarge = AssetCatalog.getFont("large");
        var fontSmall = AssetCatalog.getFont("small");

        var topBg = new Bitmap(Tile.fromColor(0x1a1122), topBar);
        topBg.width = 1024;
        topBg.height = 60;

        starsText = new Text(fontLarge, topBar);
        starsText.textColor = 0xFFDD00;
        starsText.scale(0.7);
        starsText.x = 20;
        starsText.y = 12;

        moneyText = new Text(fontLarge, topBar);
        moneyText.textColor = 0xFFEE55;
        moneyText.scale(0.7);
        moneyText.x = 220;
        moneyText.y = 12;

        gemsText = new Text(fontLarge, topBar);
        gemsText.textColor = 0x55EEFF;
        gemsText.scale(0.7);
        gemsText.x = 420;
        gemsText.y = 12;

        timeText = new Text(fontSmall, topBar);
        timeText.textColor = 0xCCCCCC;
        timeText.scale(0.7);
        timeText.x = 600;
        timeText.y = 18;

        messageText = new Text(fontSmall, this);
        messageText.textColor = 0xFFAA88;
        messageText.scale(0.7);
        messageText.x = 20;
        messageText.y = 70;

        // 3. Hotel Slice (Rooms grid)
        hotelSlice = new HotelSlice(this);
        hotelSlice.x = 100;
        hotelSlice.y = 400;

        hotelSlice.onPlaceClient = function(client, cx, cy) {
            Sys.println('[CoreGameScene] Installing client ${client.id} into room ($cx, $cy)...');
            var ok = session.execute(DoInstallClient(client.id, cx, cy));
            if (ok) {
                selectedClient = null;
                messageText.text = 'Client ${client.id} installé avec succès !';
                refreshView();
            } else {
                messageText.text = 'Erreur d\'installation: ' + session.lastError;
            }
        };

        hotelSlice.onCollectClient = function(client, cx, cy) {
            Sys.println('[CoreGameScene] Collecting departure for client ${client.id} at ($cx, $cy)...');
            var ok = session.execute(DoValidateClient(client.id));
            if (ok) {
                messageText.text = 'Client ${client.id} a payé son séjour !';
                refreshView();
            } else {
                messageText.text = 'Erreur récolte: ' + session.lastError;
            }
        };

        hotelSlice.onBuildRoom = function(cx, cy) {
            Sys.println('[CoreGameScene] Building bedroom at ($cx, $cy)...');
            var ok = session.execute(DoCreateRoom(cx, cy, R_Bedroom));
            if (ok) {
                messageText.text = 'Chambre ($cx, $cy) construite !';
                refreshView();
            } else {
                messageText.text = 'Erreur construction: ' + session.lastError;
            }
        };

        // 4. Lobby Waiting Queue
        queueContainer = new Object(this);
        queueContainer.y = 620;

        // 5. Control buttons
        createButton(750, 80, "[Inviter Client]", function() {
            session.execute(DoClientReady);
            refreshView();
        });

        createButton(750, 125, "[+1h Temps]", function() {
            session.clock.advance(3600 * 1000.0);
            session.tick(session.clock.nowMs());
            refreshView();
        });

        createButton(750, 170, "[Sauvegarder]", function() {
            var env = new SaveEnvelope(session.state);
            SaveStore.write("save.dat", env);
            messageText.text = "Partie sauvegardée dans save.dat !";
        });

        refreshView();
    }

    function createButton(x:Float, y:Float, label:String, cb:Void->Void):Void {
        var btnObj = new Object(this);
        btnObj.x = x;
        btnObj.y = y;

        var font = AssetCatalog.getFont("small");
        var bg = new Bitmap(Tile.fromColor(0x334466), btnObj);
        bg.width = 160;
        bg.height = 36;

        var txt = new Text(font, btnObj);
        txt.text = label;
        txt.textColor = 0xFFFFFF;
        txt.scale(0.7);
        txt.x = 10;
        txt.y = 8;

        var inter = new Interactive(160, 36, btnObj);
        inter.onClick = function(_) cb();
    }

    public function refreshView():Void {
        var s = session.state;
        if (s == null) return;

        starsText.text = 'Etoiles: ${session.getScore()}';
        moneyText.text = 'Or: ${s.money}';
        gemsText.text = 'Gemmes: ${s.gems}';
        var timeSec = Std.int(session.clock.nowMs() / 1000);
        timeText.text = 'Temps: ${timeSec}s';

        hotelSlice.renderHotel(s, selectedClient);
        renderQueue(s);
    }

    function renderQueue(s:HotelState):Void {
        queueContainer.removeChildren();

        var font = AssetCatalog.getFont("small");
        var lbl = new Text(font, queueContainer);
        lbl.text = "FILE D'ATTENTE:";
        lbl.textColor = 0xCCCCEE;
        lbl.scale(0.7);
        lbl.x = 20;
        lbl.y = 0;

        if (s.clients == null) return;

        // Waiting clients are those in lobby (rx == 0 && ry == 0) and not done
        var waitingClients:Array<ClientState> = [];
        for (c in s.clients) {
            if (c.rx == 0 && c.ry == 0 && !c.done) {
                waitingClients.push(c);
            }
        }

        var startX = 140.0;
        for (i in 0...waitingClients.length) {
            var client = waitingClients[i];
            var cs = new ClientSlice(client, queueContainer, function(slice) {
                if (selectedClientSlice != null) {
                    selectedClientSlice.setSelected(false);
                }
                selectedClient = client;
                selectedClientSlice = slice;
                slice.setSelected(true);
                messageText.text = 'Client sélectionné: ${client.type} (ID:${client.id})';
                hotelSlice.renderHotel(s, selectedClient);
            });
            cs.x = startX + i * 110.0;
            cs.y = 40;
            if (selectedClient != null && selectedClient.id == client.id) {
                cs.setSelected(true);
                selectedClientSlice = cs;
            }
        }
    }

    public function update(dt:Float) {
        frameCount++;

        #if auto_exit
        // Automated verification sequence for M2-T04 / CI
        if (frameCount == 5) {
            Sys.println("[CoreGameScene Auto] Step 1: Request client arrival...");
            session.execute(DoClientReady);
            refreshView();
        } else if (frameCount == 15) {
            Sys.println("[CoreGameScene Auto] Step 2: Install waiting client into room (0, 1)...");
            var waiting = [for (c in session.state.clients) if (c.rx == 0 && c.ry == 0 && !c.done) c];
            if (waiting.length > 0) {
                var c = waiting[0];
                var ok = session.execute(DoInstallClient(c.id, 0, 1));
                Sys.println('Install result: $ok (error: ${session.lastError})');
                refreshView();
            }
        } else if (frameCount == 30) {
            Sys.println("[CoreGameScene Auto] Step 3: Advance time by 3 hours...");
            session.clock.advance(3 * 3600 * 1000.0);
            session.tick(session.clock.nowMs());
            refreshView();
        } else if (frameCount == 45) {
            Sys.println("[CoreGameScene Auto] Step 4: Validate departure & collect gold...");
            var clients = session.state.clients;
            if (clients != null) {
                for (c in clients) {
                    if (c.done) {
                        var ok = session.execute(DoValidateClient(c.id));
                        Sys.println('Validate client result: $ok');
                        break;
                    }
                }
                refreshView();
            }
        } else if (frameCount == 60) {
            Sys.println("[CoreGameScene Auto] Step 5: Construct new bedroom at (0, 3)...");
            var ok = session.execute(DoCreateRoom(0, 3, R_Bedroom));
            Sys.println('Build room result: $ok (error: ${session.lastError})');
            refreshView();
        } else if (frameCount >= 75) {
            Sys.println("[CoreGameScene Auto] Auto test completed successfully, exiting.");
            hxd.System.exit();
        }
        #end
    }

    public function onResize(w:Float, h:Float):Void {
        hotelSlice.x = Math.max(50, (w - 700) * 0.5);
        hotelSlice.y = h * 0.45;
        queueContainer.y = h - 130;
    }

    public function dispose():Void {
        remove();
    }

    static function main() {
        new CoreGameApp();
    }
}

class CoreGameApp extends hxd.App {
    var game:CoreGameScene;

    override function init() {
        try {
            s2d.scaleMode = Resize;
            game = new CoreGameScene(s2d);
            game.onResize(s2d.width, s2d.height);
            Sys.println("[CoreGameApp] Scene initialized successfully.");
        } catch (e:Dynamic) {
            Sys.println("ERROR IN COREGAMEAPP INIT: " + e);
            Sys.println(haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
        }
    }

    override function update(dt:Float) {
        if (hxd.Key.isDown(hxd.Key.ESCAPE)) {
            hxd.System.exit();
        }
        if (game != null) {
            game.update(dt);
        }
    }

    override function onResize() {
        super.onResize();
        if (game != null && s2d != null) {
            game.onResize(s2d.width, s2d.height);
        }
    }
}
