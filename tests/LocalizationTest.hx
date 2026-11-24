package tests;

import mt.data.GetText;
import mh.platform.Locale;
import haxe.io.Bytes;

class LocalizationTest {
    static function main() {
        trace("Running LocalizationTest...");

        // 1. Test Locale fallback and forcing
        Locale.forcedLang = null;
        var defaultLang = Locale.getLanguage();
        if (defaultLang == null || defaultLang.length != 2) {
            throw "Invalid default language: " + defaultLang;
        }

        Locale.forcedLang = "fr";
        if (Locale.getLanguage() != "fr") throw "Expected forcedLang fr";

        Locale.forcedLang = "nonexistent";
        // Should fallback to en
        if (Locale.getLanguage() != "en") throw "Expected fallback en for nonexistent lang";

        // 2. Test GetText loading MO
        var gtFr = new GetText();
        var frBytes = sys.io.File.getBytes("res/lang/fr.mo");
        gtFr.readMo(frBytes);

        var gtEn = new GetText();
        var enBytes = sys.io.File.getBytes("res/lang/en.mo");
        gtEn.readMo(enBytes);

        // 3. Test parameter substitution ::param::
        var str = gtFr.get("::n:: coins", {n: 42});
        trace("Translated param string: " + str);

        // 4. Test untranslated
        var untrans = gtFr.untranslated("Hello World 123");
        if (untrans != "Hello World 123") {
            throw "Untranslated failed: " + untrans;
        }

        trace("LocalizationTest passed successfully!");
    }
}
