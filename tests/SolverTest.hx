package tests;

import Data;
import com.Protocol;
import com.SHotel;
import com.Solver;
import haxe.Serializer;
import haxe.Unserializer;

class SolverTest {
    static function main() {
        trace("Running SolverTest...");
        var content = sys.io.File.getContent("res/data/data.cdb");
        Data.load(content);

        testCommandExecution();
        testInvalidCommand();
        testSeedStability();
        testTimeAdvanceAndBackward();
        testSaveRoundTrip();

        trace("SolverTest passed successfully!");
    }

    static function testCommandExecution() {
        var now = 1000000.0;
        var state = SHotel.makeNewHotelState(now);
        var solver = new Solver(state, now);

        var ok = solver.doCommand(GameCommand.DoClientReady);
        if (!ok) throw "Expected DoClientReady to succeed, got error: " + solver.lastError;

        var effects = solver.getLastEffectsCopy();
        if (effects.length == 0) throw "Expected at least one effect after DoClientReady";
    }

    static function testInvalidCommand() {
        var now = 1000000.0;
        var state = SHotel.makeNewHotelState(now);
        var solver = new Solver(state, now);

        // Try to destroy a room that does not exist
        var ok = solver.doCommand(GameCommand.DoDestroyRoom(99, 99));
        if (ok) throw "Expected DoDestroyRoom on invalid coords to fail";
        if (solver.lastError == null) throw "Expected solver.lastError to be set on failure";
    }

    static function testSeedStability() {
        var now = 1000000.0;
        var state1 = SHotel.makeNewHotelState(now);
        state1.seed = 12345;
        var solver1 = new Solver(state1, now);
        solver1.doCommand(GameCommand.DoClientReady);

        var state2 = SHotel.makeNewHotelState(now);
        state2.seed = 12345;
        var solver2 = new Solver(state2, now);
        solver2.doCommand(GameCommand.DoClientReady);

        // Verify seed after command matches
        if (solver1.getHotelState().seed != solver2.getHotelState().seed) {
            throw "Seed deviation detected between identical runs!";
        }
    }

    static function testTimeAdvanceAndBackward() {
        var now = 1000000.0;
        var state = SHotel.makeNewHotelState(now);
        var solver = new Solver(state, now);
        solver.doCommand(GameCommand.DoClientReady);
        var s = solver.getHotelState();

        // Advance 10 seconds with a new solver session
        var solverAdvanced = new Solver(s, now + 10000.0);
        var sAdvanced = solverAdvanced.getHotelState();
        if (sAdvanced.lastRealTime < now) throw "lastRealTime should advance";

        // Step backwards: should not crash or award double
        var moneyBefore = sAdvanced.money;
        var solverBackward = new Solver(sAdvanced, now + 5000.0); // backward
        var sAfter = solverBackward.getHotelState();
        if (sAfter.money > moneyBefore) throw "Money increased when stepping backward in time!";
    }

    static function testSaveRoundTrip() {
        var now = 1000000.0;
        var state = SHotel.makeNewHotelState(now);
        var solver = new Solver(state, now);
        solver.doCommand(GameCommand.DoClientReady);

        var originalState = solver.getHotelState();
        var s = Serializer.run(originalState);
        var restored:HotelState = Unserializer.run(s);

        if (restored.name != originalState.name || restored.money != originalState.money) {
            throw "Round-trip save mismatch!";
        }

        // Test restoring solver with restored state
        var newSolver = new Solver(restored, now + 5000.0);
        var ok = newSolver.doCommand(GameCommand.DoPing);
        if (!ok) throw "DoPing failed on restored solver";
    }
}
