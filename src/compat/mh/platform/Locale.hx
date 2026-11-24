package mh.platform;

class Locale {
    public static var forcedLang : Null<String> = null;

    public static function getLanguage() : String {
        if (forcedLang != null && forcedLang != "") {
            if (isSupported(forcedLang)) {
                return forcedLang.toLowerCase();
            }
            return "en";
        }
        var osLang = getSystemLanguage();
        if (osLang != null && isSupported(osLang)) {
            return osLang;
        }
        return "en";
    }

    public static function getSystemLanguage() : String {
        #if sys
        var env = Sys.getEnv("LANG");
        if (env != null && env.length >= 2) {
            return env.substr(0, 2).toLowerCase();
        }
        #elseif js
        var language = js.Browser.navigator.language;
        if (language != null && language.length >= 2) return language.substr(0, 2).toLowerCase();
        #end
        return "fr"; // Default locale for MH
    }

    public static function isSupported(lang:String) : Bool {
        return switch (lang.toLowerCase()) {
            case "fr", "en", "es", "de", "it", "pt": true;
            default: false;
        };
    }
}
