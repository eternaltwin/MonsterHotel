package mh.net;

import com.Protocol;

class WireCodec {
    static final enums:Map<String,Dynamic> = [
        'Item' => Item, 'RoomType' => RoomType, 'ClientType' => ClientType,
        'Affect' => Affect, 'HappinessMod' => HappinessMod,
        'ClientGeneration' => ClientGeneration, 'GameCommand' => GameCommand,
        'GameEffect' => GameEffect, 'HotelMessage' => HotelMessage,
        'HotelFriendRequest' => HotelFriendRequest, 'SolverError' => SolverError
    ];
    public static function encode(v:Dynamic):Dynamic {
        if (v == null) return null;
        return switch Type.typeof(v) {
            case TEnum(e):
                var name = Type.getEnumName(e).split('.').pop();
                if (!enums.exists(name)) throw 'unsupported enum ' + name;
                var params = [for (p in Type.enumParameters(v)) encode(p)];
                var out:Dynamic = {tag:Type.enumConstructor(v), args:params}; Reflect.setField(out, "$"+"enum", name); out;
            case TClass(Array): [for (p in (cast v:Array<Dynamic>)) encode(p)];
            case TObject:
                var o:Dynamic = {};
                for (k in Reflect.fields(v)) Reflect.setField(o,k,encode(Reflect.field(v,k)));
                o;
            default: v;
        }
    }
    public static function decode(v:Dynamic):Dynamic {
        if (v == null) return null;
        if (Std.isOfType(v, Array)) return [for (p in (cast v:Array<Dynamic>)) decode(p)];
        if (Reflect.isObject(v) && !Std.isOfType(v, String)) {
            if (Reflect.hasField(v, "$"+"enum")) {
                var name:Dynamic = Reflect.field(v,"$"+"enum");
                var tag:Dynamic = Reflect.field(v,'tag');
                var args:Dynamic = Reflect.field(v,'args');
                if (!Std.isOfType(name,String) || !enums.exists(name) || !Std.isOfType(tag,String) || !Std.isOfType(args,Array)) throw 'invalid enum';
                return Type.createEnum(enums.get(name),tag,[for (p in (cast args:Array<Dynamic>)) decode(p)]);
            }
            var o:Dynamic = {};
            for (k in Reflect.fields(v)) Reflect.setField(o,k,decode(Reflect.field(v,k)));
            return o;
        }
        return v;
    }
}
