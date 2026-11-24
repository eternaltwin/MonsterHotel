package mt.device;

class User {
	public static inline function isLogged():Bool return false;
	public static inline function getName():String return "Guest";
	public static inline function login():Void {}
	public static inline function logout():Void {}
	public static inline function play(url:String):Void {}
}
