package tests;

import mh.audio.AudioMixer;
import mh.audio.Sfx;

class AudioMixerTest {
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
        Sys.println("Running AudioMixerTest...");

        testGroupConstants();
        testChannelAndGroupAssignment();
        testVolumeAndMuteHierarchy();
        testFadeCurve();
        testGroupFade();
        testOnEndOnceCallback();
        testLoopingDoesNotTriggerOnEnd();
        testManualStopDoesNotTriggerOnEnd();
        testClearChannelWithFadeOut();

        Sys.println("All AudioMixerTest assertions passed successfully!");
    }

    static function testGroupConstants() {
        Sys.println(" - Testing group constants...");
        assert(AudioMixer.FX == 0, "FX group is 0");
        assert(AudioMixer.MUSIC == 1, "MUSIC group is 1");
        assert(AudioMixer.AMBIENT == 2, "AMBIENT group is 2");

        assert(Sfx.FX == 0, "Sfx.FX is 0");
        assert(Sfx.MUSIC == 1, "Sfx.MUSIC is 1");
        assert(Sfx.AMBIENT == 2, "Sfx.AMBIENT is 2");
    }

    static function testChannelAndGroupAssignment() {
        Sys.println(" - Testing channel and group assignment...");
        AudioMixer.reset();

        var fxSound = new Sfx("click1", AudioMixer.FX, 1.0);
        assert(fxSound.group == 0, "fxSound group is 0");
        assert(fxSound.channel == 0, "fxSound channel is 0");

        var musicSound = new Sfx("music_intro", AudioMixer.MUSIC, 5.0);
        assert(musicSound.group == 1, "musicSound group is 1");
        assert(musicSound.channel == 1, "musicSound channel is 1");

        var ambientSound = new Sfx("ambiant", AudioMixer.AMBIENT, 10.0);
        assert(ambientSound.group == 2, "ambientSound group is 2");
        assert(ambientSound.channel == 2, "ambientSound channel is 2");

        fxSound.play();
        musicSound.play();
        ambientSound.play();

        var fxList = AudioMixer.getByGroup(AudioMixer.FX);
        assert(fxList.length == 1 && fxList[0] == fxSound, "getByGroup(FX) returns fxSound");

        var musicList = AudioMixer.getByGroup(AudioMixer.MUSIC);
        assert(musicList.length == 1 && musicList[0] == musicSound, "getByGroup(MUSIC) returns musicSound");

        var ambList = AudioMixer.getByGroup(AudioMixer.AMBIENT);
        assert(ambList.length == 1 && ambList[0] == ambientSound, "getByGroup(AMBIENT) returns ambientSound");

        // Test channel reassignment
        fxSound.setChannel(2);
        assert(fxSound.group == 2, "Reassigned channel updates group to 2");
        assert(AudioMixer.getByGroup(AudioMixer.FX).length == 0, "FX group is now empty");
        assert(AudioMixer.getByGroup(AudioMixer.AMBIENT).length == 2, "Ambient group now has 2 sounds");

        AudioMixer.reset();
    }

    static function testVolumeAndMuteHierarchy() {
        Sys.println(" - Testing volume and mute hierarchy...");
        AudioMixer.reset();

        var fx = new Sfx("boost1", AudioMixer.FX, 2.0);
        var music = new Sfx("music_intro", AudioMixer.MUSIC, 5.0);
        fx.play(false, 1.0);
        music.play(true, 1.0);

        // Initial volumes
        assertNear(fx.getRealVolume(), 1.0, 0.001, "Initial FX real volume is 1.0");
        assertNear(music.getRealVolume(), 1.0, 0.001, "Initial Music real volume is 1.0");

        // Individual instance volume
        fx.setVolume(0.8);
        assertNear(fx.getRealVolume(), 0.8, 0.001, "FX real volume is 0.8");
        assertNear(music.getRealVolume(), 1.0, 0.001, "Music real volume unchanged");

        // Group volume
        AudioMixer.setGroupVolume(AudioMixer.FX, 0.5);
        assertNear(fx.getRealVolume(), 0.4, 0.001, "FX real volume is 0.8 * 0.5 = 0.4");
        assertNear(music.getRealVolume(), 1.0, 0.001, "Music real volume unchanged");

        // Global volume
        AudioMixer.setGlobalVolume(0.5);
        assertNear(fx.getRealVolume(), 0.2, 0.001, "FX real volume is 0.8 * 0.5 * 0.5 = 0.2");
        assertNear(music.getRealVolume(), 0.5, 0.001, "Music real volume is 1.0 * 1.0 * 0.5 = 0.5");

        // Group mute
        AudioMixer.muteGroup(AudioMixer.FX);
        assert(AudioMixer.isGroupMuted(AudioMixer.FX), "FX group is muted");
        assertNear(fx.getRealVolume(), 0.0, 0.001, "Muted FX group gives real volume 0.0");
        assertNear(music.getRealVolume(), 0.5, 0.001, "Unmuted music group unaffected");

        // Unmute group
        AudioMixer.unmuteGroup(AudioMixer.FX);
        assert(!AudioMixer.isGroupMuted(AudioMixer.FX), "FX group unmuted");
        assertNear(fx.getRealVolume(), 0.2, 0.001, "FX volume restored to 0.2");

        // Global mute
        AudioMixer.muteGlobal();
        assert(AudioMixer.isGlobalMuted(), "Global muted");
        assertNear(fx.getRealVolume(), 0.0, 0.001, "Global mute silences FX");
        assertNear(music.getRealVolume(), 0.0, 0.001, "Global mute silences Music");

        AudioMixer.unmuteGlobal();
        assert(!AudioMixer.isGlobalMuted(), "Global unmuted");
        assertNear(fx.getRealVolume(), 0.2, 0.001, "FX restored after global unmute");
        assertNear(music.getRealVolume(), 0.5, 0.001, "Music restored after global unmute");

        // Instance mute
        fx.mute();
        assert(fx.isMuted, "FX instance muted");
        assertNear(fx.getRealVolume(), 0.0, 0.001, "Instance mute gives volume 0.0");
        fx.unmute();
        assertNear(fx.getRealVolume(), 0.2, 0.001, "Instance unmute restores volume");

        AudioMixer.reset();
    }

    static function testFadeCurve() {
        Sys.println(" - Testing Sfx fade curve...");
        AudioMixer.reset();

        var sfx = new Sfx("fade_test", AudioMixer.FX, 10.0);
        sfx.play(false, 0.0);
        assertNear(sfx.volume, 0.0, 0.001, "Starts at 0.0");

        // Fade from 0.0 to 1.0 over 1.0 second
        sfx.fade(1.0, 1.0);

        // Step 1: 0.25s
        AudioMixer.update(0.25);
        assertNear(sfx.volume, 0.25, 0.01, "After 0.25s, volume is 0.25");

        // Step 2: 0.25s (total 0.50s)
        AudioMixer.update(0.25);
        assertNear(sfx.volume, 0.50, 0.01, "After 0.50s, volume is 0.50");

        // Step 3: 0.25s (total 0.75s)
        AudioMixer.update(0.25);
        assertNear(sfx.volume, 0.75, 0.01, "After 0.75s, volume is 0.75");

        // Step 4: 0.25s (total 1.00s)
        AudioMixer.update(0.25);
        assertNear(sfx.volume, 1.00, 0.001, "After 1.00s, volume is 1.00");

        // Further updates don't change volume beyond target
        AudioMixer.update(0.50);
        assertNear(sfx.volume, 1.00, 0.001, "Volume stays at 1.00 after fade ends");

        AudioMixer.reset();
    }

    static function testGroupFade() {
        Sys.println(" - Testing group fade...");
        AudioMixer.reset();

        AudioMixer.setGroupVolume(AudioMixer.MUSIC, 1.0);
        var fadeEnded = false;
        AudioMixer.fadeGroup(AudioMixer.MUSIC, 0.2, 2.0, function() {
            fadeEnded = true;
        });

        // Step 1.0s (halfway)
        AudioMixer.update(1.0);
        assertNear(AudioMixer.getGroupVolume(AudioMixer.MUSIC), 0.6, 0.01, "Halfway group volume is 0.6");
        assert(!fadeEnded, "Fade not yet ended");

        // Step 1.0s (completed)
        AudioMixer.update(1.0);
        assertNear(AudioMixer.getGroupVolume(AudioMixer.MUSIC), 0.2, 0.001, "Final group volume is 0.2");
        assert(fadeEnded, "Group fade onEnd called");

        AudioMixer.reset();
    }

    static function testOnEndOnceCallback() {
        Sys.println(" - Testing onEndOnce callback triggering...");
        AudioMixer.reset();

        var sfx = new Sfx("end_test", AudioMixer.FX, 1.0); // 1 second duration
        var endCount = 0;
        sfx.onEndOnce(function() {
            endCount++;
        });

        sfx.play(false, 1.0);
        assert(sfx.isPlaying(), "Sound is playing");

        // Advance 0.5s (not yet ended)
        AudioMixer.update(0.5);
        assert(sfx.isPlaying(), "Sound still playing at 0.5s");
        assert(endCount == 0, "Callback not fired at 0.5s");

        // Advance another 0.5s (1.0s total -> natural end)
        AudioMixer.update(0.5);
        assert(!sfx.isPlaying(), "Sound stopped playing at 1.0s");
        assert(endCount == 1, "Callback fired once at end");

        // Advance further: callback should NOT be called again
        AudioMixer.update(1.0);
        assert(endCount == 1, "Callback not fired again on subsequent updates");

        AudioMixer.reset();
    }

    static function testLoopingDoesNotTriggerOnEnd() {
        Sys.println(" - Testing looping playback does not trigger onEndOnce...");
        AudioMixer.reset();

        var loopSfx = new Sfx("loop_test", AudioMixer.MUSIC, 1.0);
        var endCalled = false;
        loopSfx.onEndOnce(function() {
            endCalled = true;
        });

        loopSfx.play(true, 1.0); // loop = true

        // Advance past duration
        AudioMixer.update(1.5);
        assert(loopSfx.isPlaying(), "Looping sound continues playing past duration");
        assert(!endCalled, "onEndOnce is not called on loop wrap");

        AudioMixer.update(2.0);
        assert(loopSfx.isPlaying(), "Looping sound still playing");
        assert(!endCalled, "Still not called");

        AudioMixer.reset();
    }

    static function testManualStopDoesNotTriggerOnEnd() {
        Sys.println(" - Testing manual stop does not fire onEndOnce...");
        AudioMixer.reset();

        var sfx = new Sfx("stop_test", AudioMixer.FX, 2.0);
        var endCalled = false;
        sfx.onEndOnce(function() {
            endCalled = true;
        });

        sfx.play(false, 1.0);
        AudioMixer.update(0.5);
        sfx.stop(); // Manual stop before 2.0s duration
        assert(!sfx.isPlaying(), "Sound stopped manually");

        AudioMixer.update(2.0);
        assert(!endCalled, "Manual stop did not invoke onEndOnce callback");

        AudioMixer.reset();
    }

    static function testClearChannelWithFadeOut() {
        Sys.println(" - Testing clearChannelWithFadeOut...");
        AudioMixer.reset();

        var s1 = new Sfx("amb1", AudioMixer.AMBIENT, 10.0);
        var s2 = new Sfx("amb2", AudioMixer.AMBIENT, 10.0);
        s1.play(true, 1.0);
        s2.play(true, 0.8);

        assert(s1.isPlaying() && s2.isPlaying(), "Both ambient sounds playing");

        // Clear channel 2 with fade out of 1.0 second
        AudioMixer.clearChannelWithFadeOut(AudioMixer.AMBIENT, 1.0);

        // At 0.5s, still playing but fading
        AudioMixer.update(0.5);
        assert(s1.isPlaying() && s2.isPlaying(), "Sounds still playing mid-fade");
        assertNear(s1.volume, 0.5, 0.05, "s1 volume faded to ~0.5");
        assertNear(s2.volume, 0.4, 0.05, "s2 volume faded to ~0.4");

        // At 1.0s, fade finishes and sounds stop
        AudioMixer.update(0.5);
        assert(!s1.isPlaying(), "s1 stopped after fade out");
        assert(!s2.isPlaying(), "s2 stopped after fade out");

        AudioMixer.reset();
    }
}
