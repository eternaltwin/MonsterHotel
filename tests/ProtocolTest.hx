package tests;

import com.Protocol;
import haxe.Serializer;
import haxe.Unserializer;

class ProtocolTest {
    static function main() {
        trace("Running ProtocolTest...");

        // 1. Verify Protocol constants
        if (Protocol.DATA_VERSION != 44) {
            throw "Expected DATA_VERSION 44, got " + Protocol.DATA_VERSION;
        }

        // 2. Protocol.init()
        Protocol.init();
        if (Type.enumIndex(ClientType.C_Christmas) != 21 || Type.enumIndex(ClientType.C_Sad) != 22 || Type.enumIndex(ClientType.C_Cat) != 23)
            throw "New clients must preserve historical enum indices";

        // 3. Test Serialization of GameCommand enum
        var cmd = GameCommand.DoCreateRoom(1, 2, RoomType.R_Bedroom);
        var s = Serializer.run(cmd);
        var uncmd:GameCommand = Unserializer.run(s);
        switch (uncmd) {
            case DoCreateRoom(cx, cy, t):
                if (cx != 1 || cy != 2 || t != RoomType.R_Bedroom) throw "Deserialization mismatch for DoCreateRoom";
            default:
                throw "Wrong enum variant deserialized";
        }

        // 4. Test Serialization of GameEffect enum
        var effect = GameEffect.BossArrived;
        var s2 = Serializer.run(effect);
        var uneffect:GameEffect = Unserializer.run(s2);
        switch (uneffect) {
            case BossArrived:
                // OK
            default:
                throw "Wrong enum variant deserialized";
        }

        // 5. Test Settings typedef
        var settings:Settings = {
            sfx: true,
            music: false,
            lowq: false,
            confirmGems: true,
            showStocks: true,
            showStay: true,
            forcedLang: "fr",
            hideNotifs: false
        };
        var s3 = Serializer.run(settings);
        var unsettings:Settings = Unserializer.run(s3);
        if (unsettings.sfx != true || unsettings.forcedLang != "fr") {
            throw "Settings serialization mismatch";
        }

        trace("ProtocolTest passed successfully!");
    }
}
