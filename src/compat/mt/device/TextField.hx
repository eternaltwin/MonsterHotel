package mt.device;

enum TextFieldType {
	TF_Text;
	TF_TextNoAutoCorrect;
	TF_Number;
}

enum TextFieldAction {
	ACT_Done;
	ACT_Next;
	ACT_Search;
}

class TextField {
	public var text : String = "";
	public var textColor : Int = 0xFFFFFF;
	public var maxLength : Int = 100;
	public var onTextChanged : Null<String->Void> = null;
	public var onFocusChanged : Null<Bool->Void> = null;
	public var onAction : Null<Void->Void> = null;
	public var type : TextFieldType = TF_Text;
	public var actionType : TextFieldAction = ACT_Done;
	public var visible : Bool = true;
	public var x : Float = 0.0;
	public var y : Float = 0.0;
	public var width : Float = 100.0;
	public var height : Float = 30.0;
	public var textSize : Float = 16.0;

	public function new() {}

	public function setPos(x:Float, y:Float):Void {
		this.x = x;
		this.y = y;
	}

	public function setSize(w:Float, h:Float):Void {
		this.width = w;
		this.height = h;
	}

	public function dispose():Void {}
	public function destroy():Void {}
}
