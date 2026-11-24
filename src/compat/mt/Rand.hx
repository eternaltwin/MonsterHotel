package mt;

// Parker-Miller-Carta LCG

/*
	Known issues :
	- don't use negative seeds
	- first random(7) is 0 or 6 for small seeds
	  and some correlated random results can appear for
	  multiples of 7
*/

class Rand {

	var seed : Float;

	public function new( seed : Int ) {
		var s : Float = seed < 0 ? -1.0 * seed : seed;
		this.seed = s + 131.0;
	}

	public inline function clone() : Rand {
		var r = new Rand(0);
		r.seed = seed;
		return r;
	}

	/**
	 * @return an int within the 30 bit int range
	 * int bits are not fully distributed, so it works well with small modulo
	 */
	public inline function random( n : Int ) : Int {
		return if( n == 0 ) int() * 0 else int() % n;
	}
	
	public inline function range(min:Float, max:Float, ?randSign=false) : Float { // tirage inclusif [min, max]
		return ( min + rand() * (max-min) ) * (randSign ? random(2)*2-1 : 1);
	}
	
	public inline function irange(min:Int, max:Int, ?randSign=false) : Int { // tirage inclusif [min, max]
		return ( min + random(max-min+1) ) * (randSign ? random(2)*2-1 : 1);
	}

	public function getSeed() : Int {
		return Std.int(seed) - 131;
	}

	/**
	 * @return a [0-1] float with a precision of 1/10007
	 * @see random() for int retrieval
	 */
	public inline function rand() : Float {
		// we can't use a divider > 16807 or else two consecutive seeds
		// might generate a similar float
		return (int() % 10007) / 10007.0;
	}
	
	public inline function sign() : Int {
		return random(2)*2-1;
	}

	public inline function addSeed( d : Int ) : Void {
		#if neko
		seed = untyped __dollar__int((seed + d) % 2147483647.0) & 0x3FFFFFFF;
		#else
		seed = Std.int((seed + d) % 2147483647.0) & 0x3FFFFFFF;
		#end
		if( seed == 0 ) seed = d + 1;
	}

	public function initSeed( n : Int, ?k = 5 ) : Void {
		// we are using a double hashing function
		// that we loop K times. It seems to provide
		// good-enough randomness. In case it doesn't,
		// we can use an higher K
		for( i in 0...k ) {
			n ^= (n << 7) & 0x2b5b2500;
			n ^= (n << 15) & 0x1b8b0000;
			n ^= n >>> 16;
			n &= 0x3FFFFFFF;
			var h = 5381;
			h = (h << 5) + h + (n & 0xFF);
			h = (h << 5) + h + ((n >> 8) & 0xFF);
			h = (h << 5) + h + ((n >> 16) & 0xFF);
			h = (h << 5) + h + (n >> 24);
			n = h & 0x3FFFFFFF;
		}
		seed = (n & 0x1FFFFFFF) + 131;
	}

	/**
	 * int bits are not fully distributed, so it works well with small modulo
	 * @return an int
	 */ 
	inline function int() : Int {
		#if neko
		return untyped __dollar__int( seed = (seed * 16807.0) % 2147483647.0 ) & 0x3FFFFFFF;
		#else
		return Std.int(seed = (seed * 16807.0) % 2147483647.0) & 0x3FFFFFFF;
		#end
	}

}
