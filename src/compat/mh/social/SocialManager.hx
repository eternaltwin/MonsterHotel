package mh.social;

typedef SocialFriend = {
    var net : Int;
    var id : String;
    var name : String;
    var avatar : String;
    var ?invitable : Bool;
    var ?hotelName : String;
    var ?stars : Int;
}

/**
 * Authoritative offline social manager providing safe stubs for friends,
 * mock guest visits (read-only fixtures), and safe refusal of cloud purchases.
 * Guarantees zero network calls and zero crashes in offline mode.
 */
class SocialManager {
    static var allowLocalMockGuests : Bool = false;

    static final MOCK_GUESTS : Array<SocialFriend> = [
        {
            net: 0,
            id: "mock_groom",
            name: "Groom Bot",
            avatar: "avatar_groom",
            invitable: false,
            hotelName: "Grand Mock Hotel",
            stars: 3
        },
        {
            net: 0,
            id: "mock_inspector",
            name: "Inspector Local",
            avatar: "avatar_inspector",
            invitable: false,
            hotelName: "Secret Suite",
            stars: 5
        }
    ];

    public static inline function isOnline():Bool {
        return false;
    }

    public static function enableLocalMockGuests(enable:Bool):Void {
        allowLocalMockGuests = enable;
    }

    public static inline function areLocalMockGuestsEnabled():Bool {
        return allowLocalMockGuests;
    }

    public static function getFriends(cb:Array<SocialFriend>->Void):Void {
        if (allowLocalMockGuests) {
            cb(MOCK_GUESTS.copy());
        } else {
            cb([]);
        }
    }

    public static function getHotelFriends(cb:Array<SocialFriend>->Void):Void {
        getFriends(cb);
    }

    public static function sendFriendRequest(friendId:String, cb:Bool->Void):Void {
        // Safe offline refusal
        cb(false);
    }

    public static function visitFriendHotel(friendId:String, cb:Bool->Null<Dynamic>->Void):Void {
        if (!allowLocalMockGuests) {
            cb(false, null);
            return;
        }

        for (g in MOCK_GUESTS) {
            if (g.id == friendId) {
                // Return read-only fixture representation
                var fixture = {
                    ownerId: g.id,
                    ownerName: g.name,
                    hotelName: g.hotelName,
                    stars: g.stars,
                    roomsCount: 4,
                    isReadOnlyFixture: true
                };
                cb(true, fixture);
                return;
            }
        }

        cb(false, null);
    }

    public static function requestPurchase(productId:String, cb:Bool->String->Void):Void {
        // Safe refusal of cloud/online purchases
        cb(false, "Purchases unavailable in offline mode.");
    }

    public static function reset():Void {
        allowLocalMockGuests = false;
    }
}
