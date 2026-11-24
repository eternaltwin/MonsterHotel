package tests;

import Data;

class DataSmoke {
    static function main() {
        trace("Loading CastleDB data...");
        var content = sys.io.File.getContent("res/data/data.cdb");
        Data.load(content);

        // Verify key tables and data structures
        trace("Verifying tables...");
        trace("WallPaper count: " + Data.WallPaper.all.length);
        if (Data.WallPaper.all.length == 0) throw "WallPaper table is empty";

        trace("Bed count: " + Data.Bed.all.length);
        if (Data.Bed.all.length == 0) throw "Bed table is empty";

        trace("Quest count: " + Data.Quest.all.length);
        if (Data.Quest.all.length == 0) throw "Quest table is empty";

        trace("Boss count: " + Data.Boss.all.length);
        if (Data.Boss.all.length == 0) throw "Boss table is empty";

        trace("Rarity count: " + Data.Rarity.all.length);
        if (Data.Rarity.all.length == 0) throw "Rarity table is empty";

        // Verify DataTools
        var q = DataTools.getQuest("0"); // First quest
        trace("Quest 0: " + (q != null ? q.id.toString() : "null"));

        var boss0 = DataTools.getBoss(0);
        trace("Boss 0: happiness=" + (boss0 != null ? boss0.happiness : -1));

        trace("DataSmoke verification successful!");
    }
}
