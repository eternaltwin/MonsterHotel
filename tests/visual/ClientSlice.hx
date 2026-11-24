package tests.visual;

import h2d.Object;
import h2d.Anim;
import h2d.Text;
import h2d.Interactive;
import h2d.Tile;
import com.Protocol.ClientState;
import mh.assets.AssetCatalog;

class ClientSlice extends Object {
    public var client(default, null):ClientState;
    public var isSelected(default, null):Bool = false;

    var anim:Anim;
    var label:Text;
    var interactive:Interactive;
    var onSelectCb:ClientSlice->Void;

    public function new(client:ClientState, parent:Object, ?onSelect:ClientSlice->Void) {
        super(parent);
        this.client = client;
        this.onSelectCb = onSelect;

        var animTiles = resolveAnimTiles(client);
        anim = new Anim(animTiles, 12, this);
        anim.scale(0.7);

        var totalHappiness = client.baseHappiness;
        if (client.hmods != null) {
            for (m in client.hmods) {
                totalHappiness += m.v;
            }
        }

        var font = AssetCatalog.getFont("small");
        label = new Text(font, this);
        label.text = '${client.type} (hap:$totalHappiness)';
        label.textColor = 0xFFEEAA;
        label.scale(0.65);
        label.x = -label.textWidth * 0.32;
        label.y = 50;

        interactive = new Interactive(120, 100, this);
        interactive.x = -60;
        interactive.y = -40;
        interactive.onClick = function(_) {
            if (onSelectCb != null) {
                onSelectCb(this);
            }
        };
    }

    static function resolveAnimTiles(client:ClientState):Array<Tile> {
        var typeStr = Std.string(client.type);
        if (typeStr.indexOf("C_") == 0) {
            typeStr = typeStr.substr(2).toLowerCase();
        }

        var candidateSeqs = [
            typeStr + "Idle",
            typeStr + "Walk",
            typeStr,
            "ghostMaskIdle",
            "groomWalk"
        ];

        for (seq in candidateSeqs) {
            for (atlas in ["monsters0", "monsters1", "monsters2"]) {
                if (AssetCatalog.hasAtlas(atlas)) {
                    var a = AssetCatalog.getAtlas(atlas);
                    if (a.getFrames(seq).length > 0) {
                        return AssetCatalog.getAnimTiles(atlas, seq, 0.5, 0.5);
                    }
                }
            }
        }

        return AssetCatalog.getAnimTiles("monsters0", "groomWalk", 0.5, 0.5);
    }

    public function setSelected(selected:Bool):Void {
        this.isSelected = selected;
        label.textColor = selected ? 0xFFDD00 : 0xFFEEAA;
        alpha = selected ? 1.0 : 0.85;
    }
}
