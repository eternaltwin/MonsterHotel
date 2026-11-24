package tests;

import com.Protocol;
import com.SHotel;
import mh.core.OfflineSession;
import mh.save.SaveEnvelope;
import mh.save.SaveStore;

class SaveStoreTest {
    static var assertsPassed = 0;
    static inline var TEST_DIR = "temp_save_tests";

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

    static function testRoundTrip() {
        Sys.println("Testing round-trip serialization/deserialization...");
        var savePath = TEST_DIR + "/roundtrip.dat";
        var state = SHotel.makeNewHotelState(1234567.0);
        var envelope = new SaveEnvelope(state, { sfx: true, music: false, lowq: true, confirmGems: true });

        SaveStore.write(savePath, envelope);
        assert(sys.FileSystem.exists(savePath), "Save file should exist");

        var loaded = SaveStore.read(savePath);
        assert(loaded != null);
        assert(loaded.schemaVersion == SaveEnvelope.CURRENT_SCHEMA_VERSION);
        assert(loaded.dataVersion == Protocol.DATA_VERSION);
        assert(loaded.state.level == state.level);
        assert(loaded.state.money == state.money);
        assert(loaded.state.gems == state.gems);
        assert(loaded.state.rooms.length == state.rooms.length);
        assert(loaded.state.seed == state.seed);
        assert(loaded.settings.music == false);
        assert(loaded.settings.sfx == true);
    }

    static function testCorruptionRecovery() {
        Sys.println("Testing corruption recovery from .bak...");
        var savePath = TEST_DIR + "/recovery.dat";
        var bakPath = savePath + ".bak";

        // 1. Initial write
        var state1 = SHotel.makeNewHotelState(1000000.0);
        state1.money = 11111;
        var env1 = new SaveEnvelope(state1);
        SaveStore.write(savePath, env1);

        // 2. Second write (env1 moves to .bak)
        var state2 = SHotel.makeNewHotelState(1000000.0);
        state2.money = 22222;
        var env2 = new SaveEnvelope(state2);
        SaveStore.write(savePath, env2);

        assert(sys.FileSystem.exists(bakPath), ".bak file should exist after second write");

        // Verify primary currently has 22222
        var loaded2 = SaveStore.read(savePath);
        assert(loaded2.state.money == 22222);

        // 3. Corrupt primary file with invalid garbage data
        sys.io.File.saveContent(savePath, "CORRUPTED_DATA_HEADER_GARBAGE!#$%%^&*");

        // 4. Read should automatically recover from .bak (which has 11111)
        var recovered = SaveStore.read(savePath);
        assert(recovered != null, "Should recover from .bak");
        assert(recovered.state.money == 11111, "Recovered data should match backup state");
    }

    static function testVersionRejection() {
        Sys.println("Testing future version rejection...");
        var savePath = TEST_DIR + "/future.dat";
        var state = SHotel.makeNewHotelState(1000000.0);

        // 1. Attempt writing future data version
        var futureEnv = new SaveEnvelope(state, null, SaveEnvelope.CURRENT_SCHEMA_VERSION, 9999);
        var writeFailed = false;
        try {
            SaveStore.write(savePath, futureEnv);
        } catch (e:Dynamic) {
            writeFailed = true;
        }
        assert(writeFailed, "Writing future data version should throw");
        assert(!sys.FileSystem.exists(savePath), "Future save file should not be created");

        // 2. Attempt reading file with future data version
        var rawFuture = {
            schemaVersion: 1,
            dataVersion: 9999,
            savedAtMs: 1000000.0,
            settings: {},
            state: state
        };
        sys.io.File.saveContent(savePath, haxe.Serializer.run(rawFuture));

        var readFailed = false;
        try {
            SaveStore.read(savePath);
        } catch (e:Dynamic) {
            readFailed = true;
        }
        assert(readFailed, "Reading future data version should throw");
    }

    static function testOlderVersionMigration() {
        Sys.println("Testing older version migration via patchState...");
        var savePath = TEST_DIR + "/migration.dat";
        var state = SHotel.makeNewHotelState(1000000.0);

        // In version 41 -> 43:
        // Level >= 11 gets "f_quests" added to flags
        // R_StockBoost gets data = GameData.getStockMax(r.type, r.level)
        state.level = 15;
        state.flags = state.flags.filter(function(f) return f != "f_quests");

        var boostRoom = state.rooms.filter(function(r) return r.type == R_StockBoost)[0];
        assert(boostRoom != null);
        boostRoom.data = 0;

        // Save with dataVersion 41
        var rawV41 = {
            schemaVersion: 1,
            dataVersion: 41,
            savedAtMs: 1000000.0,
            settings: { sfx: true },
            state: state
        };
        sys.io.File.saveContent(savePath, haxe.Serializer.run(rawV41));

        // Read and auto-migrate
        var migrated = SaveStore.read(savePath);
        assert(migrated != null);
        assert(migrated.dataVersion == Protocol.DATA_VERSION, "dataVersion should be migrated to current Protocol.DATA_VERSION (43)");

        // Verify that patchState v41 -> 43 added "f_quests"
        assert(migrated.state.flags.indexOf("f_quests") >= 0, "Flags should contain f_quests after migration");

        // Verify that patchState v41 -> 43 updated R_StockBoost data
        var migratedBoost = migrated.state.rooms.filter(function(r) return r.type == R_StockBoost)[0];
        assert(migratedBoost.data > 0, "StockBoost data should have been patched from 0 to stock max");
    }

    public static function main() {
        Sys.println("--- Starting SaveStoreTest ---");
        OfflineSession.initData();
        cleanupDir();

        testRoundTrip();
        testCorruptionRecovery();
        testVersionRejection();
        testOlderVersionMigration();

        cleanupDir();
        Sys.println('All tests passed successfully ($assertsPassed assertions)!');
    }
}
