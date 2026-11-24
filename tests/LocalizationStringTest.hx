package tests;

class LocalizationStringTest {
    static function checkString(value:Dynamic):Void {
        if (!Std.isOfType(value,String)) throw "Localized text must be a primitive string at Dynamic UI boundaries";
        #if js
        if (js.Syntax.code("typeof {0}",value)!="string") throw "Boxed translation";
        #end
    }
    static function main():Void {
        var text=new mt.data.GetText();
        text.emptyDictionary();
        var translated=text.get("Hello ::name::",{name:"hotel"});
        checkString(translated);
        if (translated!="Hello hotel") throw "Substitution changed";
        var bytes = #if sys sys.io.File.getBytes("res/lang/en.mo") #else haxe.Resource.getBytes("en") #end;
        text.readMo(bytes);
        checkString(text.get("This option hasn't been unlocked yet!"));
        trace("LocalizationStringTest passed");
    }
}
