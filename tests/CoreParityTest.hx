package tests;

import com.Protocol;
import com.GameData;
import com.Solver;
import mh.core.OfflineSession;

class CoreParityTest {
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

    static function testScenario1Tranquillity() {
        Sys.println("Scenario 1: Testing Tranquillity (+2 per empty adjacent tile, 0 to +8)...");
        var state = loadFixtureState();
        var solver = new Solver(state, 1000000.0);

        // Case A: Room (5, 5) is fully isolated (4 empty neighbor sides: left, right, top, bottom)
        var roomIsolated = solver.hotel.getRoom(5, 5);
        assert(roomIsolated != null);
        assert(roomIsolated.getIsolation() == 4, "Fully isolated room should have isolation 4");

        // Install Client 1 into (5, 5)
        var ok = solver.doCommand(DoInstallClient(1, 5, 5));
        assert(ok, "DoInstallClient to (5, 5) should succeed");

        var c1 = solver.hotel.getClient(1);
        assert(c1 != null);
        assert(c1.hasHappinessMod(HM_Isolation), "Client in isolated room must have HM_Isolation");

        var mod = c1.getHappinessMod(HM_Isolation);
        assert(mod == 8, 'Expected +8 isolation bonus, got $mod');

        // Case B: Bedroom (1, 1) has 2 occupied neighbors ((0, 1) and (1, 2)) and 2 empty sides ((2, 1) and (1, 0))
        var room2 = solver.hotel.getRoom(1, 1);
        assert(room2 != null);
        assert(room2.getIsolation() == 2, 'Expected isolation 2, got ${room2.getIsolation()}');

        var ok2 = solver.doCommand(DoInstallClient(2, 1, 1));
        assert(ok2, "DoInstallClient to (1, 1) should succeed");

        var c2 = solver.hotel.getClient(2);
        assert(c2.hasHappinessMod(HM_Isolation));
        var mod2 = c2.getHappinessMod(HM_Isolation);
        assert(mod2 == 4, 'Expected +4 isolation bonus, got $mod2');

        // Case C: Build rooms surrounding a bedroom on all 4 sides -> isolation = 0 (0 bonus)
        // Let's create an isolated bedroom at (10, 10)
        solver.hotel.money = 100000;
        solver.hotel.addRoom(10, 10, R_Bedroom);
        solver.hotel.addRoom(9, 10, R_Bedroom);  // Left
        solver.hotel.addRoom(11, 10, R_Bedroom); // Right
        solver.hotel.addRoom(10, 9, R_Bedroom);  // Bottom
        solver.hotel.addRoom(10, 11, R_Bedroom); // Top

        var roomSurrounded = solver.hotel.getRoom(10, 10);
        assert(roomSurrounded.getIsolation() == 0, 'Expected 0 isolation for fully surrounded room, got ${roomSurrounded.getIsolation()}');

        var ok3 = solver.doCommand(DoInstallClient(3, 10, 10));
        assert(ok3, "DoInstallClient to (10, 10) should succeed");

        var c3 = solver.hotel.getClient(3);
        assert(!c3.hasHappinessMod(HM_Isolation), "Client with 0 isolation should not have HM_Isolation");
    }

    static function testScenario2MovingGuest() {
        Sys.println("Scenario 2: Testing moving a guest (-2 move penalty with HM_Moved)...");
        var state = loadFixtureState();
        var solver = new Solver(state, 1000000.0);

        // Place Client 1 into Room (0, 1)
        var okInstall = solver.doCommand(DoInstallClient(1, 0, 1));
        assert(okInstall);

        var c = solver.hotel.getClient(1);
        assert(c.room.cx == 0 && c.room.cy == 1);
        assert(!c.hasHappinessMod(HM_Moved), "Client should not have HM_Moved initially");

        var happinessBefore = c.getHappiness();
        var isolationBefore = solver.hotel.getRoom(0, 1).getIsolation();

        // Move client from (0, 1) to (0, 2)
        var isolationAfter = solver.hotel.getRoom(0, 2).getIsolation();
        var okMove = solver.doCommand(DoMoveClient(0, 1, 0, 2));
        assert(okMove, "DoMoveClient should succeed");

        // Verify client position and room occupancy
        assert(c.room.cx == 0 && c.room.cy == 2, "Client should be at new room coordinates");
        assert(!solver.hotel.getRoom(0, 1).hasClient(), "Old room should now be empty");
        assert(solver.hotel.getRoom(0, 2).hasClient(), "New room should now have client");

        // Verify -2 move penalty
        assert(c.hasHappinessMod(HM_Moved), "Client must have HM_Moved modifier");
        var moveMod = c.getHappinessMod(HM_Moved);
        assert(moveMod == -2, 'HM_Moved modifier must be -2, got $moveMod');

        // Happiness delta should be: (isolationAfter - isolationBefore) * 2 - 2
        var expectedDelta = (isolationAfter - isolationBefore) * GameData.ISOLATION_POWER - 2;
        assert(c.getHappiness() - happinessBefore == expectedDelta, 'Expected happiness delta $expectedDelta, got ${c.getHappiness() - happinessBefore}');

        // Verify invalid moves fail
        // 1. Move to already occupied room (0, 2 -> 0, 2)
        var okSelf = solver.doCommand(DoMoveClient(0, 2, 0, 2));
        assert(!okSelf, "Moving to same occupied room should fail");
        assert(solver.lastError == AlreadyOccupied);

        // 2. Move non-existent client from empty room
        var okEmpty = solver.doCommand(DoMoveClient(0, 1, 1, 1));
        assert(!okEmpty, "Moving from empty room should fail");
        assert(solver.lastError == UnknownClient);
    }

    static function testScenario3ConstructionRefusal() {
        Sys.println("Scenario 3: Testing construction refusal when insufficient gold vs success...");
        var state = loadFixtureState();
        var solver = new Solver(state, 1000000.0);

        var cost = GameData.getRoomCost(R_Bedroom, solver.hotel.countRooms(R_Bedroom));
        assert(cost > 0, "Room cost should be positive");

        // Case A: Insufficient gold
        solver.hotel.money = cost - 50;
        var okFail = solver.doCommand(DoCreateRoom(0, 3, R_Bedroom));
        assert(!okFail, "DoCreateRoom should fail when money is insufficient");
        assert(solver.lastError != null);

        switch (solver.lastError) {
            case NeedMoney(req):
                assert(req == cost, 'Expected NeedMoney($cost), got NeedMoney($req)');
            default:
                assert(false, 'Expected NeedMoney error, got ${solver.lastError}');
        }
        assert(!solver.hotel.hasRoom(0, 3), "Room should not be created on failure");

        // Case B: Sufficient gold
        solver.hotel.money = cost + 100;
        var okSuccess = solver.doCommand(DoCreateRoom(0, 3, R_Bedroom));
        assert(okSuccess, "DoCreateRoom should succeed with sufficient money");
        assert(solver.lastError == null);
        assert(solver.hotel.money == 100, "Money should be deducted by exact room cost");
        assert(solver.hotel.hasRoom(0, 3), "Room should exist in hotel");
        assert(solver.hotel.getRoom(0, 3).constructing, "Room should be in constructing state");
    }

    static function testScenario4DepartureVsCheckout() {
        Sys.println("Scenario 4: Testing guest departure ready state vs checkout gold collection...");
        var state = loadFixtureState();
        var solver = new Solver(state, 1000000.0);

        // Install Client 1 into room (0, 1)
        var okInstall = solver.doCommand(DoInstallClient(1, 0, 1));
        assert(okInstall);

        var c = solver.hotel.getClient(1);
        assert(c != null);
        assert(!c.done, "Client should not be done initially");

        // Case A: Attempt early departure / checkout before stay duration elapsed
        var okEarly = solver.doCommand(DoClientDeparture(1));
        assert(!okEarly, "DoClientDeparture must be refused when client is not done");
        assert(solver.lastError == IllegalTarget, "lastError should be IllegalTarget when client is not done");

        // Case B: Advance time past stay duration -> departure ready state
        var initialMoney = solver.hotel.money;
        solver.updateRealTime(solver.getRealTime() + c.stayDuration + 1000.0);

        // Verify client is now in the departure ready state
        assert(c.done, "Client should now be done (departure ready state)");

        // Case C: Checkout and gold collection
        var okCheckout = solver.doCommand(DoClientDeparture(1));
        assert(okCheckout, "DoClientDeparture should succeed when client is done");
        assert(solver.lastError == null);

        // Verify hotel collected the gold payment
        assert(solver.hotel.money > initialMoney, "Hotel money should have increased by client payment");

        // Verify client has departed room
        assert(!solver.hotel.getRoom(0, 1).hasClient(), "Room should be vacated after departure");
    }

    public static function main() {
        Sys.println("--- Starting CoreParityTest ---");
        OfflineSession.initData();

        testScenario1Tranquillity();
        testScenario2MovingGuest();
        testScenario3ConstructionRefusal();
        testScenario4DepartureVsCheckout();

        Sys.println('All tests passed successfully ($assertsPassed assertions)!');
    }
}
