import mt.MLib;
import mt.deepnight.Lib;
import mh.audio.Sfx;
import mh.audio.AudioMixer;
import mh.audio.SoundBank;

class SoundMan extends mt.Process {
	static var _ME : SoundMan;
	public static var ME(get, set) : SoundMan;
	public static function get_ME():SoundMan {
		if (_ME == null) _ME = new SoundMan();
		return _ME;
	}
	public static function set_ME(v:SoundMan):SoundMan {
		return _ME = v;
	}
	static inline var DEBUG = false;
	public var musicVol(null, set) : Float;
	public var sfxVol(null, set) : Float;
	public var ambiantVol(null, set) : Float;
	public var generalVol(null, set) : Float;

	var music : Null<Sfx>;
	var ambiant : Null<Sfx>;
	var radioLoops : Bool;
	var currentStack : Array<String>;
	var sessionStack : Array<String>;
	var ambiantStack : Array<{s:Sfx, v:Float}>;
	var streamedSfx : Map<String, Sfx>;

	public static var MUSIC_BANK = SoundBank.MUSIC_BANK;

	public function new(?parent:mt.Process) {
		_ME = this;

		super(parent != null ? parent : Main.ME);

		Sfx.SHOW_PROGRESS_BARS = false;

		name = "SoundMan";
		ambiantStack = [];
		currentStack = [];
		sessionStack = [];
		streamedSfx = new Map();

		generalVol = 0.6;
		musicVol = 0.3;
		ambiantVol = 0;
		sfxVol = 1;
		radioLoops = false;

		streamedSfx["music_intro"] = MUSIC_BANK.music_intro();
		streamedSfx["ambiant"] = MUSIC_BANK.ambiant();
		streamedSfx["music_radio1"] = MUSIC_BANK.music_radio1();
		streamedSfx["music_radio2"] = MUSIC_BANK.music_radio2();
		streamedSfx["music_radio3"] = MUSIC_BANK.music_radio3();

		applySettings();
	}

	function set_generalVol(v:Float):Float {
		v = MLib.fclamp(v, 0, 1);
		generalVol = v;
		Sfx.setGlobalVolume(v);
		return v;
	}

	function set_ambiantVol(v:Float):Float {
		v = MLib.fclamp(v, 0, 1);
		ambiantVol = v;
		Sfx.setChannelVolume(2, v);
		return v;
	}

	function set_sfxVol(v:Float):Float {
		v = MLib.fclamp(v, 0, 1);
		sfxVol = v;
		Sfx.setChannelVolume(0, v);
		return v;
	}

	function set_musicVol(v:Float):Float {
		v = MLib.fclamp(v, 0, 1);
		musicVol = v;
		Sfx.setChannelVolume(1, v);
		return v;
	}

	public function startAmbiant() {
		if (DEBUG) trace("startAmbiant");
		stopAmbiant();
		var ambSfx = streamedSfx.get("ambiant");
		if (ambSfx != null)
			ambiant = ambSfx.playLoopOnChannel(2);
		cd.set("ambSound", Const.seconds(4));
		ambiantVol = 0;
	}

	public function stopAmbiant() {
		if (ambiant == null)
			return;

		Sfx.clearChannelWithFadeOut(2, 2000);
		ambiant = null;
	}

	public function stopMusic(?immediate:Bool = false) {
		if (music == null)
			return;

		if (immediate)
			music.stop();
		else
			music.stop(2000);

		music = null;
	}

	function playMusic(id:String, loop:Bool) {
		if (DEBUG) trace("playMusic id:" + id);
		stopMusic();

		var s = streamedSfx.get(id);
		if (s == null)
			return;

		music = loop ? s.playLoopOnChannel(1) : s.playOnChannel(1);
		music.setVolume(0);
		music.fade(1, 1000);

		if (!loop) {
			music.onEndOnce(function() {
				stopMusic();
				cd.set("radio", Const.seconds(Lib.rnd(10, 20)));
			});
		}
	}

	public static function mute() Sfx.muteGlobal();
	public static function unmute() Sfx.unmuteGlobal();

	inline function musicEnabled():Bool {
		return Main.ME != null && Main.ME.settings != null ? Main.ME.settings.music : true;
	}

	inline function sfxEnabled():Bool {
		return Main.ME != null && Main.ME.settings != null ? Main.ME.settings.sfx : true;
	}

	public function lowerMusic() {
		if (!isPlayingMusic())
			return;

		music.fade(0.4, 800);
	}

	public function restoreMusic() {
		if (!isPlayingMusic())
			return;

		music.fade(1, 2000);
	}

	public function spam(s:?Float->Sfx, vol:Float, n:Int, ms:Float) {
		createChildProcess(function(p) {
			if (!cd.hasSet("play", Const.seconds(ms / 1000))) {
				s(vol);
				n--;
			}
			if (n <= 0)
				p.destroy();
		});
	}

	function isPlayingMusic():Bool {
		return musicEnabled() && music != null && music.isPlaying();
	}

	public function introMusic() {
		playMusic("music_intro", false);
	}

	public function enableRadioLoops() {
		radioLoops = true;
		sessionStack = ["music_radio1", "music_radio2", "music_radio3"];
		sessionStack = Lib.shuffle(sessionStack, Std.random);
		sessionStack.push("music_intro");
		cd.set("radio", Const.seconds(Lib.rnd(6, 12)));
	}

	public function disableRadioLoops() {
		radioLoops = false;
	}

	public function stopEverything() {
		stopAmbiant();
		stopMusic();
		Sfx.clearChannel(0);
		Sfx.clearChannel(1);
		Sfx.clearChannel(2);
	}

	override function onDispose() {
		super.onDispose();

		stopEverything();

		ambiantStack = null;
		currentStack = null;
		sessionStack = null;
		streamedSfx = null;

		if (ME == this)
			ME = null;
	}

	function applySettings() {
		if (musicEnabled() && Sfx.isChannelMuted(1))
			Sfx.unmuteChannel(1);
		if (!musicEnabled() && !Sfx.isChannelMuted(1))
			Sfx.muteChannel(1);

		if (sfxEnabled() && Sfx.isChannelMuted(0)) {
			Sfx.unmuteChannel(0);
			Sfx.unmuteChannel(2);
		}
		if (!sfxEnabled() && !Sfx.isChannelMuted(0)) {
			Sfx.muteChannel(0);
			Sfx.muteChannel(2);
		}
	}

	function updateAmbiant() {
		if (isPlayingMusic() && ambiantVol >= 0.06)
			ambiantVol -= 0.001;

		if (!isPlayingMusic() && ambiantVol < 0.5)
			ambiantVol += 0.001;

		if (!cd.has("ambSound")) {
			if (ambiantStack.length == 0) {
				ambiantStack = [
					{s: SoundBank.a_dog(), v: 1.0},
					{s: SoundBank.a_dog(), v: 0.6},
					{s: SoundBank.a_cat1(), v: 1.0},
					{s: SoundBank.a_cat2(), v: 1.0},
					{s: SoundBank.a_car1(), v: 0.35},
					{s: SoundBank.a_car2(), v: 0.35},
					{s: SoundBank.a_car3(), v: 0.35},
					{s: SoundBank.a_car4(), v: 0.35},
					{s: SoundBank.a_car5(), v: 0.35},
					{s: SoundBank.a_horn4(), v: 0.1},
					{s: SoundBank.a_wings(), v: 1.0},
					{s: SoundBank.a_bird(), v: 1.0},
					{s: SoundBank.a_howl1(), v: 1.0},
					{s: SoundBank.a_howl2(), v: 1.0},
					{s: SoundBank.a_howl3(), v: 1.0},
					{s: SoundBank.a_howl4(), v: 1.0},
					{s: SoundBank.a_howl1(), v: 1.0},
					{s: SoundBank.a_howl2(), v: 1.0},
					{s: SoundBank.a_howl3(), v: 1.0},
					{s: SoundBank.a_howl4(), v: 1.0},
				];
				ambiantStack = Lib.shuffle(ambiantStack, Std.random);
			}
			var a = ambiantStack.pop();
			if (a != null && a.s != null) {
				a.s.playOnChannel(2, 0.6 * a.v * Lib.rnd(0.8, 1.1), Lib.rnd(-0.5, 0.5));
				var d = MLib.fmax(2000, a.s.getSoundDuration());
				cd.set("ambSound", Lib.rnd(0.8, 2.5) * (Const.FPS * d / 1000.0));
			}
		}
	}

	override function update() {
		super.update();

		Sfx.update();

		// Radio loops
		if (musicEnabled() && radioLoops && !isPlayingMusic() && !cd.has("radio")) {
			if (currentStack.length == 0)
				currentStack = sessionStack.copy();
			if (currentStack.length > 0)
				playMusic(currentStack.shift(), false);
		}

		// Ambiant
		if (ambiant != null)
			updateAmbiant();

		// Apply settings
		applySettings();
	}
}
