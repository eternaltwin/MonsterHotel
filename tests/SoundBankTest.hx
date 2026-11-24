package tests;

import mh.audio.AudioMixer;
import mh.audio.Sfx;
import mh.audio.SoundBank;

class SoundBankTest {
    static function assert(cond:Bool, msg:String) {
        if (!cond) {
            throw 'Assertion failed: $msg';
        }
    }

    static function assertNear(a:Float, b:Float, tolerance:Float = 0.005, msg:String) {
        if (Math.abs(a - b) > tolerance) {
            throw 'Assertion failed ($msg): expected ~ $b, got $a (diff ${Math.abs(a - b)})';
        }
    }

    static function main() {
        Sys.println("Running SoundBankTest...");

        testSoundCountAndInventory();
        testGroupClassifications();
        testLegacyFactoryMethods();
        testQuickPlayParameters();
        testEmptyFallback();
        testSBankAliasAndMusicBank();
        testDynamicGetForAllSounds();

        Sys.println("All SoundBankTest assertions passed successfully!");
    }

    static function testSoundCountAndInventory() {
        Sys.println(" - Testing sound count and inventory...");
        assert(SoundBank.ALL_SOUND_IDS.length == 81, 'Expected 81 sound IDs, got ${SoundBank.ALL_SOUND_IDS.length}');

        // Verify key sound IDs are in the inventory
        var keyIds = [
            "click1", "click2", "gold", "clean", "boost1", "cashRegister",
            "ambiant", "a_dog", "a_cat1", "a_car1", "a_horn1", "a_wings",
            "music_intro", "music_radio1", "music_radio2", "music_radio3",
            "_empty"
        ];
        for (id in keyIds) {
            assert(SoundBank.has(id), 'SoundBank has "$id"');
            assert(SoundBank.ALL_SOUND_IDS.indexOf(id) >= 0, 'ALL_SOUND_IDS contains "$id"');
        }
    }

    static function testGroupClassifications() {
        Sys.println(" - Testing group classifications (FX, MUSIC, AMBIENT)...");

        // MUSIC group
        var musicSounds = ["music_intro", "music_radio1", "music_radio2", "music_radio3"];
        for (m in musicSounds) {
            assert(SoundBank.getSoundGroup(m) == AudioMixer.MUSIC, '$m is classified as MUSIC');
            var s = SoundBank.get(m);
            assert(s.group == AudioMixer.MUSIC, '$m Sfx instance group is MUSIC');
        }

        // AMBIENT group
        var ambientSounds = [
            "ambiant", "a_bird", "a_car1", "a_car2", "a_car3", "a_car4", "a_car5",
            "a_cat1", "a_cat2", "a_dog", "a_horn1", "a_horn2", "a_horn3", "a_horn4",
            "a_howl1", "a_howl2", "a_howl3", "a_howl4", "a_wings"
        ];
        for (a in ambientSounds) {
            assert(SoundBank.getSoundGroup(a) == AudioMixer.AMBIENT, '$a is classified as AMBIENT');
            var s = SoundBank.get(a);
            assert(s.group == AudioMixer.AMBIENT, '$a Sfx instance group is AMBIENT');
        }

        // FX group
        var fxSounds = ["click1", "click2", "gold", "boost1", "cashRegister", "item", "laundry", "_empty"];
        for (f in fxSounds) {
            assert(SoundBank.getSoundGroup(f) == AudioMixer.FX, '$f is classified as FX');
            var s = SoundBank.get(f);
            assert(s.group == AudioMixer.FX, '$f Sfx instance group is FX');
        }
    }

    static function testLegacyFactoryMethods() {
        Sys.println(" - Testing legacy static factory methods...");
        AudioMixer.reset();

        // 1. click1 without argument -> not playing, default vol 1.0, group FX
        var c1 = SoundBank.click1();
        assert(c1 != null, "click1() returns Sfx instance");
        assert(c1.id == "click1", "c1.id is click1");
        assert(c1.group == AudioMixer.FX, "c1.group is FX");
        assert(!c1.isPlaying(), "c1 is not auto-played without parameter");
        assertNear(c1.volume, 1.0, 0.001, "c1 default volume is 1.0");

        // 2. gold
        var gold = SoundBank.gold();
        assert(gold.id == "gold", "gold.id is gold");
        assert(gold.group == AudioMixer.FX, "gold.group is FX");

        // 3. ambiant
        var amb = SoundBank.ambiant();
        assert(amb.id == "ambiant", "amb.id is ambiant");
        assert(amb.group == AudioMixer.AMBIENT, "amb.group is AMBIENT");

        // 4. music_intro
        var intro = SoundBank.music_intro();
        assert(intro.id == "music_intro", "intro.id is music_intro");
        assert(intro.group == AudioMixer.MUSIC, "intro.group is MUSIC");

        // 5. _empty
        var empty = SoundBank._empty();
        assert(empty.id == "_empty", "empty.id is _empty");
        assert(empty.group == AudioMixer.FX, "empty.group is FX");

        AudioMixer.reset();
    }

    static function testQuickPlayParameters() {
        Sys.println(" - Testing quickPlayVolume parameter on factories...");
        AudioMixer.reset();

        // click1(0.6) should play immediately with volume 0.6
        var s = SoundBank.click1(0.6);
        assert(s.isPlaying(), "click1(0.6) started playing");
        assertNear(s.volume, 0.6, 0.001, "click1(0.6) volume is 0.6");
        assert(!s.loop, "click1(0.6) loop is false");

        // validate(1.0)
        var v = SoundBank.validate(1.0);
        assert(v.isPlaying(), "validate(1.0) started playing");
        assertNear(v.volume, 1.0, 0.001, "validate(1.0) volume is 1.0");

        AudioMixer.reset();
    }

    static function testEmptyFallback() {
        Sys.println(" - Testing _empty fallback for unknown sound IDs...");
        AudioMixer.reset();

        assert(!SoundBank.has("unknown_sound_xyz"), "has returns false for unknown sound");

        var fallback = SoundBank.get("unknown_sound_xyz");
        assert(fallback != null, "get returns non-null fallback");
        assert(fallback.id == "_empty", "fallback sound id is _empty");
        assert(!fallback.isPlaying(), "fallback without param is not playing");

        // Test fallback with quickPlayVolume
        var playedFallback = SoundBank.get("another_unknown", 0.5);
        assert(playedFallback.id == "_empty", "played fallback id is _empty");
        assert(playedFallback.isPlaying(), "played fallback started playing");
        assertNear(playedFallback.volume, 0.5, 0.001, "played fallback volume is 0.5");

        AudioMixer.reset();
    }

    static function testSBankAliasAndMusicBank() {
        Sys.println(" - Testing SBANK typedef alias and MUSIC_BANK compatibility...");
        AudioMixer.reset();

        // SBANK alias
        var s1 = SBANK.click1();
        assert(s1 != null && s1.id == "click1", "SBANK.click1() works");

        var s2 = SBANK.get("cashRegister");
        assert(s2 != null && s2.id == "cashRegister", "SBANK.get('cashRegister') works");

        // MUSIC_BANK reference
        var mIntro = SoundBank.MUSIC_BANK.music_intro();
        assert(mIntro != null && mIntro.id == "music_intro", "MUSIC_BANK.music_intro() works");
        assert(mIntro.group == AudioMixer.MUSIC, "MUSIC_BANK.music_intro() group is MUSIC");

        var mRadio = SoundBank.MUSIC_BANK.music_radio1();
        assert(mRadio != null && mRadio.id == "music_radio1", "MUSIC_BANK.music_radio1() works");

        AudioMixer.reset();
    }

    static function testDynamicGetForAllSounds() {
        Sys.println(" - Testing dynamic get() and factory for every single sound ID in bank...");
        AudioMixer.reset();

        for (id in SoundBank.ALL_SOUND_IDS) {
            var s = SoundBank.get(id);
            assert(s != null, 'SoundBank.get("$id") returns valid Sfx');
            assert(s.id == id, 'Sfx ID matches "$id"');
            assert(s.group >= 0 && s.group <= 2, 'Sfx group is valid (0, 1, or 2)');
            assert(!s.isPlaying(), 'Sfx is not playing by default');
        }

        AudioMixer.reset();
    }
}
