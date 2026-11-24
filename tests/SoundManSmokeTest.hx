package tests;

import SoundMan;
import mh.audio.AudioMixer;
import mh.audio.Sfx;
import mt.Process;

class SoundManSmokeTest {
	static var assertsPassed = 0;

	static function assert(cond:Bool, ?msg:String, ?pos:haxe.PosInfos) {
		if (!cond) {
			var m = (msg != null ? msg : "Assertion failed") + " at " + pos.fileName + ":" + pos.lineNumber;
			Sys.println("FAIL: " + m);
			Sys.exit(1);
		}
		assertsPassed++;
	}

	public static function main() {
		Sys.println("--- Starting SoundManSmokeTest ---");

		AudioMixer.reset();

		var sm = new SoundMan(null);
		assert(SoundMan.ME == sm, "SoundMan.ME should be set to active instance");

		// Volume properties
		sm.generalVol = 0.8;
		assert(Math.abs(AudioMixer.getGlobalVolume() - 0.8) < 0.001);

		sm.sfxVol = 0.7;
		assert(Math.abs(AudioMixer.getGroupVolume(AudioMixer.FX) - 0.7) < 0.001);

		sm.musicVol = 0.4;
		assert(Math.abs(AudioMixer.getGroupVolume(AudioMixer.MUSIC) - 0.4) < 0.001);

		sm.ambiantVol = 0.5;
		assert(Math.abs(AudioMixer.getGroupVolume(AudioMixer.AMBIENT) - 0.5) < 0.001);

		// Music and Ambiant controls
		sm.introMusic();
		sm.startAmbiant();
		sm.lowerMusic();
		sm.restoreMusic();

		// Radio loops
		sm.enableRadioLoops();
		sm.disableRadioLoops();

		// Spam process
		sm.spam(function(?v:Float) return Sfx.playOne([]), 1.0, 3, 50.0);

		// Process update tick
		Process.updateAll(1.0);

		// Mute / Unmute
		SoundMan.mute();
		assert(AudioMixer.isGlobalMuted());
		SoundMan.unmute();
		assert(!AudioMixer.isGlobalMuted());

		// Disposal
		sm.destroy();
		Process.updateAll(1.0);
		assert(SoundMan.ME == null, "SoundMan.ME should be cleared on dispose");

		Sys.println('SoundManSmokeTest passed successfully ($assertsPassed assertions)!');
	}
}
