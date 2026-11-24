package tests;

import mt.deepnight.Color;
import mt.deepnight.Lib;

class PureHelpersTest {
    static function main() {
        testColorConversions();
        testColorMix();
        testShuffle();
        testDateHelpers();
        trace("PureHelpersTest passed successfully!");
    }

    static function testColorConversions() {
        var rgb = Color.intToRgb(0xFF8000);
        if (rgb.r != 255 || rgb.g != 128 || rgb.b != 0) {
            throw "Failed intToRgb: " + rgb;
        }

        var colInt = Color.rgbToInt(rgb);
        if (colInt != 0xFF8000) {
            throw "Failed rgbToInt: expected 0xFF8000, got " + colInt;
        }

        var hex = Color.intToHex(0x123456);
        if (hex != "#123456") {
            throw "Failed intToHex: expected #123456, got " + hex;
        }

        var fromHex = Color.hexToRgb("#FF8000");
        if (fromHex.r != 255 || fromHex.g != 128 || fromHex.b != 0) {
            throw "Failed hexToRgb: " + fromHex;
        }
    }

    static function testColorMix() {
        // Test mix with integers
        var mixed = Color.mix(0x000000, 0xFFFFFF, 0.5);
        // Expect close to 0x7F7F7F / 0x808080
        var rgb = Color.intToRgb(mixed);
        if (rgb.r < 126 || rgb.r > 128 || rgb.g < 126 || rgb.g > 128 || rgb.b < 126 || rgb.b > 128) {
            throw "Failed Color.mix int: " + mixed;
        }
    }

    static function testShuffle() {
        var arr = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
        // Deterministic pseudo-random generator
        var step = 0;
        var fakeRand = function(max:Int):Int {
            step++;
            return (step * 7) % max;
        };

        var shuffled = Lib.shuffle(arr, fakeRand);
        if (shuffled.length != 10) {
            throw "Failed shuffle: length changed";
        }
        // Verify all elements are still present
        for (i in 1...11) {
            if (shuffled.indexOf(i) == -1) {
                throw "Failed shuffle: missing element " + i;
            }
        }
    }

    static function testDateHelpers() {
        var str = Lib.leadingZeros(7, 3);
        if (str != "007") {
            throw "Failed leadingZeros: expected 007, got " + str;
        }
    }
}
