package tests.visual;

import com.Protocol;

/** Synthetic rendering fixture, never an account migration or a progression claim. */
class WebLayoutFixture {
    static function main():Void {
        Data.load(sys.io.File.getContent("res/data/data.cdb"));
        var state = com.SHotel.makeNewHotelState(Date.now().getTime());
        state.level=24; state.money=500000; state.gems=100; state.love=20; state.bossCd=1000;
        state.flags=['prepare','client1','client2','elements','gems','postGems','bedroom','inspect','bar','barStock','beer','beerPost','laundry','laundryPost','buildSoap','paper','items','itemsPost','custom','custom2','customPost','questBuild','quests','questLoot','questRefill','cold','happy35','happy40','happy45','miniGame','miniGamePost','premium','premiumPost','buildBank','bankPost','buildCustoRecycler','buildCustoRecyclerPost','buildVipCall','vip','sunlight','maxed','booster','love','loveRefill','inbox'];
        for (id in com.GameData.FEATURES.keys()) if (com.GameData.FEATURES.get(id)<=state.level) state.flags.push('f_'+id);
        var hotel = new com.SHotel(state);
        var index=0;
        for (type in Type.allEnums(ClientType)) {
            var room = hotel.addRoom(index%6,4+Std.int(index/6),R_Bedroom);
            var client=hotel.generateWaitingClient(type,false);
            if (type!=C_Inspector) client.room=room;
            // The renderer gallery must outlast the Bomb's six-second fuse at zero happiness.
            if (type==C_Bomb) {
                client.baseHappiness=Std.int(com.GameData.getHappinessTrigger(type,hotel)/2);
                client.likes=[];
                client.dislikes=[];
            }
            index++;
        }
        index=0;
        for (type in Type.allEnums(RoomType)) {
            if (type==R_Lobby || type==R_Bedroom) continue;
            hotel.addRoom(index%6,9+Std.int(index/6),type); index++;
        }
        if (!sys.FileSystem.exists('out/web-layout')) sys.FileSystem.createDirectory('out/web-layout');
        sys.io.File.saveContent('out/web-layout/fixture.json',haxe.Json.stringify(mh.net.WireCodec.encode(hotel.getState())));
    }
}
