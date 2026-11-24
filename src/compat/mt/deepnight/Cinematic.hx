package mt.deepnight;

import haxe.macro.Expr;

private typedef CinematicEvent = {
	f : Void->Void,
	t : Float,
	s : Null<String>,
}

class Cinematic {
	#if !macro
	public var turbo(default, null) : Bool;
	public var onAllComplete : Null<Void->Void>;

	var queues : Null<Array<Array<CinematicEvent>>>;
	var curQueue : Null<Array<CinematicEvent>>;
	var persistSignals : Null<Map<String, Bool>>;
	var fps : Int;
	#end

	public function new(?fps:Int = 30) {
		#if !macro
		this.fps = fps;
		turbo = false;
		queues = new Array();
		persistSignals = new Map();
		#end
	}

	#if !macro
	public function destroy() {
		queues = null;
		curQueue = null;
		persistSignals = null;
		onAllComplete = null;
	}
	#end

	static function error(?msg:String = "", p:Position) {
		#if macro
		haxe.macro.Context.error("Macro error: " + msg, p);
		#end
	}

	static function funName(e:Expr):Null<String> {
		switch (e.expr) {
			case EConst(c):
				switch (c) {
					case CIdent(v): return v;
					default:
				}
			default:
		}
		return null;
	}

	macro public function create(ethis:Expr, block:Expr):Expr {
		var r = __rchain(ethis, block);
		r = macro {
			$ethis.__beginNewQueue();
			$r;
		};
		return r;
	}

	macro public function chainToLast(ethis:Expr, block:Expr):Expr {
		var r = __rchain(ethis, block);
		r = macro {
			if ($ethis.isEmpty())
				$ethis.__beginNewQueue();
			$r;
		};
		return r;
	}

	#if macro
	static function __rchain(ethis:Expr, block:Expr):Expr {
		switch (block.expr) {
			case EBlock(el):
				var exprs = [];

				for (e in el) {
					var preDelay:Null<Expr> = null;
					var postDelay:Expr = macro 0;
					var signal:Null<Expr> = null;
					var topLevel = false;

					function parseSpecialExpr(de:Expr, strict:Bool):Expr {
						switch (de.expr) {
							case ECall(f, params):
								if (funName(f) == "end") {
									signal = params[0];
									return macro null;
								} else if (strict)
									error("unsupported expression", de.pos);
							case EConst(c):
								switch (c) {
									case CIdent(v):
										if (v == "end") {
											signal = macro "";
											return macro null;
										} else
											error("unexpected CIdent " + v, de.pos);
									case CInt(_):
										postDelay = de;
									default:
										error("unexpected EConst " + c, de.pos);
								}
							default:
								if (strict)
									error("unsupported expression", de.pos);
						}
						return de;
					}

					function parseChainedMethod(ce:Expr, ?level:Int = 0):Expr {
						switch (ce.expr) {
							case ECall(_), EConst(_):

							case EBlock(_):
								ce = __rchain(ethis, ce);

							case EWhile(cond, b, classic):
								topLevel = true;
								var mb = Cinematic.__rchain(ethis, b);
								return {pos: ce.pos, expr: EWhile(cond, mb, classic)};

							case EVars(_):
								error("forbidden variable assignation (using new variable declaration WITHIN a cinematic will lead to unexpected results)", ce.pos);

							case EUnop(_), EThrow(_):
								topLevel = true;

							case EFunction(name, f):
								topLevel = true;
								f.expr = Cinematic.__rchain(ethis, f.expr);

							case EFor(it, b):
								topLevel = true;
								var mb = Cinematic.__rchain(ethis, b);
								return {pos: ce.pos, expr: EFor(it, mb)};

							case ESwitch(es, cases, d):
								topLevel = true;
								for (c in cases)
									c.expr = Cinematic.__rchain(ethis, c.expr);
								if (d != null)
									d = Cinematic.__rchain(ethis, d);
								ce.expr = ESwitch(es, cases, d);

							case EIf(econd, eif, eelse):
								topLevel = true;
								var mif = Cinematic.__rchain(ethis, eif);
								var melse = eelse == null ? null : Cinematic.__rchain(ethis, eelse);
								return {pos: ce.pos, expr: EIf(econd, mif, melse)};

							case EBinop(op, e1, e2):
								if (level > 0)
									error("cannot combine multiple operators > or >>", e2.pos);
								if (op == OpGt) {
									topLevel = true;
									return Cinematic.__rchain(ethis, macro {$e1; $e2;});
								}
								if (op == OpShr) {
									preDelay = e1;
									switch (e2.expr) {
										case ECall(_):
										default: error("Only function calls are supported here", e2.pos);
									}
									return parseChainedMethod(e2);
								}

							default:
								error(Std.string(ce.expr).split("(")[0] + " is not supported in chain", ce.pos);
						}
						return ce;
					}

					e = parseSpecialExpr(e, false);
					e = parseChainedMethod(e);
					if (topLevel)
						exprs.push(e);
					else if (preDelay != null)
						exprs.push(macro {
							$ethis.__add(function() {
								$ethis.__addParallel(function() {$e;}, $preDelay);
							}, 0);
						});
					else if (signal != null)
						exprs.push(macro $ethis.__add(function() {$e;}, $postDelay, $signal));
					else
						exprs.push(macro $ethis.__add(function() {$e;}, $postDelay));
				}
				return {pos: block.pos, expr: EBlock(exprs)};
			default:
				return Cinematic.__rchain(ethis, macro {$block;});
		}
	}
	#end

	#if !macro
	public function signal(?s:String) {
		if (queues == null) return;
		for (q in queues)
			if (q.length > 0 && (q[0].s == s || q[0].s == "" || s == null))
				runEvent(q.splice(0, 1)[0]);
	}

	public function persistantSignal(s:String) {
		if (persistSignals != null)
			persistSignals.set(s, true);
		signal(s);
	}

	@:noCompletion public function __addParallel(cb:Void->Void, t:Int, ?signal:String) {
		if (queues != null)
			queues.push([{f: cb, t: fps * t / 1000.0, s: null}]);
	}

	@:noCompletion public function __add(cb:Void->Void, t:Int, ?signal:String) {
		if (curQueue != null)
			curQueue.push({f: cb, t: fps * t / 1000.0, s: signal});
	}

	@:noCompletion public function __beginNewQueue() {
		curQueue = [];
		if (queues != null)
			queues.push(curQueue);
	}

	public inline function isEmpty():Bool {
		return queues == null || queues.length == 0;
	}

	function runEvent(e:CinematicEvent) {
		if (e.s != null && persistSignals != null)
			persistSignals.remove(e.s);
		if (e.f != null)
			e.f();
	}

	public function skip() {
		turbo = true;
		while (queues != null && queues.length > 0)
			update(1.0);
		turbo = false;
	}

	public function cancelEverything() {
		queues = [];
		curQueue = null;
		if (persistSignals != null)
			persistSignals = new Map();
	}

	public function update(?dt:Float = 1.0) {
		if (queues == null) return;
		var i = 0;
		while (queues != null && i < queues.length) {
			var q = queues[i];
			if (q.length > 0) {
				q[0].t -= dt;
				while (q.length > 0 && q[0].t <= 0 && (turbo || q[0].s == null || (persistSignals != null && persistSignals.get(q[0].s))))
					runEvent(q.splice(0, 1)[0]);
			}
			if (q.length == 0) {
				if (queues != null)
					queues.splice(i, 1);
				if (isEmpty() && onAllComplete != null)
					onAllComplete();
			} else {
				i++;
			}
		}
		if (curQueue != null && curQueue.length == 0)
			curQueue = null;
	}
	#end
}
