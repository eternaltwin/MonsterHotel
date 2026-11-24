package mh.core;

import Data;
import com.Protocol;
import com.Solver;
import com.SHotel;
import com.GameData;

typedef GameError = com.Protocol.SolverError;

class OfflineSession {
    static var dataLoaded = false;
    public static function initData(?cdbPath:String = "res/data/data.cdb") : Void {
        if (dataLoaded) return;
        #if sys
        if (sys.FileSystem.exists(cdbPath)) {
            var content = sys.io.File.getContent(cdbPath);
            Data.load(content);
            dataLoaded = true;
        }
        #end
    }

    public var clock(default, null) : Clock;
    public var solver(default, null) : Null<Solver>;
    public var lastError(default, null) : Null<GameError>;
    public var pingInterval : Float = 1000.0; // 1s interval for DoPing

    var pendingEffects : Array<GameEffect>;
    var lastPingTime : Float = 0.0;

    public var state(get, never) : Null<HotelState>;
    inline function get_state() : Null<HotelState> {
        return solver != null ? solver.getHotelState() : null;
    }

    public var effects(get, never) : Array<GameEffect>;
    function get_effects() : Array<GameEffect> {
        var res = pendingEffects;
        pendingEffects = [];
        return res;
    }

    public function new(?initialState:HotelState, ?clock:Clock) {
        initData();
        this.clock = clock != null ? clock : new Clock();
        this.pendingEffects = [];
        this.lastError = null;
        if (initialState != null) {
            load(initialState);
        }
    }

    public function newGame(prod:Bool = true) : Void {
        var now = clock != null ? clock.nowMs() : Date.now().getTime();
        var s = SHotel.makeNewHotelState(now);
        if (!prod) {
            s.level = 10;
            s.money = 500000;
            s.gems = 100;
            s.love = 200;
            s.flags = [
                "client1", "client2", "elements", "bar", "barStock", "maxed", "laundry", "laundryPost",
                "items", "itemsPost", "vip", "custom", "custom2", "customPost", "paper", "questBuild",
                "quests", "questLoot", "questRefill", "cold", "happy35", "miniGame", "miniGamePost",
                "gems", "love", "inspect"
            ];
            for (id in GameData.FEATURES.keys()) {
                if (GameData.FEATURES.get(id) <= s.level) {
                    s.flags.push("f_" + id);
                }
            }
            s.inventory.push(I_LunchBoxAll);
            s.inventory.push(I_LunchBoxAll);
        }
        load(s);
    }

    public function load(s:HotelState) : Void {
        var now = clock != null ? clock.nowMs() : Date.now().getTime();
        solver = new Solver(s, now);
        lastPingTime = now;
        lastError = null;
        pendingEffects = solver.getLastEffectsCopy();
    }

    public function execute(cmd:GameCommand) : Bool {
        if (solver == null) return false;

        if (clock != null) {
            solver.updateRealTime(clock.nowMs());
            for (e in solver.getLastEffectsCopy()) {
                pendingEffects.push(e);
            }
        }

        var ok = solver.doCommand(cmd);
        for (e in solver.getLastEffectsCopy()) {
            pendingEffects.push(e);
        }

        if (!ok) {
            lastError = solver.lastError;
        } else {
            lastError = null;
        }

        return ok;
    }

    public function tick(nowMs:Float) : Void {
        if (solver == null) return;

        if (clock != null && clock.isSimulated()) {
            clock.setTime(nowMs);
        }

        solver.updateRealTime(nowMs);
        for (e in solver.getLastEffectsCopy()) {
            pendingEffects.push(e);
        }

        if (nowMs - lastPingTime >= pingInterval) {
            lastPingTime = nowMs;
            execute(DoPing);
        }
    }

    public function getScore() : Int {
        if (solver == null) return 0;
        return Solver.getHotelScore(solver.getHotelState());
    }

    public inline function hasPendingEffects() : Bool {
        return pendingEffects.length > 0;
    }
}
