package mh.save;

import com.Protocol;

class SaveEnvelope {
    public static inline var CURRENT_SCHEMA_VERSION : Int = 1;

    public var schemaVersion : Int;
    public var dataVersion : Int;
    public var savedAtMs : Float;
    public var settings : Dynamic;
    public var state : HotelState;

    public function new(state:HotelState, ?settings:Dynamic, ?schemaVersion:Int, ?dataVersion:Int, ?savedAtMs:Float) {
        this.schemaVersion = schemaVersion != null ? schemaVersion : CURRENT_SCHEMA_VERSION;
        this.dataVersion = dataVersion != null ? dataVersion : com.Protocol.DATA_VERSION;
        this.savedAtMs = savedAtMs != null ? savedAtMs : Date.now().getTime();
        this.settings = settings != null ? settings : {
            sfx: true,
            music: true,
            lowq: false,
            confirmGems: false,
            showStocks: true,
            showStay: true
        };
        this.state = state;
    }
}
