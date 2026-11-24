import mt.Process;
import com.Protocol;
import mh.core.FixedClock;
import mh.platform.PlatformServices;

/**
 * Historical Main controller reconnected under the root hxd.App (Boot).
 * Holds the scene root, UI layers, global settings, and active view process.
 * Receives scene and clock from Boot instead of creating a secondary engine loop.
 */
class Main extends mt.Process {
	public static var ME : Main;
	public static var TOUCH : Bool = false;

	#if heaps
	public var scene : Null<h2d.Scene>;
	public var uiWrapper : Null<h2d.Layers>;
	public var gameWrapper : Null<h2d.Layers>;
	public var uiTilesSb : Null<h2d.SpriteBatch>;
	public var uiTextSb : Null<h2d.SpriteBatch>;
	#else
	public var scene : Null<Dynamic>;
	public var uiWrapper : Null<Dynamic>;
	public var gameWrapper : Null<Dynamic>;
	public var uiTilesSb : Null<Dynamic>;
	public var uiTextSb : Null<Dynamic>;
	#end

	public var clock : Null<FixedClock>;
	public var gameScale(default, null) : Float;
	public var clientActive : Bool;
	public var isTransitioning(default, null) : Bool;
	public var currentProc : Null<H2dProcess>;
	public var avgFps(default, null) : Float;

	public var settings(get, never) : Settings;
	var localSettings : Settings;

	public function new(#if heaps ?scene:h2d.Scene #else ?scene:Dynamic #end, ?clock:FixedClock, ?onReady:Void->Void) {
		super();
		ME = this;
		name = "Main";
		clientActive = true;
		isTransitioning = false;
		avgFps = Const.FPS;
		gameScale = 1.0;

		this.scene = scene;
		this.clock = clock;

		#if heaps
		if (scene != null) {
			gameWrapper = new h2d.Layers(scene);
			uiWrapper = new h2d.Layers(scene);
		}
		#end

		localSettings = getDefaultSettings();
		var saved:Dynamic = mt.deepnight.Lib.getCookie("cm2", "settings", null);
		if (saved != null) {
			for (field in ["music", "sfx", "lowq", "confirmGems", "showStocks", "showStay", "hideNotifs"]) {
				var value:Dynamic = Reflect.field(saved, field);
				if (Std.isOfType(value, Bool)) Reflect.setField(localSettings, field, value);
			}
			var language:Dynamic = Reflect.field(saved, "forcedLang");
			if (Std.isOfType(language, String) && mh.platform.Locale.isSupported(cast language))
				localSettings.forcedLang = (cast language:String).toLowerCase();
		}

		Lang.init();

		if (onReady != null) {
			onReady();
		}
	}

	function getDefaultSettings() : Settings {
		return {
			music: false,
			sfx: true,
			lowq: false,
			confirmGems: false,
			showStocks: false,
			showStay: false,
			forcedLang: null,
			hideNotifs: false
		};
	}

	inline function get_settings() : Settings {
		return localSettings;
	}

	public function getClientVersion() : Int {
		return Const.BUILD;
	}

	public function gotoUrl(url:String, ?target:String = "_self") : Void {
		PlatformServices.openUrl(url);
	}

	public function isLogged() : Bool {
		return true;
	}

	public function isAdmin() : Bool {
		return false;
	}

	public function transition(fn:Void->H2dProcess) : Void {
		if (isTransitioning) return;
		isTransitioning = true;

		if (currentProc != null) {
			currentProc.dispose();
			currentProc = null;
		}

		try {
			currentProc = fn();
		} catch (error:Dynamic) {
			isTransitioning = false;
			throw error;
		}
		isTransitioning = false;
	}

	/**
	 * Title router callback returning to main menu/title screen.
	 * Replaces legacy WebMain dispatch.
	 */
	public function gotoTitle() : Void {
		#if !connected
		if (Game.ME != null && !Game.ME.destroyed && !Game.ME.saveCookieState()) return;
		#end
		if (SceneRouter.ME != null) {
			SceneRouter.ME.showTitle();
			return;
		}
		if (currentProc != null) {
			currentProc.dispose();
			currentProc = null;
		}
	}

	public static function getScale(px:Float, ?cm:Float = 1.0):Float {
		#if responsive
		var wcm = mt.Metrics.px2cm( mt.Metrics.w() );
		return ( mt.Metrics.cm2px(cm)/px ) * ( wcm>=15 ? wcm/15 : 1 );
		#else
		return 1.0;
		#end
	}

	override public function update() : Void {
		super.update();
	}

	public function applyQuality():Void {
		gameScale = settings.lowq ? 0.65 : 1.0;
		#if heaps
		if (gameWrapper == null) return;
		var filter:h2d.filter.Filter = gameWrapper.filter;
		if (filter == null && settings.lowq) {
			filter = new h2d.filter.Nothing();
			gameWrapper.filter = filter;
		}
		if (filter != null) {
			filter.useScreenResolution = true;
			filter.resolutionScale = gameScale;
			filter.smooth = true;
			if (!settings.lowq && Std.isOfType(filter, h2d.filter.Nothing)) gameWrapper.filter = null;
		}
		#end
	}

	public function onAssetsReady() : Void {
		#if heaps
		if (uiWrapper != null) {
			if (Assets.tiles != null && Assets.tiles.tile != null) {
				uiTilesSb = Assets.newBatch(Assets.getBatchTile(Assets.tiles, "tiles"));
				uiWrapper.add(uiTilesSb, Const.DP_CTX_UI);
				uiTilesSb.filter = true;
			}
			if (Assets.fontHuge != null && Assets.fontHuge.tile != null) {
				uiTextSb = Assets.newBatch(Assets.getFontTile(Assets.fontHuge, "fontHuge"));
				uiWrapper.add(uiTextSb, Const.DP_CTX_UI);
				uiTextSb.filter = true;
			}
		}
		#end
	}

	override public function onResize() : Void {
		super.onResize();
		#if heaps
		if (scene != null) {
			// Update scale or reposition UI layers if needed
		}
		#end
	}

	override public function onDispose() : Void {
		super.onDispose();
		if (ME == this) ME = null;
		scene = null;
		uiWrapper = null;
		clock = null;
		currentProc = null;
	}
}
