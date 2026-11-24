package mh.audio;

/**
 * Sound effect wrapper providing playback, volume, panning, fading and lifecycle callbacks.
 * Compatible with legacy Sfx calls while running on modern audio backends.
 */
class Sfx {
    public static var SHOW_PROGRESS_BARS : Bool = false;

    public var id(default, null) : String;
    public var group(default, set) : Int;
    public var channel(get, set) : Int;
    public var volume(default, set) : Float = 1.0;
    public var panning(default, set) : Float = 0.0;
    public var loop : Bool = false;
    public var duration : Float; // in seconds
    public var isMuted : Bool = false;

    @:allow(mh.audio.AudioMixer)
    var handle : Null<AudioMixer.AudioVoiceHandle> = null;

    @:allow(mh.audio.AudioMixer)
    var isFading : Bool = false;
    @:allow(mh.audio.AudioMixer)
    var fadeStartVolume : Float = 1.0;
    @:allow(mh.audio.AudioMixer)
    var fadeTargetVolume : Float = 1.0;
    @:allow(mh.audio.AudioMixer)
    var fadeElapsed : Float = 0.0;
    @:allow(mh.audio.AudioMixer)
    var fadeDuration : Float = 0.0;
    @:allow(mh.audio.AudioMixer)
    var fadeOnEnd : Null<Void->Void> = null;

    var onEndCallback : Null<Void->Void> = null;

    public function new(id:String, group:Int = AudioMixer.FX, ?duration:Float) {
        this.id = id;
        this.group = group;
        this.duration = if (duration != null) duration else AudioMixer.getDriver().getSoundDuration(id);
    }

    function set_group(g:Int):Int {
        group = g;
        AudioMixer.syncSfxVolume(this);
        return group;
    }

    inline function get_channel():Int {
        return group;
    }

    inline function set_channel(c:Int):Int {
        group = c;
        return c;
    }

    var updatingFade : Bool = false;

    function set_volume(v:Float):Float {
        if (!updatingFade) {
            isFading = false;
            fadeOnEnd = null;
        }
        volume = Math.max(0.0, Math.min(1.0, v));
        AudioMixer.syncSfxVolume(this);
        return volume;
    }

    public function setVolume(v:Float):Void {
        volume = v;
    }

    @:allow(mh.audio.AudioMixer)
    function setFadeVolume(v:Float):Void {
        updatingFade = true;
        volume = v;
        updatingFade = false;
    }

    function set_panning(p:Float):Float {
        panning = Math.max(-1.0, Math.min(1.0, p));
        AudioMixer.syncSfxPan(this);
        return panning;
    }

    /**
     * Start playing this sound instance.
     * @param loop whether playback should loop indefinitely
     * @param volume playback volume (0.0 to 1.0)
     */
    public function play(?loopOrVolume:Dynamic, ?volumeOrPan:Dynamic):Sfx {
        if (loopOrVolume != null) {
            if (Std.isOfType(loopOrVolume, Bool)) {
                this.loop = cast loopOrVolume;
                if (volumeOrPan != null && (Std.isOfType(volumeOrPan, Float) || Std.isOfType(volumeOrPan, Int))) {
                    this.volume = Math.max(0.0, Math.min(1.0, cast volumeOrPan));
                }
            } else if (Std.isOfType(loopOrVolume, Float) || Std.isOfType(loopOrVolume, Int)) {
                this.volume = Math.max(0.0, Math.min(1.0, cast loopOrVolume));
                this.loop = false;
                if (volumeOrPan != null && (Std.isOfType(volumeOrPan, Float) || Std.isOfType(volumeOrPan, Int))) {
                    this.panning = cast volumeOrPan;
                }
            }
        }
        AudioMixer.playSfx(this);
        return this;
    }

    /**
     * Stop playback immediately or with an optional fade out duration.
     * Manual stops do not invoke onEndOnce callbacks.
     */
    public function stop(?fadeDurationSec:Float):Void {
        if (fadeDurationSec != null && fadeDurationSec > 0.0) {
            var dur = if (fadeDurationSec > 20.0) fadeDurationSec / 1000.0 else fadeDurationSec;
            fade(0.0, dur);
            fadeOnEnd = function() {
                AudioMixer.stopSfx(this);
            };
        } else {
            isFading = false;
            fadeOnEnd = null;
            AudioMixer.stopSfx(this);
        }
    }

    /**
     * Smoothly fade this instance volume to toVolume over durationSec seconds.
     * Accepts milliseconds for legacy compatibility when durationSec > 20.
     */
    public function fade(toVolume:Float, durationSec:Float):Void {
        var dur = if (durationSec > 20.0) durationSec / 1000.0 else durationSec;
        fadeStartVolume = volume;
        fadeTargetVolume = Math.max(0.0, Math.min(1.0, toVolume));
        fadeDuration = Math.max(0.0001, dur);
        fadeElapsed = 0.0;
        isFading = true;
        fadeOnEnd = null;
    }

    /**
     * Register a callback to be fired exactly once when the sound naturally ends.
     */
    public function onEndOnce(cb:Void->Void):Void {
        onEndCallback = cb;
    }


    public inline function setPan(p:Float):Void {
        panning = p;
    }

    public inline function setPanning(p:Float):Void {
        panning = p;
    }

    public function pan(targetPan:Float, ?duration_ms:Float):Sfx {
        panning = targetPan;
        return this;
    }

    public inline function isPlaying():Bool {
        return handle != null && handle.isPlaying;
    }

    public inline function getRealVolume():Float {
        return AudioMixer.calculateRealVolume(this);
    }

    public inline function getSoundDuration():Float {
        #if js
        if (handle != null && handle.duration > 0) return handle.duration * 1000.0;
        #end
        return duration * 1000.0; // returns milliseconds for legacy compatibility
    }

    public inline function getChannel():Int {
        return group;
    }

    public inline function setChannel(c:Int):Void {
        group = c;
    }

    public function mute():Void {
        isMuted = true;
        AudioMixer.syncSfxVolume(this);
    }

    public function unmute():Void {
        isMuted = false;
        AudioMixer.syncSfxVolume(this);
    }

    public function toggleMute():Void {
        if (isMuted) unmute() else mute();
    }

    public inline function playLoop(?volume:Float):Sfx {
        return play(true, volume);
    }

    public function playOnChannel(channelId:Int, ?volume:Float, ?pan:Float):Sfx {
        this.group = channelId;
        if (pan != null) this.panning = pan;
        return play(false, volume);
    }

    public function playLoopOnChannel(channelId:Int, ?loops:Int, ?volume:Float, ?pan:Float):Sfx {
        this.group = channelId;
        if (pan != null) this.panning = pan;
        return play(true, volume);
    }

    @:allow(mh.audio.AudioMixer)
    function triggerEndCallback():Void {
        if (onEndCallback != null) {
            var cb = onEndCallback;
            onEndCallback = null;
            cb();
        }
    }

    // --- Static Delegates for legacy Sfx class compatibility ---

    public static inline var FX : Int = AudioMixer.FX;
    public static inline var MUSIC : Int = AudioMixer.MUSIC;
    public static inline var AMBIENT : Int = AudioMixer.AMBIENT;

    public static inline function setGlobalVolume(v:Float):Void AudioMixer.setGlobalVolume(v);
    public static inline function getGlobalVolume():Float return AudioMixer.getGlobalVolume();
    public static inline function muteGlobal():Void AudioMixer.muteGlobal();
    public static inline function unmuteGlobal():Void AudioMixer.unmuteGlobal();
    public static inline function toggleMuteGlobal():Void AudioMixer.toggleMuteGlobal();
    public static inline function isGlobalMuted():Bool return AudioMixer.isGlobalMuted();

    public static inline function setChannelVolume(channel:Int, vol:Float):Void AudioMixer.setChannelVolume(channel, vol);
    public static inline function getChannelVolume(channel:Int):Float return AudioMixer.getChannelVolume(channel);
    public static inline function muteChannel(channel:Int):Void AudioMixer.muteChannel(channel);
    public static inline function unmuteChannel(channel:Int):Void AudioMixer.unmuteChannel(channel);
    public static inline function toggleMuteChannel(channel:Int):Bool return AudioMixer.toggleMuteChannel(channel);
    public static inline function isChannelMuted(channel:Int):Bool return AudioMixer.isChannelMuted(channel);

    public static inline function clearChannel(channel:Int):Void AudioMixer.clearChannel(channel);
    public static inline function clearChannelWithFadeOut(channel:Int, fadeDuration:Float):Void AudioMixer.clearChannelWithFadeOut(channel, fadeDuration);

    public static inline function playOne(randList:Array<?Float->Sfx>, ?volume:Float = 1.0):Null<Sfx> {
        if (randList == null || randList.length == 0) return null;
        var fn = randList[Std.random(randList.length)];
        return fn != null ? fn(volume) : null;
    }

    public static inline function getOne(randList:Array<?Float->Sfx>):Null<Sfx> {
        if (randList == null || randList.length == 0) return null;
        var fn = randList[Std.random(randList.length)];
        return fn != null ? fn() : null;
    }

    public static inline function update(?dt:Float):Void AudioMixer.update(dt);
}
