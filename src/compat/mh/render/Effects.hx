package mh.render;

#if heaps

import h2d.Drawable;
import h3d.mat.Texture;

/**
 * Alpha mask shader applying a mask texture's red channel as opacity multiplier.
 */
class AlphaMaskShader extends hxsl.Shader {
	static var SRC = {
		@param var mask : Sampler2D;
		@param var maskScale : Vec2;
		@param var maskOffset : Vec2;
		var pixelColor : Vec4;
		var calculatedUV : Vec2;

		function fragment() {
			var muv = calculatedUV * maskScale + maskOffset;
			var m = mask.get(muv);
			pixelColor.a *= m.r;
		}
	};

	public function new(maskTex:Texture) {
		super();
		this.mask = maskTex;
		this.maskScale = new h3d.Vector(1, 1);
		this.maskOffset = new h3d.Vector(0, 0);
	}
}

/**
 * Tint shader blending an RGB color onto a drawable.
 */
class TintShader extends hxsl.Shader {
	static var SRC = {
		@param var tintColor : Vec3;
		@param var tintAmount : Float;
		var pixelColor : Vec4;

		function fragment() {
			pixelColor.rgb = mix(pixelColor.rgb, tintColor, tintAmount);
		}
	};

	public function new(rgbColor:Int, amount:Float = 1.0) {
		super();
		var r = ((rgbColor >> 16) & 0xFF) / 255.0;
		var g = ((rgbColor >> 8) & 0xFF) / 255.0;
		var b = (rgbColor & 0xFF) / 255.0;
		this.tintColor = new h3d.Vector(r, g, b);
		this.tintAmount = amount;
	}
}

/**
 * Saturation adjustment shader.
 */
class SaturationShader extends hxsl.Shader {
	static var SRC = {
		@param var saturation : Float;
		var pixelColor : Vec4;

		function fragment() {
			var gray = dot(pixelColor.rgb, vec3(0.299, 0.587, 0.114));
			pixelColor.rgb = mix(vec3(gray), pixelColor.rgb, saturation);
		}
	};

	public function new(sat:Float = 1.0) {
		super();
		this.saturation = sat;
	}
}

/**
 * Visual effects helpers for shaders and color manipulation.
 */
class Effects {
	public static function applyAlphaMask(target:Drawable, maskTex:Texture):AlphaMaskShader {
		var s = new AlphaMaskShader(maskTex);
		target.addShader(s);
		return s;
	}

	public static function applyTint(target:Drawable, rgbColor:Int, amount:Float = 1.0):TintShader {
		var s = new TintShader(rgbColor, amount);
		target.addShader(s);
		return s;
	}

	public static function applySaturation(target:Drawable, sat:Float):SaturationShader {
		var s = new SaturationShader(sat);
		target.addShader(s);
		return s;
	}
}

#else

// Headless fallback
class Effects {
	public static function applyAlphaMask(target:Dynamic, maskTex:Dynamic):Dynamic return null;
	public static function applyTint(target:Dynamic, rgbColor:Int, amount:Float = 1.0):Dynamic return null;
	public static function applySaturation(target:Dynamic, sat:Float):Dynamic return null;
}

#end
