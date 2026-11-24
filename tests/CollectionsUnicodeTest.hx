package tests;

import mt.Rand;
import mt.RandList;
import mt.Utf8;

class CollectionsUnicodeTest {
    static var assertsPassed = 0;

    static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
        if (!cond) {
            var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
            Sys.println("FAIL: " + m);
            Sys.exit(1);
        }
        assertsPassed++;
    }

    static function testRandListEmpty() {
        Sys.println("Testing RandList (empty)...");
        var rl = new RandList<String>();
        assert(rl.isEmpty());
        assert(rl.length() == 0);
        assert(rl.totalProba == 0);
        assert(rl.draw() == null);

        var r = new Rand(42);
        assert(rl.draw(r.random) == null);
        assert(rl.getItems().length == 0);
        assert(rl.getProba("item") == 0);
        assert(!rl.contains("item"));

        // Removing non-existent item on empty list
        rl.remove("item");
        assert(rl.isEmpty());
        assert(rl.totalProba == 0);
    }

    static function testRandListWeightedDraws() {
        Sys.println("Testing RandList (weighted draws & reproducibility)...");
        var rl1 = new RandList<String>();
        rl1.add("common", 70);
        rl1.add("uncommon", 25);
        rl1.add("rare", 5);

        assert(!rl1.isEmpty());
        assert(rl1.length() == 3);
        assert(rl1.totalProba == 100);
        assert(rl1.contains("common"));
        assert(rl1.contains("uncommon"));
        assert(rl1.contains("rare"));
        assert(!rl1.contains("legendary"));
        assert(rl1.getProba("common") == 70);
        assert(rl1.getProba("uncommon") == 25);
        assert(rl1.getProba("rare") == 5);

        // Sequence repeatability test with Rand
        var rnd1 = new Rand(12345);
        var rnd2 = new Rand(12345);

        var rl2 = new RandList<String>();
        rl2.add("common", 70);
        rl2.add("uncommon", 25);
        rl2.add("rare", 5);

        var countCommon = 0;
        var countUncommon = 0;
        var countRare = 0;

        for (i in 0...1000) {
            var d1 = rl1.draw(rnd1.random);
            var d2 = rl2.draw(rnd2.random);
            assert(d1 == d2, 'Draw mismatch at step $i: $d1 != $d2');

            if (d1 == "common") countCommon++;
            else if (d1 == "uncommon") countUncommon++;
            else if (d1 == "rare") countRare++;
        }

        // Statistical distribution check (with 1000 trials: common ~700, uncommon ~250, rare ~50)
        assert(countCommon > countUncommon, 'Common ($countCommon) should exceed uncommon ($countUncommon)');
        assert(countUncommon > countRare, 'Uncommon ($countUncommon) should exceed rare ($countRare)');
        assert(countRare > 10, 'Rare ($countRare) should have at least some occurrences');

        // Testing add to existing
        rl1.add("rare", 10);
        assert(rl1.getProba("rare") == 15);
        assert(rl1.totalProba == 110);

        // Testing remove
        rl1.remove("common");
        assert(!rl1.contains("common"));
        assert(rl1.length() == 2);
        assert(rl1.totalProba == 40);

        // Testing clear
        rl1.clear();
        assert(rl1.isEmpty());
        assert(rl1.totalProba == 0);

        // Testing addArray
        var rlArr = new RandList<Int>();
        rlArr.addArray([1, 2, 2, 3, 3, 3]);
        assert(rlArr.length() == 3);
        assert(rlArr.getProba(1) == 1);
        assert(rlArr.getProba(2) == 2);
        assert(rlArr.getProba(3) == 3);
        assert(rlArr.totalProba == 6);

        // Testing fromMap
        var map = ["A" => 10, "B" => 20];
        var rlMap = RandList.fromMap(map);
        assert(rlMap.length() == 2);
        assert(rlMap.totalProba == 30);
    }

    static function testUtf8Accents() {
        Sys.println("Testing Utf8 accents removal...");
        var text = "Hôtel Éléphant à Noël çà et là ô maître déjà";
        var expected = "Hotel Elephant a Noel ca et la o maitre deja";
        var clean = Utf8.removeAccents(text);
        assert(clean == expected, 'Accent removal mismatch: got "$clean", expected "$expected"');

        var foreign = "Über naïve Señorita Ångström";
        var foreignExpected = "Uber naive Senorita Angstrom";
        var foreignClean = Utf8.removeAccents(foreign);
        assert(foreignClean == foreignExpected, 'Foreign accent removal mismatch: got "$foreignClean"');
    }

    static function testUtf8Nbsp() {
        Sys.println("Testing Utf8 NBSP insertion...");
        assert(Utf8.NBSP == "\u00A0");

        var input = "Bonjour ! Comment ça va ? Voici : un test ; et 1 / 2";
        var formatted = Utf8.addNbsps(input);
        var expected = 'Bonjour\u00A0! Comment ça va\u00A0? Voici\u00A0: un test\u00A0; et 1\u00A0/\u00A02';
        assert(formatted == expected, 'NBSP insertion mismatch: got "$formatted"');
    }

    static function testUtf8LengthAndSub() {
        Sys.println("Testing Utf8 length and substring...");

        // Pure ASCII
        assert(Utf8.length("MonsterHotel") == 12);
        assert(Utf8.sub("MonsterHotel", 0, 7) == "Monster");
        assert(Utf8.substring("MonsterHotel", 7) == "Hotel");
        assert(Utf8.substring("MonsterHotel", 0, 7) == "Monster");

        // Accented characters (multibyte UTF-8)
        var french = "Hôtel Délicieux";
        assert(Utf8.length(french) == 15);
        assert(Utf8.sub(french, 0, 5) == "Hôtel");
        assert(Utf8.sub(french, 6, 9) == "Délicieux");
        assert(Utf8.substring(french, 0, 5) == "Hôtel");
        assert(Utf8.substring(french, 6, 15) == "Délicieux");

        // Astral plane characters / Emojis (code points > 0xFFFF)
        var emojiStr = "Hôtel 🏨✨ VIP";
        assert(Utf8.length(emojiStr) == 12); // H, ô, t, e, l, ' ', 🏨, ✨, ' ', V, I, P
        assert(Utf8.sub(emojiStr, 0, 5) == "Hôtel");
        assert(Utf8.sub(emojiStr, 6, 2) == "🏨✨");
        assert(Utf8.substring(emojiStr, 6, 8) == "🏨✨");
        assert(Utf8.substring(emojiStr, 9, 12) == "VIP");
    }

    static function testUtf8UpperLower() {
        Sys.println("Testing Utf8 uppercase and lowercase...");

        assert(Utf8.uppercase("hôtel") == "HÔTEL");
        assert(Utf8.lowercase("HÔTEL") == "hôtel");
        assert(Utf8.capitalizeWord("hôtel") == "Hôtel");
        assert(Utf8.capitalizeWord("délicieux") == "Délicieux");
    }

    static function testUtf8Sanitize() {
        Sys.println("Testing Utf8 sanitize and removeEmojis...");

        var messy = "Hôtel 🏨 Super! 🎉";
        assert(Utf8.removeEmojis(messy) == "Hôtel  Super! ");
        assert(Utf8.sanitize(messy) == "Hotel  Super! ");
    }

    public static function main() {
        Sys.println("--- Starting CollectionsUnicodeTest ---");
        testRandListEmpty();
        testRandListWeightedDraws();
        testUtf8Accents();
        testUtf8Nbsp();
        testUtf8LengthAndSub();
        testUtf8UpperLower();
        testUtf8Sanitize();
        Sys.println('All tests passed successfully ($assertsPassed assertions)!');
    }
}
