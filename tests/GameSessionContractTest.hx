package tests;

import com.Protocol;
import com.SHotel;
import com.Solver;
import mh.core.Clock;
import mh.core.OfflineSession;
import mh.save.SaveEnvelope;
import mh.save.SaveStore;

class GameSessionContractTest {
    static var assertsPassed = 0;
    static inline var TEST_DIR = "temp_contract_tests";

    static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
        if (!cond) {
            var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
            Sys.println("FAIL: " + m);
            Sys.exit(1);
        }
        assertsPassed++;
    }

    static function cleanupDir() {
        #if sys
        if (sys.FileSystem.exists(TEST_DIR)) {
            for (f in sys.FileSystem.readDirectory(TEST_DIR)) {
                try sys.FileSystem.deleteFile(TEST_DIR + "/" + f) catch (e:Dynamic) {}
            }
            try sys.FileSystem.deleteDirectory(TEST_DIR) catch (e:Dynamic) {}
        }
        #end
    }

    static function testSessionBootstrap() {
        Sys.println("Testing OfflineSession bootstrap & newGame...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);

        assert(session.state == null, "Session state should be null before load");
        assert(session.solver == null, "Session solver should be null before load");

        // Test non-prod new game
        session.newGame(false);
        assert(session.state != null, "Session state should be initialized");
        assert(session.state.level == 10, "Non-prod new game should have level 10");
        assert(session.state.money == 500000, "Non-prod new game should have 500000 money");
        assert(session.state.gems == 100, "Non-prod new game should have 100 gems");
        assert(session.solver != null, "Solver should be present");

        // Initial effects on load should be retrievable exactly once
        var effs = session.effects;
        assert(effs != null, "Effects array should not be null");
        var effsSecondCall = session.effects;
        assert(effsSecondCall.length == 0, "Second call to effects should be empty (consumed exactly once)");
    }

    static function testCommandExecutionAndEffects() {
        Sys.println("Testing command execution and one-shot effects...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);
        session.newGame(false);
        var _ = session.effects; // clear initial effects

        // Try a legitimate command or a ping
        var ok = session.execute(DoPing);
        assert(ok, "DoPing should execute successfully");
        assert(session.lastError == null, "No error on valid command");

        // Try an invalid command to test error handling
        // Creating a room at invalid coordinates
        var invalidCmd = DoCreateRoom(-999, -999, R_Bedroom);
        var failed = session.execute(invalidCmd);
        assert(!failed, "Invalid DoCreateRoom command should return false");
        assert(session.lastError != null, "lastError should be populated on failure");

        // Effects retrieval after command
        var cmdEffects = session.effects;
        assert(cmdEffects != null, "Pending effects array returned");
        assert(session.effects.length == 0, "Effects cleared after retrieval");
    }

    static function testTickAdvancement() {
        Sys.println("Testing tick time progression...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);
        session.newGame(false);
        var _ = session.effects;

        // Advance simulated time by 500ms (below ping interval)
        session.tick(1000500.0);
        assert(clock.nowMs() == 1000500.0, "Clock should advance to 1000500");

        // Advance simulated time past pingInterval (1000ms from start)
        session.tick(1002000.0);
        assert(clock.nowMs() == 1002000.0, "Clock should advance to 1002000");
    }

    static function testSaveAndReloadCycle() {
        Sys.println("Testing session save and reload cycle with SaveStore...");
        cleanupDir();
        var saveFile = TEST_DIR + "/session_save.dat";

        var clock = new Clock(1500000.0);
        var session1 = new OfflineSession(null, clock);
        session1.newGame(false);

        // Modify state via solver hotel
        session1.solver.hotel.money = 777777;
        session1.solver.hotel.gems = 333;

        // Save
        var envelope = new SaveEnvelope(session1.state, { sfx: false, music: true, lowq: false, confirmGems: true });
        SaveStore.write(saveFile, envelope);

        // Load into new session
        var loadedEnvelope = SaveStore.read(saveFile);
        assert(loadedEnvelope != null, "Envelope must be loaded");
        assert(loadedEnvelope.state.money == 777777, "Loaded money must match saved state");
        assert(loadedEnvelope.state.gems == 333, "Loaded gems must match saved state");

        var session2 = new OfflineSession(loadedEnvelope.state, clock);
        assert(session2.state.money == 777777, "Session2 state must match loaded money");
        assert(session2.state.gems == 333, "Session2 state must match loaded gems");

        cleanupDir();
    }

    public static function main() {
        Sys.println("--- Starting GameSessionContractTest ---");
        try {
            testSessionBootstrap();
            testCommandExecutionAndEffects();
            testTickAdvancement();
            testSaveAndReloadCycle();
            Sys.println("All " + assertsPassed + " assertions PASSED successfully!");
            Sys.exit(0);
        } catch (e:Dynamic) {
            Sys.println("UNHANDLED EXCEPTION: " + e);
            #if hl
            Sys.println(haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
            #end
            Sys.exit(1);
        }
    }
}
