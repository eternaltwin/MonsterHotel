package;

import haxe.io.Bytes;
import hxd.fmt.pak.FileSystem;
import hxd.fmt.pak.FileSystem.FileInput;

class BootWeb {
    static function status(message:String):Void {
        var el = js.Browser.document.getElementById("status");
        if (el != null) el.textContent = message;
    }
    static function main() {
        BrowserGame.ready(); // Keep the public browser shell bridge in the generated bundle.
        status("Chargement du jeu…");
        var request = new js.html.XMLHttpRequest();
        request.open("GET", "res.pak", true);
        request.responseType = ARRAYBUFFER;
        request.onprogress = function(e) {
            if (e.lengthComputable) status("Chargement du jeu… " + Std.int(e.loaded * 100 / e.total) + "%");
        };
        request.onerror = function(_) status("Unable to load resources. Reload to retry.");
        request.onload = function(_) {
            if (request.status < 200 || request.status >= 300) {
                status("Unable to load resources (HTTP " + request.status + "). Reload to retry.");
                return;
            }
            try {
                var fs = new FileSystem();
                fs.addPak(new FileInput(Bytes.ofData(cast request.response)));
                hxd.Res.loader = new hxd.res.Loader(fs);
                // A CSS-pixel backing buffer bounds GPU usage and matches Heaps pointer coordinates.
                hxd.Window.getInstance().useScreenPixels = false;
                Main.TOUCH = js.Browser.navigator.maxTouchPoints>0;
                new Boot();
                status("");
            } catch (e:Dynamic) {
                status("Unable to start game: " + Std.string(e));
                js.Browser.console.error(e);
            }
        };
        request.send();
    }
}
