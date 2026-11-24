package tests.visual;

import h2d.SpriteBatch;
import h2d.Tile;
import h2d.Bitmap;
import h3d.mat.Texture;
import mt.deepnight.HParticle;
import mh.render.Effects;
import mh.core.FixedClock;

class EffectsSmoke extends hxd.App {
	var normalBatch : SpriteBatch;
	var addBatch : SpriteBatch;
	var normalPool : Array<HParticle>;
	var addPool : Array<HParticle>;
	var fixedClock : FixedClock;
	var autoExitFrames : Int = 90;
	var tickCount : Int = 0;
	var poolRecycleVerified : Bool = false;
	var shadersVerified : Bool = false;

	override function init() {
		super.init();

		engine.backgroundColor = 0xFF181824;

		// 1. Create SpriteBatches with blend modes
		var whiteTile = Tile.fromColor(0xFFFFFF, 16, 16);
		whiteTile.setCenterRatio(0.5, 0.5);

		normalBatch = new SpriteBatch(whiteTile, s2d);
		normalBatch.hasRotationScale = true;
		normalBatch.blendMode = Alpha;

		addBatch = new SpriteBatch(whiteTile, s2d);
		addBatch.hasRotationScale = true;
		addBatch.blendMode = Add;

		// 2. Initialize pools
		normalPool = HParticle.initPool(normalBatch, 32);
		addPool = HParticle.initPool(addBatch, 32);

		if (normalPool.length != 32 || addPool.length != 32) {
			throw "Failed to initialize particle pools of expected size 32";
		}

		// 3. Test allocation and recycling
		var p1 = HParticle.allocFromPool(normalPool, whiteTile, 200, 200);
		p1.dx = 2.0;
		p1.dy = -1.0;
		p1.life = 2.0;
		p1.color = new h3d.Vector(1.0, 0.5, 0.2);

		var p2 = HParticle.allocFromPool(addPool, whiteTile, 300, 200);
		p2.dx = -1.0;
		p2.dy = 1.0;
		p2.life = 3.0;
		p2.fadeIn(1.0, 0.05);

		// Force-kill p1 and verify pool re-allocates it
		p1.kill();
		if (p1.isAlive()) {
			throw "Killed particle should not report isAlive() == true";
		}

		var p3 = HParticle.allocFromPool(normalPool, whiteTile, 250, 250);
		if (p3 != p1) {
			throw "Expected allocFromPool to reuse killed particle p1";
		}
		poolRecycleVerified = true;

		// 4. Test shaders on bitmaps
		var testBmp = new Bitmap(whiteTile, s2d);
		testBmp.x = 100;
		testBmp.y = 100;
		testBmp.scale(4.0);

		var tintShader = Effects.applyTint(testBmp, 0xFF8800, 0.8);
		var satShader = Effects.applySaturation(testBmp, 1.5);

		var maskTex = new Texture(16, 16);
		var maskShader = Effects.applyAlphaMask(testBmp, maskTex);

		if (tintShader == null || satShader == null || maskShader == null) {
			throw "Shader attachment failed";
		}
		shadersVerified = true;

		// 5. FixedClock at 30 Hz
		fixedClock = new FixedClock(30.0, 5);

		Sys.println("EffectsSmoke initialized successfully: pools verified, shaders attached.");
	}

	override function update(dt:Float) {
		super.update(dt);

		var ticks = fixedClock.advance(dt);
		for (_ in 0...ticks) {
			tickCount++;
			// Update active particles
			for (p in normalPool) {
				if (p.isAlive()) p.update(1.0);
			}
			for (p in addPool) {
				if (p.isAlive()) p.update(1.0);
			}
		}

		#if auto_exit
		autoExitFrames--;
		if (autoExitFrames <= 0) {
			if (!poolRecycleVerified || !shadersVerified) {
				Sys.println("FAIL: EffectsSmoke verification incomplete.");
				Sys.exit(1);
			}
			Sys.println('EffectsSmoke auto-exit passed ($tickCount ticks processed).');
			hxd.System.exit();
		}
		#end
	}

	static function main() {
		new EffectsSmoke();
	}
}
