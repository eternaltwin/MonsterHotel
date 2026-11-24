package mh.platform;
class Log {
    public static function println(message:Dynamic):Void {
        #if sys
        Sys.println(Std.string(message));
        #elseif js
        js.Browser.console.log(message);
        #end
    }
}
