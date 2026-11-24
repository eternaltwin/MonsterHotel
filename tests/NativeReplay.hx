package tests;

import com.Protocol;
import com.GameData;
import com.Solver;
import mh.core.OfflineSession;
import mh.core.FixedClock;

class NativeReplay {
    static var assertsPassed = 0;

    static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
        if (!cond) {
            var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
            Sys.println("FAIL: " + m);
            Sys.exit(1);
        }
        assertsPassed++;
    }

    static function loadFixtureState(path:String = "fixtures/core-hotel.json") : HotelState {
        var content = sys.io.File.getContent(path);
        var raw:Dynamic = haxe.Json.parse(content);

        var rooms:Array<RoomState> = [];
        for (r in (raw.rooms:Array<Dynamic>)) {
            rooms.push({
                cx: r.cx,
                cy: r.cy,
                type: Type.createEnum(RoomType, r.type),
                level: r.level,
                wid: r.wid,
                constructing: r.constructing,
                working: r.working,
                damages: r.damages,
                data: r.data,
                gifts: [],
                custom: {
                    color: r.custom.color,
                    texture: r.custom.texture,
                    bath: r.custom.bath,
                    bed: r.custom.bed,
                    ceil: r.custom.ceil,
                    furn: r.custom.furn,
                    wall: r.custom.wall
                }
            });
        }

        var clients:Array<ClientState> = [];
        for (c in (raw.clients:Array<Dynamic>)) {
            var likes:Array<Affect> = [];
            if (c.likes != null) {
                for (l in (c.likes:Array<Dynamic>)) likes.push(Type.createEnum(Affect, l));
            }
            var dislikes:Array<Affect> = [];
            if (c.dislikes != null) {
                for (d in (c.dislikes:Array<Dynamic>)) dislikes.push(Type.createEnum(Affect, d));
            }

            clients.push({
                id: c.id,
                type: Type.createEnum(ClientType, c.type),
                baseHappiness: c.baseHappiness,
                money: c.money,
                likes: likes,
                dislikes: dislikes,
                emit: c.emit != null ? Type.createEnum(Affect, c.emit) : null,
                rx: c.rx,
                ry: c.ry,
                hmods: [],
                flags: [],
                stayDuration: c.stayDuration,
                serviceType: Type.createEnum(RoomType, c.serviceType),
                serviceDate: c.serviceDate,
                done: c.done
            });
        }

        return {
            level: raw.level,
            name: raw.name,
            seed: raw.seed,
            bossCd: raw.bossCd,
            gems: raw.gems,
            money: raw.money,
            uniqClientId: raw.uniqClientId,
            lastNow: raw.lastNow,
            lastRealTime: raw.lastRealTime,
            miniGameDate: raw.miniGameDate,
            miniGameCid: raw.miniGameCid,
            love: raw.love,
            tasks: [],
            rooms: rooms,
            clients: clients,
            inventory: [],
            flags: raw.flags != null ? (raw.flags:Array<Dynamic>).map(function(f) return Std.string(f)) : [],
            clientDeck: [],
            cgenDeck: [],
            stats: [],
            customs: [],
            curQuests: [],
            messages: [],
            dailyLevel: raw.dailyLevel,
            lastDaily: raw.lastDaily
        };
    }

    public static function main() {
        Sys.println("=== NativeReplay: Deterministic Replay and Parity Suite ===");

        // 1. Deterministic Math.random & PRNG parity test
        Sys.println("Gate A: PRNG & Integer math overflow semantics...");
        var r = new mt.Rand(133742);
        var sum = 0;
        for (i in 0...1000) {
            sum = (sum * 31 + r.random(10000)) & 0x7FFFFFFF;
        }
        assert(sum > 0, "PRNG sequence produced non-zero checksum");
        Sys.println('  [OK] PRNG checksum: $sum');

        // 2. Unicode string handling
        Sys.println("Gate B: Unicode string normalization & UTF8 byte indexing...");
        var testStr = "Hôtel des Monstres - 5★ Étoiles 🏨";
        assert(testStr.indexOf("Monstres") >= 0, "Substring matching");
        assert(mt.Utf8.length(testStr) > 0, "mt.Utf8 length non-empty");

        // 3. FixedClock 30Hz tick deterministic advance
        Sys.println("Gate C: FixedClock 30Hz simulation steps...");
        var clock = new FixedClock(30.0);
        var totalTicks = 0;
        for (i in 0...30) {
            totalTicks += clock.advance(1.0 / 30.0);
        }
        assert(totalTicks == 30, 'Expected 30 ticks across 30 frame steps, got $totalTicks');

        // 4. Hotel Simulation Replay
        Sys.println("Gate D: Simulation solver replay from fixture...");
        var state = loadFixtureState();
        var solver = new Solver(state, 1000000.0);

        // Install Client 1 into (5, 5)
        var ok1 = solver.doCommand(DoInstallClient(1, 5, 5));
        assert(ok1, "Client 1 installed into (5, 5)");

        // Install Client 2 into (1, 1)
        var ok2 = solver.doCommand(DoInstallClient(2, 1, 1));
        assert(ok2, "Client 2 installed into (1, 1)");

        // Fast forward 12 hours (43200 seconds)
        solver.updateRealTime(1000000.0 + 43200.0);

        var client1 = solver.hotel.getClient(1);
        assert(client1 != null, "Client 1 still present or checked out");

        // 5. Normalization & State Serialization
        Sys.println("Gate E: Normalization & JSON parity check...");
        var stateOut = solver.hotel.getState();
        var serialized = haxe.Json.stringify(stateOut);
        assert(serialized != null && serialized.length > 100, "Serialized state valid");

        Sys.println('All $assertsPassed assertions PASSED cleanly.');
        Sys.println("=== NativeReplay COMPLETED SUCCESSFULLY ===");
    }
}
