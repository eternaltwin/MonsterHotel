package tests;

import Data;
import com.GameData;
import com.Protocol;

class EndgameTest {
    static function main() {
        Data.load(sys.io.File.getContent("res/data/data.cdb"));
        var exportPath = Sys.getEnv("MH_ENDGAME_FIXTURE");
        if (exportPath != null) {
            // Leave enough time for the last command to run against the live server clock.
            playLevel(24, Date.now().getTime() - DateTools.minutes(7), (state, action) -> {
                var fixture = {state:state, command:{tag:action.getName(), args:action.getParameters()}};
                sys.io.File.saveContent(exportPath, haxe.Json.stringify(mh.net.WireCodec.encode(fixture)));
            });
            return;
        }
        for (level in 20...26) {
            var boss = DataTools.getBoss(level);
            if (boss.perk != null && boss.perk.id == Data.ClientPerkKind.IMPOSSIBLE)
                throw 'Level $level has an impossible boss';
            if (boss.requiredClients <= 0) throw 'Level $level has no boss cooldown';
        }
        if (Data.Boss.all[22].perk.id != Data.ClientPerkKind.IMPOSSIBLE) throw "Historical data mutated";
        for (level in 20...26) {
            var state = com.SHotel.makeNewHotelState(1000000.0);
            state.level = level;
            state.uniqClientId = 100;
            var hotel = new com.SHotel(state);
            var inspector = hotel.generateWaitingClient(C_Inspector, false);
            if (inspector.hasPerk(Data.ClientPerkKind.IMPOSSIBLE)) throw 'Inspector at $level cannot succeed';
            if (inspector.baseHappiness != DataTools.getBoss(level).happiness) throw 'Wrong inspector at $level';
        }
        if (DataTools.getBoss(21) != Data.Boss.all[21]) throw "Earlier boss changed";
        if (DataTools.getBoss(23) != Data.Boss.all[23]) throw "Later boss changed";
        if (GameData.clientUnlocked(22, C_Sad) || !GameData.clientUnlocked(23, C_Sad)) throw "Sad unlock";
        if (GameData.clientUnlocked(23, C_Cat) || !GameData.clientUnlocked(24, C_Cat)) throw "Cat unlock";
        var atlas = sys.io.File.getContent("res/atlas/monsters0.hd.xml");
        for (anim in ["monsterSadIdle", "monsterSadWalk", "monsterSadCry", "monsterCatIdle", "monsterCatWalk"])
            if (atlas.indexOf(anim) < 0) throw 'Missing animation $anim';
        var parsed = mh.assets.AtlasParser.parse(atlas, 2048, 2048);
        for (animation in ["monsterSadIdle", "monsterSadWalk", "monsterSadCry", "monsterMaruIdle", "monsterMaruWalk"])
            if (parsed.getFrames(animation).length < 2) throw 'Missing playable sequence $animation';
        var groom = sys.io.File.getContent("res/atlas/monsters2.hd.xml");
        for (anim in ["groomCatIdle", "groomCatWalk", "groomCatCleaning", "groomCatHoover"])
            if (groom.indexOf(anim) < 0) throw 'Missing groom animation $anim';
        if (!DataTools.hasEvent(Data.EventKind.ChristmasDay, Date.fromString("2026-12-25 12:00:00").getTime(), false)) throw "Christmas should recur";
        if (DataTools.hasEvent(Data.EventKind.ChristmasDay, Date.fromString("2026-07-25 12:00:00").getTime(), false)) throw "Christmas outside season";
        for (date in ["2026-10-25 00:00:00", "2026-10-31 23:59:59", "2027-10-31 12:00:00"]) {
            var state = com.SHotel.makeNewHotelState(Date.fromString(date).getTime());
            state.level = 10;
            state.uniqClientId = 100;
            var hotel = new com.SHotel(state);
            hotel.applyEffect(ClientArrived(null));
            if (!hotel.hasClient(C_Halloween)) throw 'Halloween missing on $date';
            hotel.applyEffect(ClientArrived(null));
            var count = 0;
            for (c in hotel.clients) if (c.type == C_Halloween) count++;
            if (count != 1) throw "Halloween cooldown ignored";
        }
        for (date in ["2026-10-24 23:59:59", "2026-11-01 00:00:00"]) {
            var state = com.SHotel.makeNewHotelState(Date.fromString(date).getTime());
            state.level = 10;
            var hotel = new com.SHotel(state);
            hotel.applyEffect(ClientArrived(null));
            if (hotel.hasClient(C_Halloween)) throw 'Halloween outside season: $date';
        }
        var beginner = com.SHotel.makeNewHotelState(Date.fromString("2026-10-31 12:00:00").getTime());
        beginner.level = 0;
        var beginnerHotel = new com.SHotel(beginner);
        beginnerHotel.applyEffect(ClientArrived(null));
        if (beginnerHotel.hasClient(C_Halloween)) throw "Halloween arrived before inbox unlock";
        var now = Date.fromString("2026-07-01 12:00:00").getTime();
        for (level in 20...25) playLevel(level, now);
        trace("EndgameTest passed");
    }

    static function command(solver:com.Solver, action:GameCommand) {
        if (!solver.doCommand(action)) throw 'Level ${solver.hotel.level}, $action rejected: ${solver.lastError}';
    }

    static function playLevel(level:Int, now:Float, ?saveFinalBeer:(HotelState, GameCommand)->Void) {
        var alcoholic = level == 22 || level == 23;
        var state = com.SHotel.makeNewHotelState(now);
        state.level = level;
        state.seed = 12345;
        // Start on the last required departure, with the previous time lock already elapsed.
        state.bossCd = 1;
        state.money = 6000000;
        state.gems = 30;
        state.flags.push("f_inspect");
        state.flags.push("f_happy45");
        state.flags.push("f_custom");
        var hotel = new com.SHotel(state);
        var guest = hotel.generateWaitingClient(C_Liker, false);
        var givers = [for (i in 0...(alcoholic ? 0 : 3)) hotel.generateWaitingClient(C_MoneyGiver, false).id];
        var solver = new com.Solver(hotel.getState(), now);
        if (solver.hotel.getMaxHappiness() != 45) throw 'Wrong starting happiness cap at $level';

        var stocks = alcoholic ? 12 : 4;
        for (i in 0...stocks) command(solver, DoCreateRoom(i + 2, 1, R_StockBeer));
        if (!alcoholic) {
            for (i in 6...10) command(solver, DoCreateRoom(i, 1, R_Bar));
            command(solver, DoCreateRoom(10, 1, R_Trash));
            command(solver, DoCreateRoom(0, 3, R_Bedroom));
        }
        solver.updateRealTime(now + DateTools.minutes(5) + 1);
        if (solver.hotel.countStock(R_StockBeer) != stocks * GameData.getStockMax(R_StockBeer, 0))
            throw 'Beer stock not ready at level $level';

        if (solver.hotel.hasClient(C_Inspector)) throw 'Inspector arrived before the last departure at $level';
        command(solver, DoInstallClient(guest.id, 1, 2));
        command(solver, DoSkipClient(guest.id));
        var inspector = solver.hotel.clients.filter(c -> c.type == C_Inspector)[0];
        if (inspector == null || !inspector.isWaiting() || solver.hotel.bossCd != 0)
            throw 'Inspector did not arrive after the last departure at $level';

        var expectedPerk = switch (level) {
            case 20: Data.ClientPerkKind.AntiSocial;
            case 21: Data.ClientPerkKind.HighestRoom;
            case 22, 23: Data.ClientPerkKind.Alcoholic;
            default: Data.ClientPerkKind.Cannibal;
        };
        if (!inspector.hasPerk(expectedPerk)) throw 'Wrong perk on boss $level';
        function serveBeer() {
            var action = DoSendClientToUtilityRoom(inspector.id, 6, 1, 0);
            var before = saveFinalBeer == null ? null : solver.getHotelState();
            command(solver, action);
            if (saveFinalBeer != null && solver.hotel.level == level + 1) saveFinalBeer(before, action);
        }
        if (alcoholic) {
            command(solver, DoInstallClient(inspector.id, 0, 1));
            if (solver.hotel.countStock(R_StockBeer) != 0) throw 'Alcoholic inspector did not drink the stock at $level';
        }
        else {
            command(solver, DoUseItemOnRoom(0, 3, I_Bed(0)));
            command(solver, DoUseItemOnRoom(0, 3, I_Texture(0)));
            command(solver, DoUseItemOnRoom(0, 3, I_Furn(0)));
            command(solver, DoInstallClient(inspector.id, 0, 3));
            if (level == 21 && inspector.getHappinessMod(HM_PerkSpecialRequest) != GameData.SPECIAL_REQUEST_BONUS)
                throw "HighestRoom bonus missing";
            if (level == 24) {
                var victim = givers.shift();
                command(solver, DoInstallClient(victim, 0, 2));
                var meal = solver.hotel.getTask(InternalClientPerk(inspector.id));
                if (meal == null) throw "Cannibal action not scheduled";
                solver.updateRealTime(meal.end + 1);
                if (solver.hotel.getClient(victim) != null || inspector.getHappinessMod(HM_Cannibalism) != GameData.CANNIBAL_POWER)
                    throw "Cannibal did not eat the adjacent guest";
            }
            command(solver, DoGiveLove(inspector.id));
            while (solver.hotel.level == level && inspector.money > 0)
                serveBeer();
            for (giver in givers) {
                if (solver.hotel.level != level) break;
                var antisocial = inspector.getHappinessMod(HM_Antisocial);
                command(solver, DoInstallClient(giver, 1, 1));
                if (level == 20 && inspector.getHappinessMod(HM_Antisocial) - antisocial != GameData.ANTISOCIAL_POWER)
                    throw "AntiSocial penalty missing";
                command(solver, DoSendClientToUtilityRoom(giver, 10, 1, 0));
                command(solver, DoSkipWork(10, 1));
                while (solver.hotel.level == level && inspector.money > 0)
                    serveBeer();
            }
        }
        if (solver.hotel.level != level + 1) throw 'Boss $level did not level up: ${inspector.getHappiness()}';

        var next = DataTools.getBoss(level + 1);
        var lock = solver.hotel.getTask(InternalSetFlag("bossLock", false));
        if (solver.hotel.inspectorReady() || lock == null || lock.end != solver.getRealTime() + DateTools.hours(next.minDelayHours)
            || solver.hotel.bossCd != next.requiredClients) throw 'Wrong cooldown after boss $level';
        command(solver, DoValidateClient(inspector.id));
        if (solver.hotel.hasClient(C_Inspector)) throw 'Inspector did not leave after boss $level';
        if (level == 22 || level == 23) {
            var type:ClientType = level == 22 ? C_Sad : C_Cat;
            var unlocked = solver.hotel.clients.filter(c -> c.type == type)[0];
            if (unlocked == null || !unlocked.isWaiting()) throw '$type did not arrive at level ${level + 1}';
            command(solver, DoInstallClient(unlocked.id, 0, 2));
            command(solver, DoSkipClient(unlocked.id));
            if (solver.hotel.getClient(unlocked.id) != null || solver.hotel.bossCd != next.requiredClients - 1
                || solver.hotel.hasClient(C_Inspector)) throw '$type did not complete a stay during the inspector cooldown';
        }
        if (level == 24 && solver.hotel.getMaxHappiness() != 50) throw "Level 25 did not unlock 50 happiness";
    }
}
