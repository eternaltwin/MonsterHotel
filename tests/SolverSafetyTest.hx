package tests;

import Data;
import com.Protocol;
import com.SHotel;
import com.Solver;
import haxe.Serializer;
import haxe.Unserializer;

class SolverSafetyTest {
    static var assertions = 0;
    static var failures = 0;
    static var now = 1000000.0;

    static function assert(condition:Bool, message:String) {
        assertions++;
        if (!condition) {
            failures++;
            Sys.println("FAIL: " + message);
        }
    }

    static function makeSolver():Solver {
        var state = SHotel.makeNewHotelState(now);
        state.seed = 12345;
        return new Solver(state, now);
    }

    static function assertRefused(solver:Solver, command:GameCommand, error:SolverError) {
        var label = Std.string(command);
        var before = Serializer.run(solver.getHotelState());
        var effectsBefore = Serializer.run(solver.getLastEffectsCopy());
        var accepted = false;
        try {
            accepted = solver.doCommand(command);
        } catch (escaped:Dynamic) {
            assert(false, label + " must return a business error, escaped: " + escaped);
        }
        assert(!accepted, label + " must be refused");
        assert(Type.enumEq(solver.lastError, error), label + " expected " + error + ", got " + solver.lastError);
        assert(Serializer.run(solver.getHotelState()) == before, label + " must preserve the entire hotel state");
        assert(Serializer.run(solver.getLastEffectsCopy()) == effectsBefore, label + " must append no effects");
    }

    static function testInvalidQuantities() {
        for (item in [I_Cold, I_Bed(0)]) {
            for (quantity in [-1, 0, -2147483647 - 1]) {
                assertRefused(makeSolver(), DoBuyItem(item, quantity), IllegalAction);
            }
        }
        assertRefused(makeSolver(), DoBuyItem(I_Gem, 1), IllegalAction);
    }

    static function testInsufficientFunds() {
        assertRefused(makeSolver(), DoBuyItem(I_Cold, 11), NeedGems(11));
        assertRefused(makeSolver(), DoBuyItem(I_Bed(0), 1), NeedMoney(50000));
    }

    static function testOverflowProducts() {
        // 3 * 715827883 exceeds Int.MAX while its gem cost still fits.
        var solver = makeSolver();
        solver.hotel.gems = 2147483647;
        assertRefused(solver, DoBuyItem(I_Cold, 715827883), IllegalAction);

        // The gold product wraps negative, then positive, with 32-bit arithmetic.
        for (quantity in [42950, 100000]) {
            var solver = makeSolver();
            solver.hotel.money = 2147483647;
            assertRefused(solver, DoBuyItem(I_Bed(0), quantity), IllegalAction);
        }
    }

    static function testValidPurchases() {
        for (fromRoom in [false, true]) {
            var solver = makeSolver();
            solver.hotel.gems = 2;
            var command = fromRoom ? DoBuyItem(I_Cold, 2, 0, 0) : DoBuyItem(I_Cold, 2);
            assert(solver.doCommand(command), "Gem purchase at exact funds must succeed");
            assert(solver.hotel.gems == 0, "Two cold packs must cost two gems");
            assert(solver.hotel.countInventoryItem(I_Cold) == 8, "Two cold packs must grant six items, plus two initially owned");

            solver = makeSolver();
            solver.hotel.money = 100000;
            command = fromRoom ? DoBuyItem(I_Bed(0), 2, 0, 0) : DoBuyItem(I_Bed(0), 2);
            assert(solver.doCommand(command), "Gold purchase at exact funds must succeed");
            assert(solver.hotel.money == 0, "Two beds must cost 100000 gold");
            assert(solver.hotel.countInventoryItem(I_Bed(0)) == 3, "Two bed packs must grant two beds, plus one initially owned");
        }

        var solver = makeSolver();
        solver.hotel.money = 2147450000;
        assert(solver.doCommand(DoBuyItem(I_Bed(0), 42949)), "Largest representable bed cost must remain valid");
        assert(solver.hotel.money == 0, "Boundary purchase must deduct the exact cost");
        assert(solver.hotel.countInventoryItem(I_Bed(0)) == 42950, "Boundary purchase must grant the exact quantity, plus one initially owned");
    }

    static function testUnknownQuestBeforeMutation() {
        for (command in [DoPing, DoBuyItem(I_Cold, 1)]) {
            var solver = makeSolver();
            // Include a known quest first: every ID must be checked before applying.
            solver.hotel.curQuests.push({id: "first", ocount: 999, oparam: 0});
            solver.hotel.curQuests.push({id: "audit_unknown_quest", ocount: 1, oparam: 0});
            assertRefused(solver, command, UnknownTarget);
            assert(solver.hotel.curQuests.length == 2, "Refusal must preserve both quest records");
        }
    }

    static function testRefusalPreservesFollowingReplay() {
        var rejected = makeSolver();
        var state:HotelState = Unserializer.run(Serializer.run(rejected.getHotelState()));
        var control = new Solver(state, now);
        assertRefused(rejected, DoBuyItem(I_Cold, -1), IllegalAction);
        assert(rejected.doCommand(DoPrepareHotel(0)), "Replay after refusal must succeed");
        assert(control.doCommand(DoPrepareHotel(0)), "Control replay must succeed");
        assert(Serializer.run(rejected.getHotelState()) == Serializer.run(control.getHotelState()), "Refusal must preserve the following random replay");
        assert(Serializer.run(rejected.getLastEffectsCopy()) == Serializer.run(control.getLastEffectsCopy()), "Refusal must preserve following effects and random draws");
    }

    static function main() {
        Data.load(sys.io.File.getContent("res/data/data.cdb"));
        testInvalidQuantities();
        testInsufficientFunds();
        testOverflowProducts();
        testValidPurchases();
        testUnknownQuestBeforeMutation();
        testRefusalPreservesFollowingReplay();
        if (failures > 0) throw '$failures failures in $assertions assertions';
        Sys.println('SolverSafetyTest passed ($assertions assertions).');
    }
}
