package mt.deepnight.slb;

class SpritePivot {
    public var isUndefined(default, null) : Bool;
    var usingFactor : Bool;

    public var coordX : Float;
    public var coordY : Float;

    public var centerFactorX : Float;
    public var centerFactorY : Float;

    public function new() {
        isUndefined = true;
    }

    public inline function toString():String {
        return if (isUndefined) "None";
            else if (isUsingCoord()) "Coord_" + Std.int(coordX) + "," + Std.int(coordY);
            else "Factor_" + Std.int(centerFactorX) + "," + Std.int(centerFactorY);
    }

    public inline function isUsingFactor():Bool return !isUndefined && usingFactor;
    public inline function isUsingCoord():Bool return !isUndefined && !usingFactor;

    public inline function setCenterRatio(xr:Float, yr:Float):Void {
        centerFactorX = xr;
        centerFactorY = yr;
        usingFactor = true;
        isUndefined = false;
    }

    public inline function setCoord(x:Float, y:Float):Void {
        coordX = x;
        coordY = y;
        usingFactor = false;
        isUndefined = false;
    }

    public function makeUndefined():Void {
        isUndefined = true;
    }

    public function clone():SpritePivot {
        var p = new SpritePivot();
        if (isUsingCoord())
            p.setCoord(coordX, coordY);
        if (isUsingFactor())
            p.setCenterRatio(centerFactorX, centerFactorY);
        return p;
    }
}
