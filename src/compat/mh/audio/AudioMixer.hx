package mh.audio;

/**
 * Interface representing the low-level audio driver.
 * VirtualAudioDriver runs in --interp (unit tests and headless).
 * HeapsAudioDriver runs on HL when Heaps and OpenAL are available.
 */
interface IAudioDriver {
    function play(soundId:String, group:Int, loop:Bool, volume:Float, pan:Float):AudioVoiceHandle;
    function stop(handle:AudioVoiceHandle):Void;
    function setVolume(handle:AudioVoiceHandle, volume:Float):Void;
    function setPan(handle:AudioVoiceHandle, pan:Float):Void;
    function update(dt:Float):Void;
    function getSoundDuration(soundId:String):Float;
    function dispose():Void;
}

/**
 * Handle representing an active playback voice on the audio driver.
 */
class AudioVoiceHandle {
    public var id : Int;
    public var soundId : String;
    public var group : Int;
    public var loop : Bool;
    public var volume : Float;
    public var pan : Float;
    public var position : Float;
    public var duration : Float;
    public var isPlaying : Bool;
    public var onEnd : Null<Void->Void>;

    #if heaps
    public var hlChannel : Null<hxd.snd.Channel>;
    #end
    #if js
    public var browserAudio:Null<js.html.AudioElement>;
    #end

    public function new(id:Int, soundId:String, group:Int, loop:Bool, volume:Float, pan:Float, duration:Float) {
        this.id = id;
        this.soundId = soundId;
        this.group = group;
        this.loop = loop;
        this.volume = volume;
        this.pan = pan;
        this.duration = duration;
        this.position = 0.0;
        this.isPlaying = true;
    }
}

/**
 * Virtual audio driver that simulates playback, timing, fading and end callbacks
 * without requiring any native audio hardware or OpenAL / SDL subsystem.
 */
class VirtualAudioDriver implements IAudioDriver {
    var nextVoiceId : Int = 1;
    var voices : Array<AudioVoiceHandle>;
    var customDurations : Map<String, Float>;
    public var defaultDuration : Float = 1.0;

    public function new() {
        voices = [];
        customDurations = new Map();
        customDurations.set("_empty", 0.05);
    }

    public function setSoundDuration(soundId:String, durationSec:Float):Void {
        customDurations.set(soundId, durationSec);
    }

    public function getSoundDuration(soundId:String):Float {
        if (customDurations.exists(soundId)) {
            return customDurations.get(soundId);
        }
        return defaultDuration;
    }

    public function play(soundId:String, group:Int, loop:Bool, volume:Float, pan:Float):AudioVoiceHandle {
        var dur = getSoundDuration(soundId);
        var handle = new AudioVoiceHandle(nextVoiceId++, soundId, group, loop, volume, pan, dur);
        voices.push(handle);
        return handle;
    }

    public function stop(handle:AudioVoiceHandle):Void {
        if (handle == null) return;
        handle.isPlaying = false;
        voices.remove(handle);
    }

    public function setVolume(handle:AudioVoiceHandle, volume:Float):Void {
        if (handle != null) {
            handle.volume = volume;
        }
    }

    public function setPan(handle:AudioVoiceHandle, pan:Float):Void {
        if (handle != null) {
            handle.pan = pan;
        }
    }

    public function update(dt:Float):Void {
        if (dt <= 0) return;
        var i = voices.length - 1;
        while (i >= 0) {
            var v = voices[i];
            if (!v.isPlaying) {
                voices.splice(i, 1);
                i--;
                continue;
            }
            if (!v.loop) {
                v.position += dt;
                if (v.position >= v.duration) {
                    v.isPlaying = false;
                    voices.splice(i, 1);
                    if (v.onEnd != null) {
                        var cb = v.onEnd;
                        v.onEnd = null;
                        cb();
                    }
                }
            } else {
                v.position = (v.position + dt) % (v.duration > 0 ? v.duration : 1.0);
            }
            i--;
        }
    }

    public function dispose():Void {
        voices = [];
    }
}

#if heaps
/**
 * Native Heaps driver that bridges playback to hxd.snd.Manager and hxd.res.Sound.
 * Respects Heaps audio thread and channel groups.
 */
class HeapsAudioDriver implements IAudioDriver {
    var nextVoiceId : Int = 1;
    var channelGroups : Map<Int, hxd.snd.ChannelGroup>;
    var virtualFallback : VirtualAudioDriver;
    var voices : Array<AudioVoiceHandle>;

    public function new() {
        virtualFallback = new VirtualAudioDriver();
        voices = [];
        channelGroups = new Map();
        try {
            channelGroups.set(AudioMixer.FX, new hxd.snd.ChannelGroup("fx"));
            channelGroups.set(AudioMixer.MUSIC, new hxd.snd.ChannelGroup("music"));
            channelGroups.set(AudioMixer.AMBIENT, new hxd.snd.ChannelGroup("ambient"));
        } catch (e:Dynamic) {}
    }

    public function getSoundDuration(soundId:String):Float {
        try {
            var sound = hxd.Res.loader.loadCache("audio/" + soundId + ".ogg", hxd.res.Sound);
            if (sound != null && sound.getData() != null) {
                var sdat = sound.getData();
                if (sdat.samplingRate > 0) {
                    return sdat.samples / sdat.samplingRate;
                }
            }
        } catch (e:Dynamic) {}
        return virtualFallback.getSoundDuration(soundId);
    }

    public function play(soundId:String, group:Int, loop:Bool, volume:Float, pan:Float):AudioVoiceHandle {
        var dur = getSoundDuration(soundId);
        var handle = new AudioVoiceHandle(nextVoiceId++, soundId, group, loop, volume, pan, dur);
        try {
            var cgroup = channelGroups.get(group);
            var sound = hxd.Res.loader.loadCache("audio/" + soundId + ".ogg", hxd.res.Sound);
            if (sound != null) {
                var chan = sound.play(loop, volume, cgroup);
                handle.hlChannel = chan;
                chan.onEnd = function() {
                    handle.isPlaying = false;
                    voices.remove(handle);
                    if (handle.onEnd != null) {
                        var cb = handle.onEnd;
                        handle.onEnd = null;
                        cb();
                    }
                };
            }
        } catch (e:Dynamic) {}
        voices.push(handle);
        return handle;
    }

    public function stop(handle:AudioVoiceHandle):Void {
        if (handle == null) return;
        handle.isPlaying = false;
        if (handle.hlChannel != null) {
            try { handle.hlChannel.stop(); } catch (e:Dynamic) {}
            handle.hlChannel = null;
        }
        voices.remove(handle);
    }

    public function setVolume(handle:AudioVoiceHandle, volume:Float):Void {
        if (handle == null) return;
        handle.volume = volume;
        if (handle.hlChannel != null) {
            try { handle.hlChannel.volume = volume; } catch (e:Dynamic) {}
        }
    }

    public function setPan(handle:AudioVoiceHandle, pan:Float):Void {
        if (handle == null) return;
        handle.pan = pan;
    }

    public function update(dt:Float):Void {
        var i = voices.length - 1;
        while (i >= 0) {
            var v = voices[i];
            if (v.hlChannel == null && v.isPlaying) {
                if (!v.loop) {
                    v.position += dt;
                    if (v.position >= v.duration) {
                        v.isPlaying = false;
                        voices.splice(i, 1);
                        if (v.onEnd != null) {
                            var cb = v.onEnd;
                            v.onEnd = null;
                            cb();
                        }
                    }
                }
            }
            i--;
        }
    }

    public function dispose():Void {
        for (v in voices) stop(v);
        voices = [];
    }
}
#end

#if js
/** Browser decoding uses the bundled OGG bytes; Heaps' OGG decoder is HL-only. */
class BrowserAudioDriver implements IAudioDriver {
    var nextId = 1;
    var voices:Array<AudioVoiceHandle> = [];
    var urls:Map<String, String> = new Map();
    var durations:Map<String, Float> = new Map();
    public function new() {}
    public function getSoundDuration(id:String):Float return durations.exists(id) ? durations.get(id) : 1.0;
    public function play(id:String, group:Int, loop:Bool, volume:Float, pan:Float):AudioVoiceHandle {
		var audio = js.Browser.document.createAudioElement();
        var url = urls.get(id);
        if (url == null) {
            if (audio.canPlayType('audio/ogg; codecs="vorbis"') != "") {
                var bytes = hxd.Res.loader.load("audio/" + id + ".ogg").entry.getBytes();
                var blob = new js.html.Blob([bytes.getData()], {type:"audio/ogg"});
                url = js.html.URL.createObjectURL(blob);
            } else {
                url = "audio/" + StringTools.urlEncode(id) + ".wav";
            }
            urls.set(id, url);
        }
        var handle = new AudioVoiceHandle(nextId++, id, group, loop, volume, pan, 0);
        handle.browserAudio = audio;
        audio.src = url;
        audio.loop = loop;
        audio.volume = volume;
        audio.onloadedmetadata = function(_) {
            if (Math.isFinite(audio.duration) && audio.duration > 0) {
                durations.set(id, audio.duration);
                handle.duration = audio.duration;
            }
        };
        audio.onended = function(_) {
            handle.isPlaying = false;
            voices.remove(handle);
            if (handle.onEnd != null) { var done = handle.onEnd; handle.onEnd = null; done(); }
        };
        audio.onerror = function(_) {
            mh.platform.Log.println("Audio decoding failed: " + id);
            handle.isPlaying = false;
            voices.remove(handle);
        };
        voices.push(handle);
        audio.play().catchError(function(error) {
            mh.platform.Log.println("Audio playback failed: " + Std.string(error));
            handle.isPlaying = false;
            voices.remove(handle);
            return null;
        });
        return handle;
    }
    public function stop(handle:AudioVoiceHandle):Void {
        if (handle == null) return;
        handle.isPlaying = false;
        if (handle.browserAudio != null) { handle.browserAudio.pause(); handle.browserAudio.src = ""; handle.browserAudio = null; }
        voices.remove(handle);
    }
    public function setVolume(handle:AudioVoiceHandle, value:Float):Void {
        if (handle == null) return;
        handle.volume = value;
        if (handle.browserAudio != null) handle.browserAudio.volume = value;
    }
    public function setPan(handle:AudioVoiceHandle, value:Float):Void { if (handle != null) handle.pan = value; }
    public function update(dt:Float):Void {}
    public function dispose():Void {
        for (v in voices.copy()) stop(v);
        for (url in urls) if (StringTools.startsWith(url,"blob:")) js.html.URL.revokeObjectURL(url);
        urls = new Map();
    }
}
#end

typedef GroupFade = {
    var group : Int;
    var startVolume : Float;
    var targetVolume : Float;
    var elapsed : Float;
    var duration : Float;
    var onEnd : Null<Void->Void>;
}

/**
 * Main audio mixer managing volume channels/groups, fades, mute states, and active voices.
 * Groups:
 *  - 0: FX
 *  - 1: MUSIC
 *  - 2: AMBIENT
 */
class AudioMixer {
    public static inline var FX : Int = 0;
    public static inline var MUSIC : Int = 1;
    public static inline var AMBIENT : Int = 2;

    static var driver : Null<IAudioDriver> = null;

    static var globalVolume : Float = 1.0;
    static var globalMuted : Bool = false;

    static var groupVolumes : Map<Int, Float> = [
        FX => 1.0,
        MUSIC => 1.0,
        AMBIENT => 1.0
    ];

    static var groupMuted : Map<Int, Bool> = [
        FX => false,
        MUSIC => false,
        AMBIENT => false
    ];

    static var activeSfx : Array<Sfx> = [];
    static var groupFades : Map<Int, GroupFade> = new Map();
    static var lastStamp : Float = 0.0;

    /**
     * Initializes or overrides the active audio driver.
     */
    public static function initDriver(?customDriver:IAudioDriver):Void {
        if (driver != null) {
            driver.dispose();
            driver = null;
        }
        if (customDriver != null) {
            driver = customDriver;
            return;
        }
        #if (js && heaps)
        driver = new BrowserAudioDriver();
        #elseif heaps
        try {
            driver = new HeapsAudioDriver();
        } catch (e:Dynamic) {
            driver = new VirtualAudioDriver();
        }
        #else
        driver = new VirtualAudioDriver();
        #end
    }

    public static function getDriver():IAudioDriver {
        if (driver == null) {
            initDriver();
        }
        return driver;
    }

    /**
     * Reset the mixer state (useful between tests).
     */
    public static function reset():Void {
        stopAll();
        groupFades = new Map();
        globalVolume = 1.0;
        globalMuted = false;
        groupVolumes = [
            FX => 1.0,
            MUSIC => 1.0,
            AMBIENT => 1.0
        ];
        groupMuted = [
            FX => false,
            MUSIC => false,
            AMBIENT => false
        ];
        lastStamp = 0.0;
        initDriver();
    }

    // --- Global volume and mute ---

    public static inline function getGlobalVolume():Float {
        return globalVolume;
    }

    public static function setGlobalVolume(v:Float):Void {
        globalVolume = Math.max(0.0, Math.min(1.0, v));
        syncAllSfxVolumes();
    }

    public static inline function isGlobalMuted():Bool {
        return globalMuted;
    }

    public static function muteGlobal():Void {
        globalMuted = true;
        syncAllSfxVolumes();
    }

    public static function unmuteGlobal():Void {
        globalMuted = false;
        syncAllSfxVolumes();
    }

    public static function toggleMuteGlobal():Void {
        if (globalMuted) unmuteGlobal() else muteGlobal();
    }

    // --- Group volume and mute ---

    public static function getGroupVolume(group:Int):Float {
        return groupVolumes.exists(group) ? groupVolumes.get(group) : 1.0;
    }

    public static function setGroupVolume(group:Int, v:Float):Void {
        groupFades.remove(group);
        var clamped = Math.max(0.0, Math.min(1.0, v));
        groupVolumes.set(group, clamped);
        syncGroupSfxVolumes(group);
    }

    public static function isGroupMuted(group:Int):Bool {
        return groupMuted.exists(group) ? groupMuted.get(group) : false;
    }

    public static function muteGroup(group:Int):Void {
        groupMuted.set(group, true);
        syncGroupSfxVolumes(group);
    }

    public static function unmuteGroup(group:Int):Void {
        groupMuted.set(group, false);
        syncGroupSfxVolumes(group);
    }

    public static function toggleMuteGroup(group:Int):Bool {
        var m = !isGroupMuted(group);
        if (m) muteGroup(group) else unmuteGroup(group);
        return m;
    }

    // --- Channel aliases for legacy SoundMan compatibility ---

    public static inline function setChannelVolume(channel:Int, vol:Float):Void {
        setGroupVolume(channel, vol);
    }

    public static inline function getChannelVolume(channel:Int):Float {
        return getGroupVolume(channel);
    }

    public static inline function muteChannel(channel:Int):Void {
        muteGroup(channel);
    }

    public static inline function unmuteChannel(channel:Int):Void {
        unmuteGroup(channel);
    }

    public static inline function toggleMuteChannel(channel:Int):Bool {
        return toggleMuteGroup(channel);
    }

    public static inline function isChannelMuted(channel:Int):Bool {
        return isGroupMuted(channel);
    }

    public static inline function clearChannel(channel:Int):Void {
        stopGroup(channel);
    }

    public static inline function clearChannelWithFadeOut(channel:Int, fadeDurationMs:Float):Void {
        clearGroupWithFadeOut(channel, fadeDurationMs);
    }

    // --- Stopping and Fading ---

    public static function stopGroup(group:Int):Void {
        var sfxList = getByGroup(group);
        for (s in sfxList) {
            s.stop();
        }
    }

    public static function clearGroupWithFadeOut(group:Int, durationMsOrSec:Float):Void {
        var dur = if (durationMsOrSec > 20.0) durationMsOrSec / 1000.0 else durationMsOrSec;
        var sfxList = getByGroup(group);
        for (s in sfxList) {
            s.fade(0.0, dur);
            s.stop(dur);
        }
    }

    public static function stopAll():Void {
        var copy = activeSfx.copy();
        for (s in copy) {
            s.stop();
        }
        activeSfx = [];
    }

    public static function fadeGroup(group:Int, toVolume:Float, durationSec:Float, ?onEnd:Void->Void):Void {
        var dur = if (durationSec > 20.0) durationSec / 1000.0 else durationSec;
        dur = Math.max(0.0001, dur);
        var startVol = getGroupVolume(group);
        var targetVol = Math.max(0.0, Math.min(1.0, toVolume));
        groupFades.set(group, {
            group: group,
            startVolume: startVol,
            targetVolume: targetVol,
            elapsed: 0.0,
            duration: dur,
            onEnd: onEnd
        });
    }

    public static function getByGroup(group:Int):Array<Sfx> {
        return activeSfx.filter(function(s) return s.group == group);
    }

    public static inline function getByChannel(channel:Int):Array<Sfx> {
        return getByGroup(channel);
    }

    // --- Sfx voice integration ---

    public static function playSfx(sfx:Sfx):Void {
        if (sfx.isPlaying()) {
            stopSfx(sfx);
        }
        if (activeSfx.indexOf(sfx) < 0) {
            activeSfx.push(sfx);
        }

        var realVol = calculateRealVolume(sfx);
        var handle = getDriver().play(sfx.id, sfx.group, sfx.loop, realVol, sfx.panning);
        sfx.handle = handle;

        handle.onEnd = function() {
            sfx.handle = null;
            activeSfx.remove(sfx);
            sfx.triggerEndCallback();
        };
    }

    public static function stopSfx(sfx:Sfx):Void {
        if (sfx.handle != null) {
            getDriver().stop(sfx.handle);
            sfx.handle = null;
        }
        activeSfx.remove(sfx);
    }

    public static function calculateRealVolume(sfx:Sfx):Float {
        if (globalMuted || isGroupMuted(sfx.group) || sfx.isMuted) {
            return 0.0;
        }
        var gVol = getGroupVolume(sfx.group);
        var v = sfx.volume * globalVolume * gVol;
        return Math.max(0.0, Math.min(1.0, v));
    }

    public static function syncSfxVolume(sfx:Sfx):Void {
        if (sfx.handle != null) {
            getDriver().setVolume(sfx.handle, calculateRealVolume(sfx));
        }
    }

    public static function syncSfxPan(sfx:Sfx):Void {
        if (sfx.handle != null) {
            getDriver().setPan(sfx.handle, sfx.panning);
        }
    }

    static function syncAllSfxVolumes():Void {
        for (s in activeSfx) {
            syncSfxVolume(s);
        }
    }

    static function syncGroupSfxVolumes(group:Int):Void {
        for (s in activeSfx) {
            if (s.group == group) {
                syncSfxVolume(s);
            }
        }
    }

    // --- Main update loop ---

    public static function update(?dt:Float):Void {
        var elapsed:Float = 0.0;
        if (dt != null) {
            elapsed = dt;
            lastStamp = haxe.Timer.stamp();
        } else {
            var now = haxe.Timer.stamp();
            elapsed = lastStamp > 0.0 ? (now - lastStamp) : 0.016;
            lastStamp = now;
        }

        if (elapsed <= 0.0) return;

        // 1. Update group fades
        for (fade in groupFades) {
            fade.elapsed += elapsed;
            var t = Math.min(1.0, fade.elapsed / fade.duration);
            var curVol = fade.startVolume + (fade.targetVolume - fade.startVolume) * t;
            groupVolumes.set(fade.group, curVol);
            syncGroupSfxVolumes(fade.group);

            if (t >= 1.0) {
                groupFades.remove(fade.group);
                if (fade.onEnd != null) {
                    var cb = fade.onEnd;
                    fade.onEnd = null;
                    cb();
                }
            }
        }

        // 2. Update individual Sfx fades
        var i = activeSfx.length - 1;
        while (i >= 0) {
            var s = activeSfx[i];
            if (s.isFading) {
                s.fadeElapsed += elapsed;
                var t = Math.min(1.0, s.fadeElapsed / s.fadeDuration);
                var curVol = s.fadeStartVolume + (s.fadeTargetVolume - s.fadeStartVolume) * t;
                s.setFadeVolume(curVol);

                if (t >= 1.0) {
                    s.isFading = false;
                    s.setFadeVolume(s.fadeTargetVolume);
                    if (s.fadeOnEnd != null) {
                        var cb = s.fadeOnEnd;
                        s.fadeOnEnd = null;
                        cb();
                    }
                }
            }
            i--;
        }

        // 3. Update driver
        getDriver().update(elapsed);

        // 4. Clean up any inactive voices
        var k = activeSfx.length - 1;
        while (k >= 0) {
            var s = activeSfx[k];
            if (!s.isPlaying()) {
                activeSfx.splice(k, 1);
            }
            k--;
        }
    }
}
