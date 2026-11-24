import mt.Process;

/**
 * Base view process integrated into the 2D scene graph.
 * Attaches to Main.ME.scene by default and provides single-shot onNextUpdate callbacks.
 */
class H2dProcess extends Process {
	public var onNextUpdate : Null<Void->Void>;
	var clientActive : Bool;

	public function new(?p:Dynamic, #if heaps ?ctx:h2d.Object #else ?ctx:Dynamic #end) {
		var parentProc:Process = null;
		if (Std.isOfType(p, Process)) {
			parentProc = cast p;
		} else if (p != null && ctx == null) {
			ctx = cast p;
		}
		super(parentProc);

		if (ctx == null) {
			#if heaps
			if (Main.ME != null) ctx = Main.ME.scene;
			#end
		}

		onNextUpdate = null;
		name = "H2dProcess";
		clientActive = true;

		createRoot(ctx);
		#if heaps
		if (root != null) root.name = name;
		#end
	}

	override public function update() {
		super.update();
		if (onNextUpdate != null) {
			var cb = onNextUpdate;
			onNextUpdate = null;
			cb();
		}
	}

	override public function onDispose() {
		super.onDispose();
		onNextUpdate = null;
	}
}
