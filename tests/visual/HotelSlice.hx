package tests.visual;

import h2d.Object;
import h2d.Bitmap;
import h2d.Text;
import h2d.Interactive;
import h2d.Tile;
import com.Protocol.HotelState;
import com.Protocol.RoomState;
import com.Protocol.ClientState;
import mh.assets.AssetCatalog;

class HotelSlice extends Object {
    public static inline var ROOM_WIDTH:Float = 256.0;
    public static inline var ROOM_HEIGHT:Float = 128.0;

    public var onPlaceClient:ClientState->Int->Int->Void;
    public var onCollectClient:ClientState->Int->Int->Void;
    public var onBuildRoom:Int->Int->Void;

    var roomsContainer:Object;
    var clientSlices:Map<Int, ClientSlice>;

    public function new(parent:Object) {
        super(parent);
        roomsContainer = new Object(this);
        clientSlices = new Map();
    }

    public function renderHotel(state:HotelState, ?selectedClient:ClientState):Void {
        roomsContainer.removeChildren();
        clientSlices = new Map();

        if (state == null || state.rooms == null) return;

        var font = AssetCatalog.getFont("small");

        var minCx = 0;
        var maxCx = 0;
        var minCy = 0;
        var maxCy = 0;

        for (r in state.rooms) {
            if (r.cx < minCx) minCx = r.cx;
            if (r.cx > maxCx) maxCx = r.cx;
            if (r.cy < minCy) minCy = r.cy;
            if (r.cy > maxCy) maxCy = r.cy;

            renderSingleRoom(r, state, selectedClient, font);
        }

        var candidateSpots = [
            {cx: maxCx + 1, cy: 0},
            {cx: minCx - 1, cy: 0},
            {cx: 0, cy: maxCy + 1}
        ];

        for (spot in candidateSpots) {
            var exists = false;
            for (r in state.rooms) {
                if (r.cx == spot.cx && r.cy == spot.cy) {
                    exists = true;
                    break;
                }
            }
            if (!exists) {
                renderBuildSpot(spot.cx, spot.cy, font);
            }
        }
    }

    function renderSingleRoom(r:RoomState, state:HotelState, selectedClient:Null<ClientState>, font:h2d.Font):Void {
        var roomObj = new Object(roomsContainer);
        var posX = r.cx * ROOM_WIDTH;
        var posY = -r.cy * ROOM_HEIGHT;

        roomObj.x = posX;
        roomObj.y = posY;

        var tileName = switch (r.type) {
            case R_Lobby: "roomLobby";
            case R_Bar: "roomBar";
            case R_Laundry: "roomLaundry";
            case R_Trash: "roomTrash";
            default: "roomNew";
        };

        var tile = AssetCatalog.getTile("rooms", tileName);
        var bmp = new Bitmap(tile, roomObj);
        bmp.scale(0.5);

        var label = new Text(font, roomObj);
        label.text = '(${r.cx}, ${r.cy}) ${r.type}';
        label.textColor = 0xFFFFFF;
        label.scale(0.6);
        label.x = 8;
        label.y = 8;

        var clientInRoom:Null<ClientState> = null;
        if (state.clients != null) {
            for (c in state.clients) {
                if (c.rx == r.cx && c.ry == r.cy && (r.cx != 0 || r.cy != 0)) {
                    clientInRoom = c;
                    break;
                }
            }
        }

        if (clientInRoom != null) {
            var cSlice = new ClientSlice(clientInRoom, roomObj);
            cSlice.x = ROOM_WIDTH * 0.5;
            cSlice.y = ROOM_HEIGHT * 0.55;
            clientSlices.set(clientInRoom.id, cSlice);

            if (clientInRoom.done) {
                var bubble = new Text(font, roomObj);
                bubble.text = "[RECOLTER OR]";
                bubble.textColor = 0xFFDD00;
                bubble.scale(0.75);
                bubble.x = ROOM_WIDTH * 0.5 - 45;
                bubble.y = 12;

                var bubbleInteractive = new Interactive(100, 30, roomObj);
                bubbleInteractive.x = ROOM_WIDTH * 0.5 - 50;
                bubbleInteractive.y = 10;
                bubbleInteractive.onClick = function(_) {
                    if (onCollectClient != null) {
                        onCollectClient(clientInRoom, r.cx, r.cy);
                    }
                };
            }
        }

        var inter = new Interactive(ROOM_WIDTH, ROOM_HEIGHT, roomObj);
        inter.onClick = function(_) {
            if (selectedClient != null && clientInRoom == null && r.type == R_Bedroom) {
                if (onPlaceClient != null) {
                    onPlaceClient(selectedClient, r.cx, r.cy);
                }
            }
        };
    }

    function renderBuildSpot(cx:Int, cy:Int, font:h2d.Font):Void {
        var spotObj = new Object(roomsContainer);
        spotObj.x = cx * ROOM_WIDTH;
        spotObj.y = -cy * ROOM_HEIGHT;

        var bg = new Bitmap(Tile.fromColor(0x333355), spotObj);
        bg.width = ROOM_WIDTH;
        bg.height = ROOM_HEIGHT;
        bg.alpha = 0.4;

        var txt = new Text(font, spotObj);
        txt.text = '+ CONSTRUIRE (${cx}, ${cy})';
        txt.textColor = 0xAAFF88;
        txt.scale(0.65);
        txt.x = 20;
        txt.y = 50;

        var inter = new Interactive(ROOM_WIDTH, ROOM_HEIGHT, spotObj);
        inter.onClick = function(_) {
            if (onBuildRoom != null) {
                onBuildRoom(cx, cy);
            }
        };
    }
}
