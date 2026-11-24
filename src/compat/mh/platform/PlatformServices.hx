package mh.platform;

import mh.platform.Capabilities;

typedef AnalyticsEvent = {
    var name : String;
    var params : Null<Map<String, Dynamic>>;
    var timestamp : Float;
}

/**
 * Unified platform services adapter providing safe local and offline fallbacks
 * for user profile, language, local analytics, external URL dispatch,
 * and safe refusal of purchases and cloud sync.
 */
class PlatformServices {
    static var trackedEvents : Array<AnalyticsEvent> = [];
    static var localUserId : String = "local_player";
    static var localUserName : String = "Hotel Manager";

    // --- Profile & Language ---

    public static inline function getUserId():String {
        return localUserId;
    }

    public static inline function getUserName():String {
        return localUserName;
    }

    public static inline function setProfile(id:String, name:String):Void {
        localUserId = id;
        localUserName = name;
    }

    public static function getLanguage():String {
        return Locale.getSystemLanguage();
    }

    // --- Open URL ---

    /**
     * Safely dispatches an external URL. Rejects obsolete Motion Twin domains.
     * In headless or test mode, returns true/false without crashing.
     */
    public static function openUrl(url:String):Bool {
        if (url == null || url == "") return false;

        // Block obsolete/historical Motion Twin server calls
        var lower = url.toLowerCase();
        if (lower.indexOf("monster-hotel.net") >= 0 || lower.indexOf("motion-twin.com") >= 0) {
            return false;
        }

        #if sys
        try {
            // Safe OS dispatch if available
            #if windows
            Sys.command("start", [url]);
            return true;
            #elseif (linux || mac)
            Sys.command("xdg-open", [url]);
            return true;
            #else
            return false;
            #end
        } catch (e:Dynamic) {
            return false;
        }
        #else
        return false;
        #end
    }

    // --- Local Analytics ---

    public static function trackEvent(name:String, ?params:Map<String, Dynamic>):Void {
        if (!Capabilities.hasAnalytics) {
            // Keep local diagnostic trace only
            trackedEvents.push({
                name: name,
                params: params,
                timestamp: haxe.Timer.stamp()
            });
            return;
        }
    }

    public static function getTrackedEvents():Array<AnalyticsEvent> {
        return trackedEvents;
    }

    public static function clearTrackedEvents():Void {
        trackedEvents = [];
    }

    // --- Cloud Save ---

    public static function syncCloud(cb:ServiceStatus->Void):Void {
        if (!Capabilities.hasCloudSave) {
            cb(Unavailable("Cloud save is disabled in offline mode."));
            return;
        }
        cb(Unavailable("Cloud backend not configured."));
    }

    // --- In-App Purchases ---

    public static function purchaseProduct(productId:String, cb:ServiceStatus->Void):Void {
        if (!Capabilities.hasInAppPurchases) {
            cb(Unavailable("In-app purchases are disabled in offline mode."));
            return;
        }
        cb(Error("No payment gateway available."));
    }

    // --- Leaderboards ---

    public static function getLeaderboard(leaderboardId:String, cb:ServiceStatus->Array<Dynamic>->Void):Void {
        if (!Capabilities.hasLeaderboards) {
            cb(Unavailable("Leaderboards are disabled in offline mode."), []);
            return;
        }
        cb(Unavailable("No leaderboard service available."), []);
    }
}
