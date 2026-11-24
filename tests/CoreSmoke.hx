package tests;

import Data;
import com.Protocol;
import com.SHotel;
import com.Solver;
import haxe.Serializer;
import haxe.Unserializer;

class CoreSmoke {
    static function main() {
        trace("CoreSmoke: loading CastleDB...");
        var content = sys.io.File.getContent("res/data/data.cdb");
        Data.load(content);

        trace("CoreSmoke: creating new prod hotel state...");
        var now = Date.now().getTime();
        var state = SHotel.makeNewHotelState(now);
        trace("Hotel name: " + state.name + ", money: " + state.money + ", level: " + state.level);

        trace("CoreSmoke: initializing Solver...");
        var solver = new Solver(state, now);
        var ok = solver.doCommand(GameCommand.DoClientReady);
        trace("DoClientReady result: " + ok);
        if (!ok) {
            throw "DoClientReady failed with error: " + solver.lastError;
        }

        trace("CoreSmoke: testing serialization round-trip...");
        var serialized = Serializer.run(solver.getHotelState());
        var reloaded:HotelState = Unserializer.run(serialized);
        if (reloaded.name != state.name) {
            throw "State round-trip mismatch: expected " + state.name + ", got " + reloaded.name;
        }

        trace("CoreSmoke passed successfully!");
    }
}
