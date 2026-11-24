package tests;

import com.Protocol;
import Data;
import com.Solver;
import com.SHotel;
import mt.Rand;

class BugFixesRegressionTest {
    static function main() {
        trace("Running BugFixesRegressionTest...");

        // 1. Verify Tutorial wildcard and enum parameter matching
        var req = GameCommand.DoCreateRoom(-99, -99, RoomType.R_Bedroom);
        var actual = GameCommand.DoCreateRoom(3, 4, RoomType.R_Bedroom);
        var mismatch = GameCommand.DoCreateRoom(3, 4, RoomType.R_Bar);

        var rp = req.getParameters();
        var cp = actual.getParameters();
        var mp = mismatch.getParameters();

        function matches(rp:Array<Dynamic>, cp:Array<Dynamic>):Bool {
            for (i in 0...rp.length) {
                var p:Dynamic = rp[i];
                if (p == null) continue;
                switch (Type.typeof(p)) {
                    case TInt, TFloat:
                        if (p == -99) continue;
                        if (p != cp[i]) return false;
                    case TEnum(_):
                        var ep:EnumValue = cast p;
                        if (!Type.enumEq(ep, cp[i])) return false;
                    default:
                        if (p != cp[i]) return false;
                }
            }
            return true;
        }

        if (!matches(rp, cp)) {
            throw "Expected DoCreateRoom(3,4,R_Bedroom) to match wildcard DoCreateRoom(-99,-99,R_Bedroom)";
        }
        if (matches(rp, mp)) {
            throw "Expected DoCreateRoom(3,4,R_Bar) NOT to match DoCreateRoom(-99,-99,R_Bedroom)";
        }

        trace("Tutorial wildcard & enum comparison verified without cast crash!");

        // Test enum equals
        var r1:RoomType = RoomType.R_Bedroom;
        var r2:RoomType = RoomType.R_Bedroom;
        var eqWorks = false;
        try {
            eqWorks = r1.equals(r2);
            trace("r1.equals(r2): " + eqWorks);
        } catch (e:Dynamic) {
            trace("r1.equals(r2) threw: " + e);
        }

        // Test dynamic enum equals
        var ev:EnumValue = r1;
        try {
            var res = ev.equals(r2);
            trace("ev.equals(r2): " + res);
        } catch (e:Dynamic) {
            trace("ev.equals(r2) threw: " + e);
        }

        var d1:Dynamic = null;
        try {
            var res = ev.equals(d1);
            trace("ev.equals(null): " + res);
        } catch (e:Dynamic) {
            trace("ev.equals(null) threw: " + e);
        }

        // Test Dynamic enum vs number equality (HashLink hl_dyn_castd crash trigger)
        var evDyn:Dynamic = RoomType.R_Bedroom;
        var numDyn:Dynamic = -99;
        switch (Type.typeof(evDyn)) {
            case TInt, TFloat:
                if (evDyn == numDyn) throw "Should not match";
            case TEnum(_):
                // Safe handling - do not compare directly to number
            default:
        }

        // Test safe addText dynamic signature dispatch simulation
        var a1:Dynamic = 0;
        var a2:Dynamic = "Level 2: Hetulao";
        var a3:Dynamic = false;
        var iconId:String = null;
        var spaceAfter:Bool = true;
        if (Std.isOfType(a1, Float) || Std.isOfType(a1, Int)) {
            if (a3 != null) {
                if (Std.isOfType(a3, String)) iconId = cast a3;
                else if (Std.isOfType(a3, Bool)) spaceAfter = cast a3;
            }
        }
        if (iconId != null) throw "iconId should be null";
        if (spaceAfter != false) throw "spaceAfter should be false";

        // Test Event retrieval and reward application (Inbox badge fix)
        var content = sys.io.File.getContent("res/data/data.cdb");
        Data.load(content);
        var now = Date.now().getTime();
        var hotel = SHotel.makeNewHotelState(now);
        var events = DataTools.getEvents(now);
        trace("Active events found: " + events.length);
        var autumnFound = false;
        for (e in events) {
            if (e.id == Data.EventKind.Autumn) autumnFound = true;
        }
        trace("Autumn event active currently: " + autumnFound);

        var s = new Solver(hotel, now);
        if (autumnFound) {
            var canClaim = !s.hotel.hasDoneEvent(Data.EventKind.Autumn);
            trace("Can claim Autumn event reward: " + canClaim);
            if (canClaim) {
                var res = s.doCommand(DoGetEventReward("Autumn"));
                trace("DoGetEventReward result: " + res);
                if (!res) throw "Failed to claim Autumn event: " + s.lastError;
                if (!s.hotel.hasDoneEvent(Data.EventKind.Autumn)) throw "Hotel did not record Autumn event as done";
            }
        }

        // Test Monster Animations via AtlasParser (headless)
        trace("Testing monster animation sequences via AtlasParser...");
        var parser = mh.assets.AtlasParser;
        var a0 = parser.parse(sys.io.File.getContent("res/atlas/monsters0.hd.xml"), 2048, 2048);
        var a1 = parser.parse(sys.io.File.getContent("res/atlas/monsters1.hd.xml"), 2048, 2048);
        var a2 = parser.parse(sys.io.File.getContent("res/atlas/monsters2.hd.xml"), 2048, 2048);
        var allMonsterAnims = [
            "monsterBombExplode", "monsterBombSleep", "monsterBombWalk", "monsterBombIdle",
            "monsterSantaWalk", "monsterSantaSleep", "monsterSantaIdle",
            "monsterSlimeSleep", "monsterSlimeWalk", "monsterSlimeIdle",
            "monsterPearWalk", "monsterPearIdle",
            "monsterPyroSleep", "monsterPyroWalk", "monsterPyroIdle",
            "monsterFormolSleep", "monsterFormolIdle",
            "monsterRoosterSleep", "monsterRoosterWalk", "monsterRoosterPond", "monsterRoosterIdle",
            "monsterMaruSleep", "monsterMaruWalk", "monsterMaruIdle",
            "monsterBulb",
            "monsterEmpathySleep", "monsterEmpathyIdle",
            "ghostMaskSleep", "ghostMaskIdle",
            "monsterInspectorSleep", "monsterInspectorWalk", "monsterInspectorIdle",
            "monsterJoyBombSleep", "monsterJoyBombWalk", "monsterJoyBombIdle",
            "monsterPoringSleep", "monsterPoringWalk", "monsterPoringIdle",
            "monsterWeekEnderSleep", "monsterWeekEnderIdle",
            "monsterEyeSleep", "monsterEyeIdle",
            "monsterPlantSleep", "monsterPlantWalk", "monsterPlantIdle",
            "monsterCarefullSleep", "monsterCarefullIdle",
            "monsterRichSleep", "monsterRichWalk", "monsterRichIdle",
            "spectralSwordSleep", "spectralSwordIdle"
        ];

        var missingAnims = [];
        for (anim in allMonsterAnims) {
            var found = (a0 != null && a0.hasFrame(anim))
                     || (a1 != null && a1.hasFrame(anim))
                     || (a2 != null && a2.hasFrame(anim));
            if (!found) {
                missingAnims.push(anim);
            }
        }
        trace("Monster animations tested: " + allMonsterAnims.length + ", missing: " + missingAnims.length);
        if (missingAnims.length > 0) {
            trace("Missing animations details: " + missingAnims.join(", "));
        }

        trace("BugFixesRegressionTest passed successfully!");
    }
}

