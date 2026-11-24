package server;

import com.Protocol;
import Data;
import com.SHotel;
import com.Solver;
import mh.net.WireCodec;

@:expose("MonsterHotelCore")
class Core {
    // Message actions and hard-coded messages require a server message authority;
    // platform rewards require verified platform identity, so neither is exposed here.
    static final commands:Map<String,Array<String>> = [
        'DoClientReady'=>[], 'DoPing'=>[], 'DoBeginTutorial'=>['string'], 'DoCompleteTutorial'=>['string'],
        'DoUnlockFeature'=>['string'], 'DoCreateRoom'=>['int','int','RoomType'],
        'DoDestroyRoom'=>['int','int'], 'DoBoostRoom'=>['int','int'], 'DoActivateRoom'=>['int','int','?int'],
        'DoRepairRoom'=>['int','int'], 'DoRepairAll'=>[], 'DoSkipConstruction'=>['int','int'],
        'DoSkipWork'=>['int','int'], 'DoUpgradeRoom'=>['int','int'],
        'DoMiniGame'=>['int'], 'DoInstallClient'=>['int','int','int'],
        'DoMoveClient'=>['int','int','int','int'],
        'DoSendClientToUtilityRoom'=>['int','int','int','int'],
        'DoValidateClient'=>['int'], 'DoClientDeparture'=>['int'],
        'DoValidateAll'=>[], 'DoSkipClient'=>['int'], 'DoSkipAllClients'=>[],
        'DoGiveLove'=>['int'], 'DoUseItemOnRoom'=>['int','int','Item'],
        'DoUseItem'=>['Item'], 'DoPickGift'=>['int','int'], 'DoService'=>['int'],
        'DoBuyItem'=>['Item','int','?int','?int'], 'DoBuyRandomCustom'=>[],
        'DoClearCustomizations'=>['int','int','?Item'], 'DoNewQuest'=>[],
        'DoCancelQuest'=>['string'], 'DoPrepareHotel'=>['int'], 'DoBuyPremium'=>['string'],
        'DoRate'=>['bool'], 'DoLoginPopUps'=>['string'], 'DoGetEventReward'=>['string']
    ];
    static function main() {}
    public static function dataVersion():Int return Protocol.DATA_VERSION;
    public static function init(data:String):Void Data.load(data);
    public static function newHotel(now:Float):Dynamic return WireCodec.encode(SHotel.makeNewHotelState(now));
    public static function maxLove(state:Dynamic):Int return new SHotel(cast WireCodec.decode(state)).getMaxLove();
    public static function sync(state:Dynamic, now:Float):Dynamic {
        var current:HotelState = cast WireCodec.decode(state);
        var solver = new Solver(current, Math.max(now, current.lastRealTime));
        return {state:WireCodec.encode(solver.getHotelState()),effects:WireCodec.encode(solver.getLastEffectsCopy())};
    }
    // An action may already be saved when the tab closes before its tutorial acknowledgement.
    public static function resumeHotel(state:Dynamic, now:Float):Dynamic {
        var snapshot = sync(state, now);
        var flags:Array<String> = snapshot.state.flags;
        for (flag in flags) {
            if (!StringTools.startsWith(flag, 'server_tutorial_')) continue;
            var tutorial = flag.substr('server_tutorial_'.length);
            var actionSaved = flags.indexOf('server_tutorial_action_'+tutorial) >= 0 || flags.indexOf('server_tutorial_skip_'+tutorial) >= 0;
            var hasStateCheck = ['client1','client2','bedroom','bar','barStock','laundry','buildSoap','paper','questBuild','buildBank','buildCustoRecycler','buildVipCall','premium'].indexOf(tutorial) >= 0;
            if (!actionSaved && !hasStateCheck) continue;
            var completed = execute(snapshot.state, now, {tag:'DoCompleteTutorial', args:[tutorial]});
            if (completed.ok) snapshot.state = completed.state;
        }
        return snapshot;
    }
    public static function visitLove(state:Dynamic, targetState:Dynamic, targetId:Int, now:Float):Dynamic {
        try {
            if (targetId <= 0 || !Math.isFinite(now)) throw 'invalid target';
            var current:HotelState = cast WireCodec.decode(state);
        var solver = new Solver(current, Math.max(now, current.lastRealTime));
            var target:HotelState = cast WireCodec.decode(targetState);
            if (!solver.hotel.canGetLoveFromHotel(targetId)) return {ok:false, error:'cooldown',state:WireCodec.encode(solver.getHotelState()),effects:WireCodec.encode(solver.getLastEffectsCopy())};
            var amount = Solver.getLoveFromState(target) + solver.hotel.getVisitLoveBonus();
            var previousLove = solver.hotel.love;
            solver.hotel.direct_getLove(now, targetId, amount);
            amount = solver.hotel.love - previousLove;
            return {ok:true, amount:amount,state:WireCodec.encode(solver.getHotelState()),effects:WireCodec.encode(solver.getLastEffectsCopy())};
        } catch (e:Dynamic) return {ok:false,error:'invalid_state',state:null,effects:[]};
    }
    public static function execute(state:Dynamic, now:Float, command:Dynamic):Dynamic {
        try {
            if (!Math.isFinite(now) || command == null || !Reflect.isObject(command)) throw 'invalid command';
            var tag:Dynamic = Reflect.field(command, 'tag');
            var args:Dynamic = Reflect.field(command, 'args');
            if (!Std.isOfType(tag, String) || !commands.exists(tag) || !Std.isOfType(args, Array)) throw 'invalid command';
            var signature = commands.get(tag);
            var input:Array<Dynamic> = cast args;
            var required = signature.length;
            while (required > 0 && StringTools.startsWith(signature[required-1], '?')) required--;
            if (input.length < required || input.length > signature.length) throw 'invalid arguments';
            var values:Array<Dynamic> = [];
            for (i in 0...signature.length) {
                var expected = signature[i];
                var optional = StringTools.startsWith(expected, '?');
                if (optional) expected = expected.substr(1);
                var v = i < input.length ? input[i] : null;
                if (v == null && optional) { values.push(null); continue; }
                if (expected == 'int') {
                    if (!Std.isOfType(v, Int) || v < -1000000 || v > 1000000) throw 'invalid integer';
                } else if (expected == 'string') {
                    if (!Std.isOfType(v, String) || (cast v:String).length > 128) throw 'invalid string';
                } else if (expected == 'bool') {
                    if (!Std.isOfType(v, Bool)) throw 'invalid boolean';
                } else {
                    if (v == null || Reflect.field(v, "$"+"enum") != expected) throw 'invalid enum';
                    validateCommandEnum(v, expected);
                    v = WireCodec.decode(v);
                }
                values.push(v);
            }
            if (tag == 'DoBuyItem' && (values[1] <= 0 || values[1] > 1000)) throw 'invalid quantity';
            if (tag == 'DoLoginPopUps') {
                var dateText:String = values[0];
                if (!~/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/.match(dateText)) throw 'invalid date';
                var parsed = Date.fromString(dateText);
                if (!Math.isFinite(parsed.getTime()) || parsed.toString() != dateText || Math.abs(parsed.getTime() - now) > 27 * 60 * 60 * 1000) throw 'invalid date';
                // Use one server-side day boundary; client wall clocks cannot reset daily rewards.
                values[0] = Date.fromTime(now).toString();
            }
            if (tag == 'DoGetEventReward') {
                var event = Data.Event.resolve(values[0]);
                if (event == null || !DataTools.hasEvent(event.id, now, false)) throw 'invalid event';
            }
            var s:HotelState = cast WireCodec.decode(state);
            var solver = new Solver(s, Math.max(now, s.lastRealTime));
            s = solver.getHotelState();
            if (tag == 'DoBeginTutorial' || tag == 'DoCompleteTutorial') {
                var tutorial:String = values[0];
                var known = ['client1','client2','elements','gems','postGems','bedroom','inspect','bar','barStock','beer','beerPost','laundry','laundryPost','buildSoap','paper','items','itemsPost','custom','custom2','customPost','questBuild','quests','questLoot','questRefill','cold','happy35','happy40','happy45','miniGame','miniGamePost','premium','premiumPost','buildBank','bankPost','buildCustoRecycler','buildCustoRecyclerPost','buildVipCall','vip','sunlight','maxed','booster','love','loveRefill','inbox'];
                if (known.indexOf(tutorial) < 0) throw 'unknown tutorial';
                var prerequisites:Map<String,String> = ['client2'=>'client1','elements'=>'client2','gems'=>'client2','postGems'=>'gems','beer'=>'barStock','beerPost'=>'beer','itemsPost'=>'items','custom2'=>'custom','customPost'=>'custom2','questLoot'=>'quests','premiumPost'=>'premium','miniGamePost'=>'miniGame','loveRefill'=>'love','bankPost'=>'buildBank','buildCustoRecyclerPost'=>'buildCustoRecycler'];
                var previous = prerequisites.get(tutorial);
                if (previous != null && s.flags.indexOf(previous) < 0) throw 'tutorial prerequisite';
                var hotel = new SHotel(s);
                if (tag == 'DoBeginTutorial') {
                    var contextReady = switch tutorial {
                        case 'inspect': Lambda.exists(hotel.clients, c -> c.type == C_Inspector);
                        case 'vip': Lambda.exists(hotel.clients, c -> !c.done && c.isVip());
                        case 'quests': hotel.hasDoneTutorial('questBuild') && Lambda.exists(hotel.rooms, r -> r.type == R_Library && !r.constructing);
                        case 'laundryPost': hotel.hasDoneTutorial('laundry') && Lambda.exists(hotel.rooms, r -> r.type == R_Laundry && r.working);
                        case 'sunlight': Lambda.exists(hotel.clients, c -> !c.done && c.hasDislike(SunLight)) && Lambda.exists(hotel.rooms, r -> r.type == R_Bedroom && r.getSunlight() > 0);
                        case 'maxed': Lambda.exists(hotel.clients, c -> c.type != C_Inspector && c.happinessMaxed());
                        case 'bankPost': hotel.hasRoomType(R_Bank);
                        case 'buildCustoRecyclerPost': hotel.hasRoomType(R_CustoRecycler);
                        case 'barStock': hotel.hasRoomType(R_Bar);
                        default: true;
                    };
                    if (!contextReady) throw 'tutorial context';
                    var feature = switch tutorial {
                        case 'cold', 'happy35', 'happy40', 'happy45', 'miniGame', 'love', 'vip', 'custom', 'items': tutorial;
                        default: null;
                    };
                    if (feature != null && !hotel.featureUnlocked(feature)) throw 'tutorial prerequisite';
                    var roomType:Null<RoomType> = switch tutorial {
                        case 'laundry': R_Laundry;
                        case 'paper': R_StockPaper;
                        case 'questBuild': R_Library;
                        case 'buildBank': R_Bank;
                        case 'buildCustoRecycler': R_CustoRecycler;
                        case 'buildVipCall': R_VipCall;
                        default: null;
                    };
                    if (roomType != null && !hotel.roomUnlocked(roomType)) throw 'tutorial prerequisite';
                }
                if (tag == 'DoCompleteTutorial') {
                    var requiredRoom:Null<RoomType> = switch tutorial {
                        case 'bar': R_Bar;
                        case 'barStock': R_StockBeer;
                        case 'laundry': R_Laundry;
                        case 'buildSoap': R_StockSoap;
                        case 'paper': R_StockPaper;
                        case 'questBuild': R_Library;
                        case 'buildBank': R_Bank;
                        case 'buildCustoRecycler': R_CustoRecycler;
                        case 'buildVipCall': R_VipCall;
                        default: null;
                    };
                    if (requiredRoom != null && !hotel.hasRoomType(requiredRoom)) throw 'tutorial prerequisite';
                    if (tutorial == 'bedroom' && hotel.countRooms(R_Bedroom) < 5) throw 'tutorial prerequisite';
                }
                if (tutorial == 'client1') {
                    var first = hotel.getClient(0);
                    if (first == null || (tag == 'DoBeginTutorial' && !first.isWaiting()) || (tag == 'DoCompleteTutorial' && (first.room == null || first.room.cx != 0 || first.room.cy != 2))) throw 'tutorial prerequisite';
                }
                if (tutorial == 'client2') {
                    var first = hotel.getClient(0);
                    var second = Lambda.exists(hotel.clients, c -> c.id != 0 && c.room != null && (tag == 'DoBeginTutorial' ? c.isWaiting() : c.room.cx == 1 && c.room.cy == 2) && first != null && first.likes.length > 0 && Type.enumEq(c.emit, first.likes[0]));
                    if (first == null || first.room == null || first.room.cx != 0 || first.room.cy != 2 || !second || (tag == 'DoBeginTutorial' && hotel.countClientsInRooms() != 1)) throw 'tutorial prerequisite';
                }
                if (tag == 'DoBeginTutorial' && tutorial == 'elements' && (!Lambda.exists(hotel.clients, c -> c.isWaiting()) || hotel.countClientsInRooms() < 2)) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'gems' && !Lambda.exists(hotel.clients, c -> !c.done && !c.isWaiting() && c.baseHappiness <= -10 && c.canBeSkipped(now))) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'beer' && (!hotel.hasRoomType(R_Bar) || !hotel.hasRoomType(R_StockBeer) || hotel.countStock(R_StockBeer) <= 0 || !Lambda.exists(hotel.clients, c -> !c.done && !c.isWaiting() && c.money > 0))) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'questLoot' && !hotel.hasInventoryItem(I_LunchBoxAll)) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'booster' && (!hotel.hasRoomType(R_StockBeer) || hotel.countStock(R_StockBeer) != 0 || hotel.countStock(R_StockBoost) <= 0)) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'miniGame' && !Lambda.exists(hotel.clients, c -> c.hasMiniGameRequest(now))) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'love' && !Lambda.exists(hotel.clients, c -> !c.isWaiting() && !c.done && !c.hasHappinessMod(HM_Love))) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'items' && !Lambda.exists(hotel.clients, c -> {
                    if (c.done || c.isWaiting() || c.room.gifts.length > 0 || c.getHappiness() > hotel.getMaxHappiness() * 0.6 || c.likes.length == 0) return false;
                    var item:Null<Item> = switch c.likes[0] {
                        case Heat: I_Heat;
                        case Odor: I_Odor;
                        case Cold: I_Cold;
                        case Noise: I_Noise;
                        default: null;
                    };
                    return item != null && hotel.hasInventoryItem(item);
                })) throw 'tutorial prerequisite';
                if (tag == 'DoBeginTutorial' && tutorial == 'premium' && !hotel.hasPremiumUpgrade(Data.PremiumKind.Booster1)) {
                    var boost = hotel.getRoomsByType(R_StockBoost), beer = hotel.getRoomsByType(R_StockBeer);
                    var upgrade = Data.Premium.resolve(Data.PremiumKind.Booster1.toString());
                    if (boost.length == 0 || beer.length == 0 || boost[0].data != 0 || beer[0].data != 0 || beer[0].hasBoost() || hotel.gems < upgrade.price) throw 'tutorial prerequisite';
                }
                if (tag == 'DoCompleteTutorial' && s.flags.indexOf('server_tutorial_'+tutorial) < 0) throw 'tutorial not started';
                if (tag == 'DoCompleteTutorial' && tutorial == 'gems' && s.flags.indexOf('server_tutorial_action_gems') < 0) throw 'tutorial action missing';
                if (tag == 'DoCompleteTutorial' && tutorial == 'premium' && !hotel.hasPremiumUpgrade(Data.PremiumKind.Booster1)) throw 'tutorial action missing';
                if (tag == 'DoCompleteTutorial' && ['beer','questLoot','booster','items','love','miniGame'].indexOf(tutorial) >= 0 && s.flags.indexOf('server_tutorial_action_'+tutorial) < 0) throw 'tutorial action missing';
                if (tag == 'DoCompleteTutorial' && ['custom','custom2'].indexOf(tutorial) >= 0 && s.flags.indexOf('server_tutorial_action_'+tutorial) < 0 && s.flags.indexOf('server_tutorial_skip_'+tutorial) < 0) throw 'tutorial action missing';
            }
            if (tag == 'DoActivateRoom') {
                var room = s.rooms.filter(r -> r.cx == values[0] && r.cy == values[1]);
                if (room.length != 1) throw 'unknown room';
                if (room[0].type == R_Lobby) { if (values[2] != 0 && values[2] != 1) throw 'invalid lobby mode'; }
                else if (values[2] != null) throw 'invalid room mode';
            }
            var c:GameCommand = Type.createEnum(GameCommand, tag, values);
            var gemTutorialAction = false;
            if (tag == 'DoSkipClient' && s.flags.indexOf('server_tutorial_gems') >= 0) {
                var candidate = new SHotel(s).getClient(values[0]);
                gemTutorialAction = candidate != null && !candidate.done && !candidate.isWaiting() && candidate.baseHappiness <= -10 && candidate.canBeSkipped(now);
            }
            var beerTutorialAction = false;
            if (tag == 'DoSendClientToUtilityRoom' && s.flags.indexOf('server_tutorial_beer') >= 0) {
                var target = solver.hotel.getRoom(values[1], values[2]);
                beerTutorialAction = target != null && target.type == R_Bar && values[3] == 0;
            }
            var questLootAction = tag == 'DoUseItem' && s.flags.indexOf('server_tutorial_questLoot') >= 0 && Type.enumEq(values[0], I_LunchBoxAll);
            var boosterAction = false;
            if (tag == 'DoBoostRoom' && s.flags.indexOf('server_tutorial_booster') >= 0) {
                var target = solver.hotel.getRoom(values[0], values[1]);
                boosterAction = target != null && target.type == R_StockBeer;
            }
            var customAction:Null<String> = null;
            var itemsAction = false;
            if (tag == 'DoUseItemOnRoom') {
                if (s.flags.indexOf('server_tutorial_custom') >= 0 && Type.enumEq(values[2], I_Texture(0))) customAction = 'custom';
                if (s.flags.indexOf('server_tutorial_custom2') >= 0 && Type.enumEq(values[2], I_Bed(0))) customAction = 'custom2';
                var target = solver.hotel.getRoom(values[0], values[1]);
                var client = target == null ? null : target.getClient();
                var affect = Solver.getEquipmentAffect(values[2]);
                itemsAction = s.flags.indexOf('server_tutorial_items') >= 0 && client != null && client.likes.length > 0 && affect != null && Type.enumEq(affect, client.likes[0]);
            }
            var loveAction = tag == 'DoGiveLove' && s.flags.indexOf('server_tutorial_love') >= 0;
            var miniGameAction = tag == 'DoMiniGame' && s.flags.indexOf('server_tutorial_miniGame') >= 0;
            var customSkip = tag == 'DoBeginTutorial' && (values[0] == 'custom' && !solver.hotel.hasInventoryItem(I_Texture(0)) || values[0] == 'custom2' && !solver.hotel.hasInventoryItem(I_Bed(0)));
            if (tag == 'DoGetEventReward') solver.hotel.lastEvent = Math.max(now, s.lastRealTime);
            var ok = solver.doCommand(c);
            if (ok && gemTutorialAction) solver.hotel.flags.set('server_tutorial_action_gems', true);
            if (ok && beerTutorialAction) solver.hotel.flags.set('server_tutorial_action_beer', true);
            if (ok && questLootAction) solver.hotel.flags.set('server_tutorial_action_questLoot', true);
            if (ok && boosterAction) solver.hotel.flags.set('server_tutorial_action_booster', true);
            if (ok && customAction != null) solver.hotel.flags.set('server_tutorial_action_'+customAction, true);
            if (ok && itemsAction) solver.hotel.flags.set('server_tutorial_action_items', true);
            if (ok && loveAction) solver.hotel.flags.set('server_tutorial_action_love', true);
            if (ok && miniGameAction) solver.hotel.flags.set('server_tutorial_action_miniGame', true);
            if (ok && customSkip) solver.hotel.flags.set('server_tutorial_skip_'+values[0], true);
            if (ok && tag == 'DoBeginTutorial') solver.hotel.flags.set('server_tutorial_'+values[0], true);
            if (ok && tag == 'DoCompleteTutorial') solver.hotel.flags.remove('server_tutorial_'+values[0]);
            if (ok && tag == 'DoCompleteTutorial' && values[0] == 'gems') solver.hotel.flags.remove('server_tutorial_action_gems');
            if (ok && tag == 'DoCompleteTutorial' && ['beer','questLoot','booster','items','love','miniGame'].indexOf(values[0]) >= 0) solver.hotel.flags.remove('server_tutorial_action_'+values[0]);
            if (ok && tag == 'DoCompleteTutorial' && ['custom','custom2'].indexOf(values[0]) >= 0) {
                solver.hotel.flags.remove('server_tutorial_action_'+values[0]);
                solver.hotel.flags.remove('server_tutorial_skip_'+values[0]);
            }
            if (!ok) return {ok:false, error:WireCodec.encode(solver.lastError), state:WireCodec.encode(solver.getHotelState()), effects:WireCodec.encode(solver.getLastEffectsCopy())};
            return {ok:true, error:null, state:WireCodec.encode(solver.getHotelState()), effects:WireCodec.encode(solver.getLastEffectsCopy())};
        } catch (e:Dynamic) {
            return {ok:false, error:'invalid_command_or_state', state:null, effects:[]};
        }
    }
    static function validateCommandEnum(v:Dynamic, expected:String):Void {
        var tag:Dynamic = Reflect.field(v, 'tag');
        var args:Dynamic = Reflect.field(v, 'args');
        if (!Std.isOfType(tag, String) || !Std.isOfType(args, Array)) throw 'invalid enum';
        var a:Array<Dynamic> = cast args;
        if (expected == 'RoomType') {
            if (a.length != 0 || Type.getEnumConstructs(RoomType).indexOf(tag) < 0) throw 'invalid room';
        } else if (expected == 'Item') {
            var simple = ['I_Heat','I_Cold','I_Odor','I_Noise','I_Gem','I_Light','I_LunchBoxAll','I_LunchBoxCusto'];
            var indexed = ['I_Texture','I_Bed','I_Bath','I_Ceil','I_Furn','I_Wall'];
            if (simple.indexOf(tag) >= 0) { if (a.length != 0) throw 'invalid item'; }
            else if (indexed.indexOf(tag) >= 0) { if (a.length != 1 || !Std.isOfType(a[0], Int) || a[0] < -1 || a[0] > 10000) throw 'invalid item'; }
            else if (tag == 'I_Color') { if (a.length != 1 || !Std.isOfType(a[0], String) || (cast a[0]:String).length > 128) throw 'invalid item'; }
            else throw 'invalid item';
        } else throw 'invalid enum';
    }
}
