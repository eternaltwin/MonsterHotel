package tests;

import com.Protocol;
import com.GameData;
import mh.core.Clock;
import mh.core.OfflineSession;

class OfflineSessionTest {
    static var assertsPassed = 0;

    static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
        if (!cond) {
            var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
            Sys.println("FAIL: " + m);
            Sys.exit(1);
        }
        assertsPassed++;
    }

    static function testNewGameProd() {
        Sys.println("Testing newGame(true)...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);
        session.newGame(true);

        assert(session.state != null);
        assert(session.state.level == 0);
        assert(session.state.money == GameData.START_MONEY);
        assert(session.state.gems == GameData.START_GEMS);
        assert(session.state.love == GameData.START_LOVE);
        assert(session.state.rooms.length > 0);
        assert(session.lastError == null);

        var score = session.getScore();
        assert(score >= 0);

        // Verify effects consumed once
        var effs1 = session.effects;
        assert(effs1.length > 0, "Expected initial setup effects");
        var effs2 = session.effects;
        assert(effs2.length == 0, "Effects should be consumed once");
    }

    static function testNewGameDev() {
        Sys.println("Testing newGame(false)...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);
        session.newGame(false);

        assert(session.state != null);
        assert(session.state.level == 10);
        assert(session.state.money == 500000);
        assert(session.state.gems == 100);
    }

    static function testClientReadyAndInstall() {
        Sys.println("Testing DoClientReady & install client...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);
        session.newGame(true);

        // Execute DoClientReady
        var okReady = session.execute(DoClientReady);
        assert(okReady, "DoClientReady should succeed");
        assert(session.lastError == null);

        // Prepare hotel so clients arrive in queue
        var okPrep = session.execute(DoPrepareHotel(0));
        assert(okPrep, "DoPrepareHotel should succeed");

        // Now queue in lobby (cx=0, cy=0) should have waiting clients
        var waitingClients = session.state.clients.filter(function(c) return c.rx == 0 && c.ry == 0);
        assert(waitingClients.length > 0, "Lobby queue should have arrived clients");

        // Find a bedroom
        var bedroom = session.state.rooms.filter(function(r) return r.type == R_Bedroom)[0];
        assert(bedroom != null, "Should have a bedroom");

        // Install client into bedroom
        var clientToInstall = waitingClients[0];
        var okInstall = session.execute(DoInstallClient(clientToInstall.id, bedroom.cx, bedroom.cy));
        assert(okInstall, "DoInstallClient should succeed");
        assert(session.lastError == null);

        // Verify client is installed in bedroom
        var installed = session.state.clients.filter(function(c) return c.id == clientToInstall.id)[0];
        assert(installed != null);
        assert(installed.rx == bedroom.cx && installed.ry == bedroom.cy);
    }

    static function testInvalidCommand() {
        Sys.println("Testing invalid command...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);
        session.newGame(true);

        // Attempt invalid command: destroy non-existent room
        var ok = session.execute(DoDestroyRoom(99, 99));
        assert(!ok, "DoDestroyRoom(99, 99) should fail");
        assert(session.lastError != null, "lastError should be set on failure");
        assert(session.lastError == UnknownTarget || session.lastError == IllegalAction);

        // Attempt to destroy lobby (cx=0, cy=0)
        var okLobby = session.execute(DoDestroyRoom(0, 0));
        assert(!okLobby, "Destroying lobby should fail");
        assert(session.lastError != null);
    }

    static function testTimeCatchupAndPing() {
        Sys.println("Testing time catchup and ping...");
        var clock = new Clock(1000000.0);
        var session = new OfflineSession(null, clock);
        session.newGame(true);

        // Consume initial effects
        session.effects;

        // Advance clock by 5 seconds
        clock.advance(5000.0);
        session.tick(clock.nowMs());

        // Should have executed ping and processed time catchup
        assert(session.state.lastRealTime >= 1005000.0);
        assert(session.lastError == null);
    }

    public static function main() {
        Sys.println("--- Starting OfflineSessionTest ---");
        testNewGameProd();
        testNewGameDev();
        testClientReadyAndInstall();
        testInvalidCommand();
        testTimeCatchupAndPing();
        Sys.println('All tests passed successfully ($assertsPassed assertions)!');
    }
}
