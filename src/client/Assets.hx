import h2d.Tile;
import h2d.Font;
import mt.deepnight.slb.BLib;
import mt.deepnight.slb.HSprite;
import com.Protocol;
import com.GameData;
import mh.assets.AssetCatalog;
import mh.assets.LoadQueue;
import mh.audio.SoundBank;

/**
 * Historical Assets facade for Monster Hotel.
 * Delegates font queries to offline BMFonts via AssetCatalog,
 * audio queries to SoundBank, and atlas management to AssetCatalog/LoadQueue.
 */
class Assets {
	public static var READY = false;
	public static var SCALE = 1;

	public static var charset : String;
	public static var bg : mt.deepnight.slb.BLib;
	static var directTextures : Map<String, h2d.Tile> = new Map();
	public static var tiles : mt.deepnight.slb.BLib;
	public static var tiles1 : mt.deepnight.slb.BLib;
	public static var rooms : mt.deepnight.slb.BLib;
	public static var monsters0 : mt.deepnight.slb.BLib;
	public static var monsters1 : mt.deepnight.slb.BLib;
	public static var monsters2 : mt.deepnight.slb.BLib;
	public static var custo0 : mt.deepnight.slb.BLib;
	public static var preloader : mt.deepnight.slb.BLib;
	public static var intro : mt.deepnight.slb.BLib;

	public static var fontTiny : h2d.Font;
	public static var fontNormal : h2d.Font;
	public static var fontHuge : h2d.Font;
	public static var fontRoof : h2d.Font;

	public static var SBANK = SoundBank;

	static var loadQueue : Null<LoadQueue> = null;

	/** Missing-asset ids already reported, to avoid spamming the console every frame. */
	static var missingLogged : Map<String,Bool> = new Map();
	static var fallbackTile : Null<h2d.Tile> = null;

	/**
	 * An opaque white tile used as a safe placeholder whenever a real tile is missing.
	 * Never returns null: a Bitmap.tile must always be valid (h2d crashes on null tiles).
	 */
	public static function getFallbackTile() : h2d.Tile {
		if (fallbackTile == null) {
			try {
				if (tiles != null && tiles.hasGroup("white"))
					fallbackTile = tiles.getTile("white");
			} catch(e:Dynamic) {}
			if (fallbackTile == null)
				fallbackTile = h2d.Tile.fromColor(0xFFFFFF, 1, 1);
		}
		return fallbackTile;
	}

	/**
	 * Solid-colour tile honouring the ARGB alpha byte (as produced by `alpha(c, a)`).
	 * Heaps' Tile.fromColor ignores that byte and only reads its own `alpha` argument,
	 * so `Tile.fromColor(alpha(c, 0.2))` used to come out fully opaque (black boxes).
	 * Raw 0xRRGGBB (no alpha byte) stays opaque.
	 */
	public static function solidTile(argb:Int, ?w:Int = 1, ?h:Int = 1) : h2d.Tile {
		var a = (argb >>> 24) & 0xFF;
		var alphaF = a == 0 ? 1.0 : a / 255.0;
		return h2d.Tile.fromColor(argb & 0xFFFFFF, w, h, alphaF);
	}

	/** Reports a missing asset once per id. Used by the null-tile guards. */
	public static function logMissing(what:String) : Void {
		if (missingLogged.exists(what))
			return;
		missingLogged.set(what, true);
		mh.platform.Log.println('[Assets] Missing $what (using fallback)');
	}

	public static function hasTile(lib:BLib, id:String) : Bool {
		return lib != null && lib.hasGroup(id);
	}

	/** Returns a tile from a BLib, or null (logged once) if the atlas/group/frame is missing. */
	public static function getTileSafe(lib:BLib, id:String, ?frame:Int = 0) : Null<h2d.Tile> {
		if (lib == null) {
			logMissing('atlas for tile "$id"');
			return null;
		}
		try {
			if (!lib.hasGroup(id)) {
				logMissing('tile "$id"');
				return null;
			}
			return lib.getTile(id, frame);
		} catch(e:Dynamic) {
			logMissing('tile "$id" ($e)');
			return null;
		}
	}

	/** Same as BLib.getH2dBitmap, but guarantees a non-null Bitmap.tile. */
	public static function getH2dBitmapSafe(lib:BLib, id:String, ?frame:Int = 0, ?parent:h2d.Object, ?xr:Float = 0.0, ?yr:Float = 0.0) : h2d.Bitmap {
		var t = getTileSafe(lib, id, frame);
		if (t == null)
			t = getFallbackTile();
		if (xr != 0 || yr != 0)
			t.setCenterRatio(xr, yr);
		return new h2d.Bitmap(t, parent);
	}

	/** Same as BLib.getColoredH2dBitmap, but guarantees a non-null Bitmap.tile. */
	public static function getColoredH2dBitmapSafe(lib:BLib, id:String, ?col:UInt, ?frame:Int = 0, ?parent:h2d.Object) : h2d.Bitmap {
		var b = getH2dBitmapSafe(lib, id, frame, parent);
		if (col != null)
			// Raw 0xRRGGBB has no alpha byte: force opaque so the tint is visible
			b.color = h3d.Vector.fromColor((col & 0xFF000000) == 0 ? (col | 0xFF000000) : col);
		return b;
	}

	/**
	 * Same as BLib.h_get, but missing atlases/groups/frames are reported once and produce
	 * an invisible placeholder sprite instead of throwing or leaving a null tile around.
	 */
	public static function getHSpriteSafe(lib:BLib, id:String, ?frame:Int = 0, ?xr:Float = 0.0, ?yr:Float = 0.0, ?parent:h2d.Object) : mt.deepnight.slb.HSprite {
		if (lib != null && lib.tile != null && lib.hasGroup(id)) {
			try {
				var s = lib.h_get(id, frame, xr, yr, parent);
				if (s.tile == null) {
					logMissing('sprite "$id"');
					s.visible = false;
				}
				return s;
			} catch(e:Dynamic) {
				logMissing('sprite "$id" ($e)');
			}
		}
		else
			logMissing('sprite "$id"');

		var s = new mt.deepnight.slb.HSprite();
		s.visible = false;
		if (parent != null)
			parent.addChild(s);
		return s;
	}

	/** Tile used to build a SpriteBatch: always valid, even when the atlas failed to load. */
	public static function getBatchTile(lib:BLib, ?what:String = "atlas") : h2d.Tile {
		var t = lib != null ? lib.tile : null;
		if (t == null) {
			logMissing('$what tile (sprite batch)');
			t = getFallbackTile();
		}
		return t;
	}

	/** Tile used to build a font SpriteBatch: always valid, even when the font failed to load. */
	public static function getFontTile(font:h2d.Font, ?what:String = "font") : h2d.Tile {
		var t = font != null ? font.tile : null;
		if (t == null) {
			logMissing('$what tile (sprite batch)');
			t = getFallbackTile();
		}
		return t;
	}

	/**
	 * Creates a SpriteBatch that honours per-element scale/rotation.
	 * h2d.SpriteBatch defaults `hasRotationScale` to false, in which case flush()
	 * silently ignores scaleX/scaleY/rotation: panels then collapse to the raw
	 * 16x16 source tile, wallpapers draw 1:1 and sprites cannot mirror.
	 * All game/UI batches must go through this helper.
	 * Note: `hasUpdate` is deliberately left untouched (Fx drives its own pool).
	 */
	public static function newBatch(t:h2d.Tile, ?parent:h2d.Object) : h2d.SpriteBatch {
		var sb = new h2d.SpriteBatch(t, parent);
		sb.hasRotationScale = true;
		return sb;
	}

	public static function minimalInit():Void {
		AssetCatalog.init();

		fontTiny = AssetCatalog.getFont("small_26");
		if (fontTiny == null) fontTiny = AssetCatalog.getFont("small");

		preloader = mt.deepnight.slb.BLib.fromCatalog("preloader");
	}

	public static function init():Void {
		initComplete();
	}

	public static function initComplete():Void {
		if (READY) return;
		while (!READY) {
			progressiveInit();
		}
	}

	public static function progressiveInit():Float {
		if (READY) return 1.0;

		if (loadQueue == null) {
			loadQueue = new LoadQueue();

			loadQueue.add(function() {
				AssetCatalog.init();
			}, "catalogInit", 1.0);

			loadQueue.add(function() {
				fontTiny = AssetCatalog.getFont("small_26");
				fontNormal = AssetCatalog.getFont("large_36");
				fontHuge = AssetCatalog.getFont("large_72");
				fontRoof = AssetCatalog.getFont("roof_72");
			}, "fontsInit", 1.0);

			loadQueue.add(function() {
				bg = mt.deepnight.slb.BLib.fromCatalog("bgAssets.hd");
				monsters0 = mt.deepnight.slb.BLib.fromCatalog("monsters0.hd");
				monsters1 = mt.deepnight.slb.BLib.fromCatalog("monsters1.hd");
				monsters2 = mt.deepnight.slb.BLib.fromCatalog("monsters2.hd");
			}, "monstersInit", 2.0);

			loadQueue.add(function() {
				tiles = mt.deepnight.slb.BLib.fromCatalog("tilesheet0");
				tiles1 = mt.deepnight.slb.BLib.fromCatalog("tilesheet1");
				rooms = mt.deepnight.slb.BLib.fromCatalog("rooms0");
				custo0 = mt.deepnight.slb.BLib.fromCatalog("custo0.hd");
				intro = mt.deepnight.slb.BLib.fromCatalog("intro");
				preloader = mt.deepnight.slb.BLib.fromCatalog("preloader");
			}, "atlasesInit", 2.0);

			loadQueue.add(function() {
				var p = getDirectTexture("paris");
				if (p != null) directTextures.set("paris", p);
				var c = getDirectTexture("city");
				if (c != null) directTextures.set("city", c);
				READY = true;
			}, "finalizeInit", 1.0);
		}

		var progress = loadQueue.step();
		if (loadQueue.isDone) {
			READY = true;
		}
		return progress;
	}

	public static function createText(size:Int, ?col:UInt = 0xFFFFFF, ?txt:String, ?p:h2d.Sprite, ?sh:Dynamic):h2d.Text {
		var f = getFontForSize(size);
		var t = new h2d.Text(f, p);

		// Font sizes are expressed relative to the selected BMFont's native size.
		// (f==null means h2d falls back to its default font: don't rescale anything.)
		var baseSize = f == null ? 0.0 : (f == fontTiny ? 26.0 : (f == fontNormal ? 36.0 : 72.0));
		if (baseSize > 0 && size != baseSize)
			t.scale(size / baseSize);

		t.textColor = col;

		if (txt != null) {
			t.text = Lang.addNbsps(txt);
		}

		return t;
	}

	static function getFontForSize(size:Int) : Null<h2d.Font> {
		var f = size <= 26 ? fontTiny : (size <= 36 ? fontNormal : fontHuge);
		if (f == null)
			f = fontTiny != null ? fontTiny : (fontNormal != null ? fontNormal : fontHuge);
		if (f == null)
			logMissing('font (text size $size)');
		return f;
	}

	public static function createBatchText(sb:h2d.SpriteBatch, font:h2d.Font, ?a1:Dynamic, ?a2:Dynamic, ?a3:Dynamic):h2d.TextBatchElement {
		#if heaps
		if (font == null) {
			logMissing('font (batch text)');
			font = fontTiny != null ? fontTiny : (fontNormal != null ? fontNormal : fontHuge);
		}
		var baseSize:Float = (font == fontTiny) ? 26.0 : ((font == fontNormal) ? 36.0 : 72.0);
		var size:Float = baseSize;
		var col:UInt = 0xFFFFFF;
		var txt:Null<String> = null;

		if (a1 != null) {
			if (Std.isOfType(a1, String)) {
				txt = cast a1;
			} else {
				size = cast a1;
				if (a2 != null) {
					if (a3 != null) {
						col = cast a2;
						txt = Std.string(a3);
					} else if (Std.isOfType(a2, String)) {
						txt = cast a2;
					} else {
						col = cast a2;
					}
				}
			}
		}

		var t = new h2d.TextBatchElement(font, sb);
		t.textColor = col;
		t.setScale(size / baseSize);

		if (txt != null) {
			t.text = Lang.addNbsps(txt);
		}

		return t;
		#else
		return null;
		#end
	}

	/**
	 * Never returns null: reports a missing direct texture once instead of silently
	 * leaving a null Bitmap.tile behind.
	 */
	public static function getDirectTexture(id:String) : Null<h2d.Tile> {
		var t : Null<h2d.Tile> = directTextures.exists(id) ? directTextures.get(id) : null;
		if (t == null) {
			try {
				t = AssetCatalog.getDirectTexture(id);
			} catch(e:Dynamic) {
				t = null;
			}
		}
		if (t == null)
			logMissing('direct texture "$id"');
		return t;
	}

	/** getDirectTexture + white-pixel fallback: always returns a drawable tile. */
	public static function getDirectTextureSafe(id:String) : h2d.Tile {
		var t = getDirectTexture(id);
		return t != null ? t : getFallbackTile();
	}

	public static function getItemIcon(i:Item):String {
		return switch (i) {
			case I_Heat: "iconHeat";
			case I_Cold: "iconCold";
			case I_Odor: "iconOdor";
			case I_Noise: "iconNoise";
			case I_Gem: "moneyGem";
			case I_Money(_): "moneyGold";
			case I_Light: "iconMoonlight";
			case I_Color(_), I_Texture(_), I_Bath(_), I_Bed(_), I_Ceil(_), I_Furn(_), I_Wall(_): "iconPaint";
			case I_LunchBoxAll, I_LunchBoxCusto: "gift";
			case I_EventGift(_): "chest";
		}
	}

	public static function getAffectIcon(a:Affect):String {
		return switch (a) {
			case Heat: "iconHeat";
			case Cold: "iconCold";
			case Odor: "iconOdor";
			case Noise: "iconNoise";
			case SunLight: "iconLight";
		}
	}

	public static function getStockIconId(t:RoomType, ?crate:Bool = false):Null<String> {
		return switch (t) {
			case R_StockBeer: crate ? "box_beer" : "itemBeer";
			case R_StockPaper: crate ? "box_pq" : "iconPq";
			case R_StockSoap: crate ? "box_soap" : "iconSoap";
			case R_StockBoost: crate ? "battery" : "iconBattery";
			case R_CustoRecycler: null;
			default: "iconTodoRed";
		}
	}

	public static function getRoomIconId(t:RoomType):String {
		return switch (t) {
			case R_Bar: "roomBar";
			case R_Bedroom: "roomBedroom";
			case R_ClientRecycler: "roomRecycle";
			case R_Laundry: "roomLaundry";
			case R_Trash: "roomTrash";
			case R_StockBeer: "roomStockBeer";
			case R_StockPaper: "roomStockPq";
			case R_StockSoap: "roomStockSoap";
			case R_StockBoost: "roomStockBattery";
			case R_Library: "iconQuest";
			case R_FillerStructs: "iconPoutre";
			case R_LevelUp: "roomUnknown";
			case R_CustoRecycler: "iconSaw";
			case R_Bank: "iconSafe";
			case R_VipCall: "roomUnknown";
			case R_Lobby: "iconQueue";
		}
	}

	public static function getGoldIcon(n:Int):Dynamic {
		#if heaps
		var t = AssetCatalog.getTile("tilesheet0", "moneyGold");
		if (t == null) return null;
		var b = new h2d.Bitmap(t);
		return b;
		#else
		return null;
		#end
	}

	public static function getGemIcon(n:Int):Dynamic {
		#if heaps
		var t = AssetCatalog.getTile("tilesheet0", "moneyGem");
		if (t == null) return null;
		var b = new h2d.Bitmap(t);
		return b;
		#else
		return null;
		#end
	}

	public static function getClientIcon(t:ClientType, ?p:h2d.Sprite):Dynamic {
		#if heaps
		var frameName = switch (t) {
			case C_Bomb: "monsterBombIdle";
			case C_MobSpawner, C_Spawnling, C_Custom: "monsterSlimeIdle";
			case C_HappyLine: "ghostMaskIdle";
			case C_HappyColumn: "monsterEmpathyIdle";
			case C_Liker: "monsterPoringIdle";
			case C_Neighbour: "monsterEyeIdle";
			case C_Disliker: "monsterPearIdle";
			case C_Sad: "monsterSadIdle";
			case C_Cat: "monsterMaruIdle";
			case C_Plant: "monsterPlantIdle";
			case C_Repairer: "monsterCarefullIdle";
			case C_Vampire: "spectralSwordIdle";
			case C_Inspector: "monsterInspectorIdle";
			case C_Gifter: "monsterMaruIdle";
			case C_Gem: "monsterRoosterIdle";
			case C_Rich: "monsterRichIdle";
			case C_JoyBomb: "monsterJoyBombIdle";
			case C_Dragon: "monsterPyroIdle";
			case C_Emitter: "monsterFormolIdle";
			case C_MoneyGiver: "monsterWeekEnderIdle";
			case C_Halloween: "monsterBulb";
			case C_Christmas: "monsterSantaIdle";
		};

		var bmp:h2d.Bitmap = null;
		if (monsters0 != null && monsters0.hasGroup(frameName)) {
			bmp = monsters0.getH2dBitmap(frameName, p);
		} else if (monsters1 != null && monsters1.hasGroup(frameName)) {
			bmp = monsters1.getH2dBitmap(frameName, p);
		} else if (monsters2 != null && monsters2.hasGroup(frameName)) {
			bmp = monsters2.getH2dBitmap(frameName, p);
		} else {
			var tile = AssetCatalog.getTile("monsters0.hd", frameName);
			if (tile == null) tile = AssetCatalog.getTile("monsters1.hd", frameName);
			if (tile == null) tile = AssetCatalog.getTile("monsters2.hd", frameName);
			if (tile == null) {
				logMissing('client icon "$frameName"');
				tile = AssetCatalog.getTile("monsters1.hd", "monsterSlimeIdle");
			}
			if (tile != null) {
				bmp = new h2d.Bitmap(tile, p);
			}
		}

		return bmp;
		#else
		return null;
		#end
	}

	public static function getItemHSprite(i:Item, size:Float, ?xr:Float = 0.0, ?yr:Float = 0.0):Null<HSprite> {
		var e = switch (i) {
			case I_Bath(f): custo0.h_get("bath", f);
			case I_Bed(f): custo0.h_get("bed", f);
			case I_Ceil(f): custo0.h_get("ceil", f);
			case I_Furn(f): custo0.h_get("furn", f);
			case I_Wall(f): custo0.h_get("wall", f);
			case I_Cold, I_Heat, I_Odor, I_Noise, I_Light: tiles.h_get(getItemIcon(i));
			case I_Gem: tiles.h_get("moneyGem");
			default: return null;
		}
		e.filter = true;
		e.setCenterRatio(xr, yr);
		e.constraintSize(size);
		return e;
	}

	public static function destroy():Void {
		fontTiny = null;
		fontNormal = null;
		fontHuge = null;
		fontRoof = null;
		bg = null;
		tiles = null;
		tiles1 = null;
		rooms = null;
		monsters0 = null;
		monsters1 = null;
		monsters2 = null;
		custo0 = null;
		intro = null;
		preloader = null;
		directTextures = new Map();
		loadQueue = null;
		missingLogged = new Map();
		fallbackTile = null;
		READY = false;
	}
}
