package tests.visual;

import h2d.Object;
import h2d.Bitmap;
import h2d.Text;
import h2d.Interactive;
import h2d.Tile;
import mh.assets.AssetCatalog;
import mh.audio.AudioMixer;
import mh.audio.SoundBank;
import mh.audio.Sfx;

class AudioSmoke extends Object {
    var statusText:Text;
    var logText:Text;
    var frameCount:Int = 0;

    var currentMusic:Null<Sfx> = null;
    var currentAmbient:Null<Sfx> = null;

    public function new(parent:Object) {
        super(parent);
        initView();
    }

    function log(msg:String):Void {
        Sys.println("[AudioSmoke] " + msg);
        if (logText != null) {
            logText.text = msg + "\n" + logText.text.substr(0, 300);
        }
    }

    function initView():Void {
        log("Initializing AudioSmoke test...");
        AssetCatalog.init();
        AudioMixer.initDriver();

        var fontLarge = AssetCatalog.getFont("large");
        var fontSmall = AssetCatalog.getFont("small");

        // Background
        var bg = new Bitmap(Tile.fromColor(0x181e28), this);
        bg.width = 1024;
        bg.height = 768;

        // Title
        var title = new Text(fontLarge, this);
        title.text = "Monster Hotel - Audio Mixer & SoundBank Smoke Test";
        title.textColor = 0xFFDD55;
        title.scale(0.7);
        title.x = 30;
        title.y = 20;

        statusText = new Text(fontSmall, this);
        statusText.textColor = 0xAAEEFF;
        statusText.scale(0.7);
        statusText.x = 30;
        statusText.y = 70;
        updateStatus();

        logText = new Text(fontSmall, this);
        logText.textColor = 0x88FFAA;
        logText.scale(0.7);
        logText.x = 30;
        logText.y = 120;
        logText.text = "Ready to test sounds.";

        // Buttons
        var btnY = 200.0;

        createButton(30, btnY, "Play FX: Click", function() {
            log("Playing click1 sfx...");
            SoundBank.click1().play();
            updateStatus();
        });

        createButton(210, btnY, "Play FX: Gold", function() {
            log("Playing gold sfx...");
            SoundBank.gold().play();
            updateStatus();
        });

        createButton(390, btnY, "Play FX: Door", function() {
            log("Playing door sfx...");
            SoundBank.door().play();
            updateStatus();
        });

        btnY += 60;

        createButton(30, btnY, "Play Music: intro (Loop)", function() {
            log("Starting music: music_intro...");
            if (currentMusic != null) currentMusic.stop();
            currentMusic = SoundBank.music_intro();
            currentMusic.group = AudioMixer.MUSIC;
            currentMusic.play(true, 0.8);
            updateStatus();
        });

        createButton(250, btnY, "Play Music: radio1 (Loop)", function() {
            log("Starting music: music_radio1...");
            if (currentMusic != null) currentMusic.stop();
            currentMusic = SoundBank.music_radio1();
            currentMusic.group = AudioMixer.MUSIC;
            currentMusic.play(true, 0.8);
            updateStatus();
        });

        createButton(470, btnY, "Stop Music", function() {
            log("Stopping music...");
            if (currentMusic != null) {
                currentMusic.stop();
                currentMusic = null;
            }
            updateStatus();
        });

        btnY += 60;

        createButton(30, btnY, "Play Ambient: ambiant (Loop)", function() {
            log("Starting ambient: ambiant...");
            if (currentAmbient != null) currentAmbient.stop();
            currentAmbient = SoundBank.ambiant();
            currentAmbient.group = AudioMixer.AMBIENT;
            currentAmbient.play(true, 0.6);
            updateStatus();
        });

        createButton(250, btnY, "Stop Ambient", function() {
            log("Stopping ambient...");
            if (currentAmbient != null) {
                currentAmbient.stop();
                currentAmbient = null;
            }
            updateStatus();
        });

        btnY += 60;

        createButton(30, btnY, "Toggle Global Mute", function() {
            AudioMixer.toggleMuteGlobal();
            log("Global mute toggled: " + AudioMixer.isGlobalMuted());
            updateStatus();
        });

        createButton(210, btnY, "Toggle Music Mute", function() {
            AudioMixer.toggleMuteGroup(AudioMixer.MUSIC);
            log("Music mute toggled: " + AudioMixer.isGroupMuted(AudioMixer.MUSIC));
            updateStatus();
        });

        createButton(390, btnY, "Fade Music Out (1s)", function() {
            log("Fading music group out...");
            AudioMixer.fadeGroup(AudioMixer.MUSIC, 0.0, 1.0, function() {
                log("Music fade out complete.");
                updateStatus();
            });
        });

        createButton(570, btnY, "Fade Music In (1s)", function() {
            log("Fading music group in...");
            AudioMixer.fadeGroup(AudioMixer.MUSIC, 1.0, 1.0, function() {
                log("Music fade in complete.");
                updateStatus();
            });
        });

        btnY += 60;

        createButton(30, btnY, "Stop All Audio", function() {
            log("Stopping all audio...");
            AudioMixer.stopAll();
            currentMusic = null;
            currentAmbient = null;
            updateStatus();
        });
    }

    function createButton(x:Float, y:Float, label:String, onClick:Void->Void):Void {
        var btn = new Object(this);
        btn.x = x;
        btn.y = y;

        var font = AssetCatalog.getFont("small");
        var width = 170.0;
        var height = 36.0;

        var bg = new Bitmap(Tile.fromColor(0x2d3a4e), btn);
        bg.width = width;
        bg.height = height;

        var txt = new Text(font, btn);
        txt.text = label;
        txt.textColor = 0xFFFFFF;
        txt.scale(0.65);
        txt.x = 8;
        txt.y = 8;

        var inter = new Interactive(width, height, btn);
        inter.onClick = function(_) {
            onClick();
        };
        inter.onOver = function(_) {
            bg.color.setColor(0x3e5270);
        };
        inter.onOut = function(_) {
            bg.color.setColor(0x2d3a4e);
        };
    }

    function updateStatus():Void {
        var globalMuted = AudioMixer.isGlobalMuted();
        var fxMuted = AudioMixer.isGroupMuted(AudioMixer.FX);
        var musMuted = AudioMixer.isGroupMuted(AudioMixer.MUSIC);
        var ambMuted = AudioMixer.isGroupMuted(AudioMixer.AMBIENT);
        var musicVoices = AudioMixer.getByGroup(AudioMixer.MUSIC).length;
        var fxVoices = AudioMixer.getByGroup(AudioMixer.FX).length;
        var ambVoices = AudioMixer.getByGroup(AudioMixer.AMBIENT).length;

        statusText.text = 'Global Muted: $globalMuted | FX: $fxVoices (Muted: $fxMuted) | Mus: $musicVoices (Muted: $musMuted) | Amb: $ambVoices (Muted: $ambMuted)';
    }

    public function update(dt:Float):Void {
        AudioMixer.update();
        frameCount++;

        #if auto_exit
        // Automated verification sequence
        if (frameCount == 5) {
            log("[Auto] Step 1: Play FX click...");
            SoundBank.click1().play();
            updateStatus();
        } else if (frameCount == 15) {
            log("[Auto] Step 2: Play FX gold...");
            SoundBank.gold().play();
            updateStatus();
        } else if (frameCount == 25) {
            log("[Auto] Step 3: Start music (music_intro)...");
            currentMusic = SoundBank.music_intro();
            currentMusic.group = AudioMixer.MUSIC;
            currentMusic.play(true, 0.8);
            updateStatus();
        } else if (frameCount == 35) {
            log("[Auto] Step 4: Start ambient (ambiant)...");
            currentAmbient = SoundBank.ambiant();
            currentAmbient.group = AudioMixer.AMBIENT;
            currentAmbient.play(true, 0.6);
            updateStatus();
        } else if (frameCount == 45) {
            log("[Auto] Step 5: Mute & Unmute Music...");
            AudioMixer.toggleMuteGroup(AudioMixer.MUSIC);
            AudioMixer.toggleMuteGroup(AudioMixer.MUSIC);
            updateStatus();
        } else if (frameCount == 55) {
            log("[Auto] Step 6: Fade out music group...");
            AudioMixer.fadeGroup(AudioMixer.MUSIC, 0.0, 0.2);
        } else if (frameCount == 70) {
            log("[Auto] Step 7: Stop all sounds...");
            AudioMixer.stopAll();
            updateStatus();
        } else if (frameCount >= 80) {
            log("[Auto] AudioSmoke verification passed! Exiting.");
            hxd.System.exit();
        }
        #end
    }

    static function main() {
        new AudioSmokeApp();
    }
}

class AudioSmokeApp extends hxd.App {
    var smoke:AudioSmoke;

    override function init() {
        s2d.scaleMode = Resize;
        smoke = new AudioSmoke(s2d);
    }

    override function update(dt:Float) {
        if (hxd.Key.isDown(hxd.Key.ESCAPE)) {
            hxd.System.exit();
        }
        if (smoke != null) {
            smoke.update(dt);
        }
    }
}
