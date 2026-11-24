package tools;

/** Lossless browser fallback generated from the preserved OGG sources with the pinned HL decoder. */
class WebAudioPack {
    static function main():Void {
        var source = "res/audio";
        var target = Sys.args()[0];
        if (target == null) throw "Missing browser audio output directory";
        if (!sys.FileSystem.exists(target)) sys.FileSystem.createDirectory(target);
        var files = sys.FileSystem.readDirectory(source).filter(name -> StringTools.endsWith(name,".ogg"));
        files.sort(Reflect.compare);
        for (name in files) {
            var data = new hxd.snd.OggData(sys.io.File.getBytes(source+"/"+name));
            if (data.sampleFormat != hxd.snd.Data.SampleFormat.I16 || data.channels < 1 || data.channels > 2 || data.samples <= 0)
                throw "Unsupported OGG source: " + name;
            var size = data.samples*data.channels*2;
            var pcm = haxe.io.Bytes.alloc(size);
            data.decode(pcm,0,0,data.samples);
            var output = new haxe.io.BytesOutput();
            output.bigEndian = false;
            output.writeString("RIFF"); output.writeInt32(size+36); output.writeString("WAVEfmt ");
            output.writeInt32(16); output.writeUInt16(1); output.writeUInt16(data.channels);
            output.writeInt32(data.samplingRate); output.writeInt32(data.samplingRate*data.channels*2);
            output.writeUInt16(data.channels*2); output.writeUInt16(16);
            output.writeString("data"); output.writeInt32(size); output.write(pcm);
            sys.io.File.saveBytes(target+"/"+name.substr(0,name.length-4)+".wav",output.getBytes());
        }
        Sys.println('Browser audio: ${files.length} PCM fallbacks generated');
    }
}
