package mh.platform;

/**
 * Result status for optional platform/network capabilities.
 */
enum ServiceStatus {
    Available;
    Unavailable(reason:String);
    Error(message:String);
}

/**
 * Capabilities flags governing availability of online/platform services.
 * In Monster Hotel, all services default to offline/unavailable.
 */
class Capabilities {
    public static var hasNetwork(default, set) : Bool = false;
    public static var hasCloudSave(default, set) : Bool = false;
    public static var hasInAppPurchases(default, set) : Bool = false;
    public static var hasSocial(default, set) : Bool = false;
    public static var hasLeaderboards(default, set) : Bool = false;
    public static var hasAnalytics(default, set) : Bool = false;

    public static function setOfflineMode():Void {
        hasNetwork = false;
        hasCloudSave = false;
        hasInAppPurchases = false;
        hasSocial = false;
        hasLeaderboards = false;
        hasAnalytics = false;
    }

    public static inline function isOffline():Bool {
        return !hasNetwork && !hasCloudSave && !hasInAppPurchases && !hasSocial && !hasLeaderboards;
    }

    static function set_hasNetwork(v:Bool):Bool return hasNetwork = v;
    static function set_hasCloudSave(v:Bool):Bool return hasCloudSave = v;
    static function set_hasInAppPurchases(v:Bool):Bool return hasInAppPurchases = v;
    static function set_hasSocial(v:Bool):Bool return hasSocial = v;
    static function set_hasLeaderboards(v:Bool):Bool return hasLeaderboards = v;
    static function set_hasAnalytics(v:Bool):Bool return hasAnalytics = v;
}
