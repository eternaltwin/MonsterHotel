package tests;

import mh.platform.Capabilities;
import mh.platform.PlatformServices;
import mh.social.SocialManager;

class PlatformServicesTest {
    static function assert(cond:Bool, msg:String) {
        if (!cond) {
            throw 'Assertion failed: $msg';
        }
    }

    static function main() {
        Sys.println("Running PlatformServicesTest...");

        testCapabilities();
        testPlatformServicesProfileAndLanguage();
        testPlatformServicesUrlSafety();
        testPlatformServicesLocalAnalytics();
        testSafeRefusalOfPurchasesAndCloud();
        testSocialManagerCleanEmptyFriends();
        testSocialManagerMockGuestsAndVisits();

        Sys.println("All PlatformServicesTest assertions passed successfully!");
    }

    static function testCapabilities() {
        Sys.println(" - Testing capabilities flags...");
        Capabilities.setOfflineMode();
        assert(Capabilities.isOffline(), "Default mode is offline");
        assert(!Capabilities.hasNetwork, "hasNetwork is false");
        assert(!Capabilities.hasCloudSave, "hasCloudSave is false");
        assert(!Capabilities.hasInAppPurchases, "hasInAppPurchases is false");
        assert(!Capabilities.hasSocial, "hasSocial is false");
        assert(!Capabilities.hasLeaderboards, "hasLeaderboards is false");
        assert(!Capabilities.hasAnalytics, "hasAnalytics is false");

        Capabilities.hasNetwork = true;
        assert(!Capabilities.isOffline(), "Not offline when hasNetwork is true");
        Capabilities.setOfflineMode();
        assert(Capabilities.isOffline(), "Back to offline");
    }

    static function testPlatformServicesProfileAndLanguage() {
        Sys.println(" - Testing profile and language...");
        PlatformServices.setProfile("test_user_42", "Arthur Dent");
        assert(PlatformServices.getUserId() == "test_user_42", "getUserId matches");
        assert(PlatformServices.getUserName() == "Arthur Dent", "getUserName matches");

        var lang = PlatformServices.getLanguage();
        assert(lang != null && lang.length >= 2, 'getLanguage returns valid language code: $lang');
    }

    static function testPlatformServicesUrlSafety() {
        Sys.println(" - Testing URL safety rejection for obsolete domains...");
        // Historical/obsolete domains must be rejected
        assert(!PlatformServices.openUrl("http://monster-hotel.net/api"), "monster-hotel.net URL rejected");
        assert(!PlatformServices.openUrl("http://fb.monster-hotel.net/login"), "fb.monster-hotel.net rejected");
        assert(!PlatformServices.openUrl("http://motion-twin.com"), "motion-twin.com rejected");
        assert(!PlatformServices.openUrl(null), "null URL rejected");
        assert(!PlatformServices.openUrl(""), "empty URL rejected");
    }

    static function testPlatformServicesLocalAnalytics() {
        Sys.println(" - Testing local analytics logging...");
        PlatformServices.clearTrackedEvents();
        assert(PlatformServices.getTrackedEvents().length == 0, "Initial tracked events empty");

        PlatformServices.trackEvent("test_click", ["btn" => "play"]);
        var events = PlatformServices.getTrackedEvents();
        assert(events.length == 1, "Event tracked locally");
        assert(events[0].name == "test_click", "Event name matches");
        assert(events[0].params.get("btn") == "play", "Event params match");

        PlatformServices.clearTrackedEvents();
        assert(PlatformServices.getTrackedEvents().length == 0, "Cleared tracked events");
    }

    static function testSafeRefusalOfPurchasesAndCloud() {
        Sys.println(" - Testing safe refusal of purchases and cloud sync...");
        var purchaseResult:Null<ServiceStatus> = null;
        PlatformServices.purchaseProduct("gems_pack_1", function(status) {
            purchaseResult = status;
        });

        assert(purchaseResult != null, "Purchase callback fired immediately");
        switch (purchaseResult) {
            case Unavailable(reason):
                assert(reason.length > 0, 'Unavailable reason provided: $reason');
            default:
                throw "Expected Unavailable status for offline purchase";
        }

        var cloudResult:Null<ServiceStatus> = null;
        PlatformServices.syncCloud(function(status) {
            cloudResult = status;
        });
        assert(cloudResult != null, "Cloud callback fired immediately");
        switch (cloudResult) {
            case Unavailable(_): // OK
            default: throw "Expected Unavailable for cloud sync";
        }

        var leaderResult:Null<ServiceStatus> = null;
        PlatformServices.getLeaderboard("weekly_stars", function(status, data) {
            leaderResult = status;
            assert(data.length == 0, "Leaderboard data is empty list");
        });
        assert(leaderResult != null, "Leaderboard callback fired immediately");
    }

    static function testSocialManagerCleanEmptyFriends() {
        Sys.println(" - Testing SocialManager clean empty friends in offline mode...");
        SocialManager.reset();

        var friendsList:Null<Array<SocialFriend>> = null;
        SocialManager.getFriends(function(list) {
            friendsList = list;
        });
        assert(friendsList != null, "Friends callback received");
        assert(friendsList.length == 0, "Default friend list is clean empty list");

        var hotelFriends:Null<Array<SocialFriend>> = null;
        SocialManager.getHotelFriends(function(list) {
            hotelFriends = list;
        });
        assert(hotelFriends != null && hotelFriends.length == 0, "Hotel friends list is clean empty list");

        // Safe purchase refusal
        var purchaseRefused = false;
        SocialManager.requestPurchase("gold_pack_1", function(ok, msg) {
            purchaseRefused = !ok;
        });
        assert(purchaseRefused, "SocialManager safely refused purchase in offline mode");

        // Safe friend request refusal
        var reqSent = true;
        SocialManager.sendFriendRequest("any_user", function(ok) {
            reqSent = ok;
        });
        assert(!reqSent, "sendFriendRequest safely returned false");
    }

    static function testSocialManagerMockGuestsAndVisits() {
        Sys.println(" - Testing SocialManager mock guests and visits when enabled...");
        SocialManager.enableLocalMockGuests(true);

        var friendsList:Null<Array<SocialFriend>> = null;
        SocialManager.getFriends(function(list) {
            friendsList = list;
        });
        assert(friendsList != null && friendsList.length == 2, "Mock guest friends returned when enabled");
        assert(friendsList[0].id == "mock_groom", "First mock friend is mock_groom");

        // Test visit to mock guest
        var visitSuccess = false;
        var visitFixture:Dynamic = null;
        SocialManager.visitFriendHotel("mock_groom", function(ok, fixture) {
            visitSuccess = ok;
            visitFixture = fixture;
        });
        assert(visitSuccess, "Visiting mock guest succeeded");
        assert(visitFixture != null, "Visit fixture received");
        assert(visitFixture.isReadOnlyFixture == true, "Visit fixture is marked read-only");
        assert(visitFixture.ownerId == "mock_groom", "Fixture owner ID matches");

        // Test visit to non-existent friend
        var unknownVisit = true;
        SocialManager.visitFriendHotel("unknown_friend", function(ok, fixture) {
            unknownVisit = ok;
        });
        assert(!unknownVisit, "Visiting unknown friend safely failed");

        SocialManager.reset();
        assert(!SocialManager.areLocalMockGuestsEnabled(), "Mock guests disabled after reset");
    }
}
