package net;

import com.Protocol;
import mh.net.WireCodec;

/** Runtime connection to our API. Historical connected/mt.net services are deliberately independent. */
class OnlineSession {
    public static var active(default,null) = false;
    public static var visiting(default,null) = false;
    public static var playerId(default,null):String;
    public static var ownerName(default,null):String;
    public static var revision(default,null) = 0;
    public static var serverTime(default,null):Float;
    static var csrf:String;
    static var playerName:String;
    static var ownState:HotelState;
    static var viewState:HotelState;
    static var receivedAt:Float;

    public static function connect(session:Dynamic, snapshot:Dynamic):Void {
        if (session == null || session.player == null || session.csrf == null) throw "Invalid game session";
        if (session.contractVersion != 1 || session.dataVersion != Protocol.DATA_VERSION) throw "Version du serveur incompatible. Rechargez le jeu.";
        playerId = Std.string(session.player.id);
        ownerName = session.player.name;
        playerName = ownerName;
        csrf = session.csrf;
        useOwn(snapshot);
        active = true;
    }
    public static function useOwn(snapshot:Dynamic):Void {
        ownState = decodeSnapshot(snapshot);
        viewState = ownState;
        revision = snapshot.revision;
        visiting = false;
        ownerName = playerName;
    }
    public static function useVisit(snapshot:Dynamic):Void {
        viewState = decodeSnapshot(snapshot);
        visiting = true;
        ownerName = snapshot.owner.name;
    }
    public static function disconnect():Void {
        active = visiting = false;
        ownState = viewState = null;
        csrf = null;
    }
    static function decodeSnapshot(snapshot:Dynamic):HotelState {
        if (snapshot == null || snapshot.state == null || !Math.isFinite(snapshot.serverTime)) throw "Invalid hotel snapshot";
        if (snapshot.contractVersion != 1 || snapshot.dataVersion != Protocol.DATA_VERSION) throw "Version de sauvegarde incompatible. Rechargez le jeu.";
        serverTime = snapshot.serverTime;
        receivedAt = haxe.Timer.stamp();
        return cast WireCodec.decode(snapshot.state);
    }
    public static function state():HotelState {
        if (!active || viewState == null) throw "No server hotel loaded";
        // The live view may play effects into its model, never into the saved response object.
        return cast WireCodec.decode(WireCodec.encode(viewState));
    }
    public static function now():Float return serverTime + (haxe.Timer.stamp()-receivedAt)*1000;
    public static function pendingKey():String return 'mh.pending.' + playerId;

    public static function execute(command:GameCommand, done:Dynamic->Void, error:String->Void):Void {
        #if js
        if (!active || visiting) { error("Hotel is read only"); return; }
        try {
            if (js.Browser.window.sessionStorage.getItem(pendingKey()) != null) {
                error("Une commande attend sa confirmation. Utilisez Synchroniser pour la reprendre."); return;
            }
        } catch (_:Dynamic) {
            error("Le stockage du navigateur est inaccessible. Autorisez-le pour jouer en ligne."); return;
        }
        var bytes = new js.lib.Uint32Array(4);
        js.Browser.window.crypto.getRandomValues(bytes);
        var requestId = [for (i in 0...4) StringTools.hex(bytes[i],8)].join("");
        var body = haxe.Json.stringify({requestId:requestId,revision:revision,
            command:{tag:Type.enumConstructor(command),args:[for (value in Type.enumParameters(command)) WireCodec.encode(value)]}});
        try js.Browser.window.sessionStorage.setItem(pendingKey(),body) catch (_:Dynamic) {
            error("Impossible de conserver la commande en attente. Vérifiez le stockage du navigateur."); return;
        }
        var request = new haxe.Http("/api/commands");
        var status = 0;
        var finished = false;
        var deadline:haxe.Timer = null;
        request.setHeader("Content-Type","application/json");
        request.setHeader("X-CSRF-Token",csrf);
        request.setPostData(body);
        request.onStatus = function(value) status = value;
        request.onData = function(data) {
            if (finished) return;
            finished = true;
            if (deadline != null) deadline.stop();
            try {
                var result:Dynamic = haxe.Json.parse(data);
                if (result.contractVersion != 1 || result.dataVersion != Protocol.DATA_VERSION) throw "Version du serveur incompatible. Rechargez le jeu.";
                if (result.ok == false && result.state == null) {
                    js.Browser.window.sessionStorage.removeItem(pendingKey());
                    error("Cette commande a été refusée. Utilisez Synchroniser pour reprendre l’hôtel.");
                    return;
                }
                if (result.state == null || result.revision == null || result.revision < revision) throw "Réponse périmée : synchronisez l'hôtel.";
                ownState = cast WireCodec.decode(result.state);
                viewState = ownState;
                revision = result.revision;
                serverTime = result.serverTime;
                receivedAt = haxe.Timer.stamp();
                js.Browser.window.sessionStorage.removeItem(pendingKey());
                done(result);
            } catch (failure:Dynamic) error(Std.string(failure));
        };
        request.onError = function(_) {
            if (finished) return;
            finished = true;
            if (deadline != null) deadline.stop();
            if (status >= 400 && status < 500 && status != 401)
                js.Browser.window.sessionStorage.removeItem(pendingKey());
            error(status == 409 ? "L'hôtel a changé dans une autre fenêtre. Utilisez Synchroniser."
                : status == 401 ? "La session a expiré. Reconnectez-vous pour reprendre."
                : "Connexion interrompue. Synchroniser reprendra la commande sans la compter deux fois.");
            if (status == 401) js.Browser.window.dispatchEvent(new js.html.CustomEvent("monsterhotel:authentication-required"));
        };
        // A lost response must release the UI while retaining the exact request for replay.
        deadline = haxe.Timer.delay(function() {
            if (finished) return;
            request.cancel();
            if (!finished) request.onError("timeout");
        }, 15000);
        request.request(true);
        #else
        error("Online transport is available in the web client");
        #end
    }
}
