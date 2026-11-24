package mt;

class Utf8 {

	/**
		Contains the whole ASCII charset.
	**/
	public static var ASCII = " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~";

	/**
		The Latin1 (ISO 8859-1) charset (only the extra chars, no the ASCII part)
	**/
	public static var LATIN1 = "¡¢£¤¥¦§¨©ª«¬-®¯°±²³´µ¶·¸¹º»¼½¾¿ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿ";

	public static var DEFAULT_CHARS = ASCII + LATIN1;

	public static var NBSP = "\u00A0"; // UTF8=0xC2A0

	public static function sanitize(str:String) : String {
		var s = removeAccents(str);
		return removeAstrals(s);
	}

	public static function removeEmojis(str:String) : String {
		var s = new StringBuf();
		var it = new haxe.iterators.StringIteratorUnicode(str);
		for( p in it ) {
			if( !isAstral( p ) ) {
				s.addChar( p );
			}
		}
		return s.toString();
	}

	public static function removeAstrals(str:String) : String {
		return removeEmojis(str);
	}

	public static inline function isAstral(point:Int) : Bool {
		return ( point >= 0x10000 && point <= 0x10FFFF );
	}

	public static inline function getPlane(point:Int) : Int {
		return point >>> 16;
	}

	public static inline function removePlane(point:Int) : Int {
		return point & 0xffff;
	}

	public static function removeAccents( s : String ) : String {
		var b = new StringBuf();
		var it = new haxe.iterators.StringIteratorUnicode(s);
		for( c in it ) {
			switch( c ) {
			case "é".code, "è".code, "ê".code, "ë".code, "ẻ".code, "ể".code: b.addChar("e".code);
			case "É".code, "È".code, "Ê".code, "Ë".code, "Ẻ".code, "Ể".code: b.addChar("E".code);
			case "à".code, "â".code, "ä".code, "á".code, "ă".code, "ã".code, "å".code, "ả".code, "ẩ".code, "ẳ".code: b.addChar("a".code);
			case "À".code, "Â".code, "Ä".code, "Á".code, "Ă".code, "Ã".code, "Å".code, "Ả".code, "Ẩ".code, "Ẳ".code: b.addChar("A".code);
			case "ù".code, "û".code, "ü".code, "ú".code, "ū".code, "ủ".code, "ử".code: b.addChar("u".code);
			case "Ù".code, "Û".code, "Ü".code, "Ú".code, "Ū".code, "Ủ".code, "Ử".code: b.addChar("U".code);
			case "î".code, "ï".code, "í".code, "ì".code, "ỉ".code: b.addChar("i".code);
			case "Î".code, "Ï".code, "Í".code, "Ì".code, "Ỉ".code: b.addChar("I".code);
			case "ô".code, "ó".code, "ö".code, "õ".code, "ø".code, "ỏ".code, "ổ".code, "ở".code: b.addChar("o".code);
			case "Ô".code, "Ó".code, "Ö".code, "Õ".code, "Ø".code, "Ỏ".code, "Ổ".code, "Ở".code: b.addChar("O".code);
			case "ŷ".code, "ÿ".code, "ý".code, "ỳ".code, "ỷ".code: b.addChar("y".code);
			case "Ŷ".code, "Ÿ".code, "Ý".code, "Ỳ".code, "Ỷ".code: b.addChar("Y".code);
			case "æ".code, "Æ".code: b.addChar("a".code); b.addChar("e".code);
			case "œ".code, "Œ".code: b.addChar("o".code); b.addChar("e".code);
			case "ç".code: b.addChar("c".code);
			case "Ç".code: b.addChar("C".code);
			case "ñ".code: b.addChar("n".code);
			case "Ñ".code: b.addChar("N".code);
			case "š".code: b.addChar("s".code);
			case "Š".code: b.addChar("S".code);
			case "ž".code: b.addChar("z".code);
			case "Ž".code: b.addChar("Z".code);
			default:
				if (c > 0xFFFF)
					b.add(String.fromCharCode(c));
				else
					b.addChar(c);
			}
		}
		return b.toString();
	}

	public static function addNbsps<T:String>(str:T) : T {
		str = cast StringTools.replace(str, " !", NBSP+"!");
		str = cast StringTools.replace(str, " ?", NBSP+"?");
		str = cast StringTools.replace(str, " :", NBSP+":");
		str = cast StringTools.replace(str, " ;", NBSP+";");
		str = cast StringTools.replace(str, " / ", NBSP+"/"+NBSP);
		return str;
	}

	public static function uppercase( s : String ) : String {
		var r = new StringBuf();
		var it = new haxe.iterators.StringIteratorUnicode(s);
		for( c in it ) {
			if( c >= "a".code && c <= "z".code )
				r.addChar( c - 0x20 );
			else if( c >= "à".code && c <= "ö".code )
				r.addChar( c - 0x20 );
			else if( c >= "ø".code && c <= "þ".code )
				r.addChar( c - 0x20 );
			else if( c == 0x0153 )
				r.addChar( 0x0152 ); // œ -> Œ
			else if( c == 0x017E )
				r.addChar( 0x017D ); // ž -> Ž
			else if( c == 0x0161 )
				r.addChar( 0x0160 ); // š -> Š
			else if( c == "ÿ".code )
				r.addChar( 0x0178 ); // ÿ -> Ÿ
			else if( c > 0xFFFF )
				r.add(String.fromCharCode(c));
			else
				r.addChar( c );
		}
		return r.toString();
	}

	public static function lowercase( s : String ) : String {
		var r = new StringBuf();
		var it = new haxe.iterators.StringIteratorUnicode(s);
		for( c in it ) {
			if( c >= "A".code && c <= "Z".code )
				r.addChar( c + 0x20 );
			else if( c >= "À".code && c <= "Ö".code )
				r.addChar( c + 0x20 );
			else if( c >= "Ø".code && c <= "Þ".code )
				r.addChar( c + 0x20 );
			else if( c == 0x0178 )
				r.addChar( "ÿ".code ); // Ÿ -> ÿ
			else if( c == 0x0152 )
				r.addChar( 0x0153 ); // Œ -> œ
			else if( c == 0x017D )
				r.addChar( 0x017E ); // Ž -> ž
			else if( c == 0x0160 )
				r.addChar( 0x0161 ); // Š -> š
			else if( c > 0xFFFF )
				r.add(String.fromCharCode(c));
			else
				r.addChar( c );
		}
		return r.toString();
	}

	public static inline function length( s : String ) : Int {
		return (s : UnicodeString).length;
	}

	public static inline function sub( s : String, pos : Int, len : Int ) : String {
		return ((s : UnicodeString).substr(pos, len) : String);
	}

	public static function substring( s : String, startIndex : Int, ?endIndex : Int ) : String {
		var u:UnicodeString = s;
		if( endIndex == null ) {
			return (u.substr(startIndex) : String);
		} else {
			var len = endIndex - startIndex;
			if( len < 0 ) {
				var tmp = startIndex;
				startIndex = endIndex;
				len = tmp - startIndex;
			}
			return (u.substr(startIndex, len) : String);
		}
	}

	public static function capitalizeWord( s : String ) : String {
		if( s == null || s.length == 0 ) return s;
		return uppercase(sub(s, 0, 1)) + sub(s, 1, length(s) - 1);
	}
}
