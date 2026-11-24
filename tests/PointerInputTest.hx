package tests;

import mh.platform.Metrics;
import mh.input.PointerInput;
import mh.input.Pointer;

class PointerInputTest {
    static function main() {
        Sys.println("Running PointerInputTest...");

        testMetrics();
        testClickVsDrag();
        testSecondPointerCancelsDragAndStartsPinch();
        testCoordinateTransformations();
        testCancelDoesNotValidateCommandOnRelease();
        testLongPress();
        testWheel();

        Sys.println("All PointerInputTest assertions passed successfully!");
    }

    static function assert(cond:Bool, msg:String) {
        if (!cond) {
            throw 'Assertion failed: $msg';
        }
    }

    static function testMetrics() {
        Sys.println(" - Testing Metrics defaults and overrides...");
        Metrics.reset();

        assert(Metrics.w() == 1024, 'Default width is 1024, got ${Metrics.w()}');
        assert(Metrics.h() == 768, 'Default height is 768, got ${Metrics.h()}');
        assert(Metrics.isLandscape(), "Default is landscape");
        assert(!Metrics.isPortrait(), "Default is not portrait");

        Metrics.setCustom(720, 1280, 160.0);
        assert(Metrics.w() == 720, 'Custom width is 720, got ${Metrics.w()}');
        assert(Metrics.h() == 1280, 'Custom height is 1280, got ${Metrics.h()}');
        assert(Metrics.isPortrait(), "720x1280 is portrait");
        assert(Metrics.ratio() == 720 / 1280, "Ratio matches");
        assert(Metrics.dpi() == 160.0, "DPI matches");

        // Centimeter conversions
        var cm = Metrics.px2cm(160);
        assert(Math.abs(cm - 2.54) < 0.001, '160 px at 160 DPI should be 2.54 cm, got $cm');
        var px = Metrics.cm2px(2.54);
        assert(Math.abs(px - 160.0) < 0.001, '2.54 cm at 160 DPI should be 160 px, got $px');

        Metrics.reset();
    }

    static function testClickVsDrag() {
        Sys.println(" - Testing single click vs drag (threshold)...");
        var input = new PointerInput();
        input.dragThreshold = 5.0;

        var clickCount = 0;
        var dragStartCount = 0;
        var dragEndCount = 0;
        var lastDragDeltaX = 0.0;
        var lastDragDeltaY = 0.0;

        input.onClick = function(p) { clickCount++; };
        input.onDragStart = function(p) { dragStartCount++; };
        input.onDrag = function(p, dx, dy) {
            lastDragDeltaX += dx;
            lastDragDeltaY += dy;
        };
        input.onDragEnd = function(p) { dragEndCount++; };

        // 1. Move within threshold: should be a CLICK, NOT a drag
        input.simulateDown(0, 100, 100);
        input.simulateMove(0, 102, 102); // dist = sqrt(4+4) = 2.83 < 5.0
        input.simulateUp(0, 102, 102);

        assert(clickCount == 1, 'Click triggered once, got $clickCount');
        assert(dragStartCount == 0, "DragStart was not triggered");
        assert(dragEndCount == 0, "DragEnd was not triggered");

        // 2. Move beyond threshold: should be a DRAG, NOT a click
        clickCount = 0;
        dragStartCount = 0;
        dragEndCount = 0;
        lastDragDeltaX = 0.0;
        lastDragDeltaY = 0.0;

        input.simulateDown(0, 100, 100);
        input.simulateMove(0, 110, 100); // moved +10px on X (>= 5.0)
        assert(dragStartCount == 1, "DragStart triggered after exceeding threshold");
        assert(input.isDragging(), "isDragging is true");

        input.simulateMove(0, 130, 105); // moved +20 on X, +5 on Y
        input.simulateUp(0, 130, 105);

        assert(clickCount == 0, "Click was NOT triggered for drag gesture");
        assert(dragEndCount == 1, "DragEnd triggered once on release");
        assert(!input.isDragging(), "isDragging is false after release");
        assert(Math.abs(lastDragDeltaX - 30.0) < 0.001, 'Total drag delta X is 30, got $lastDragDeltaX');
        assert(Math.abs(lastDragDeltaY - 5.0) < 0.001, 'Total drag delta Y is 5, got $lastDragDeltaY');
    }

    static function testSecondPointerCancelsDragAndStartsPinch() {
        Sys.println(" - Testing second pointer canceling drag and initiating pinch...");
        var input = new PointerInput();
        input.dragThreshold = 5.0;

        var clickCount = 0;
        var dragStartCount = 0;
        var dragCancelCount = 0;
        var dragEndCount = 0;
        var pinchStartCount = 0;
        var pinchEndCount = 0;
        var lastPinchRatio = 1.0;
        var lastPinchDeltaRatio = 1.0;

        input.onClick = function(p) { clickCount++; };
        input.onDragStart = function(p) { dragStartCount++; };
        input.onDragCancel = function(p) { dragCancelCount++; };
        input.onDragEnd = function(p) { dragEndCount++; };
        input.onPinchStart = function(cx, cy, dist) { pinchStartCount++; };
        input.onPinch = function(cx, cy, ratio, deltaRatio) {
            lastPinchRatio = ratio;
            lastPinchDeltaRatio = deltaRatio;
        };
        input.onPinchEnd = function() { pinchEndCount++; };

        // Pointer 0 starts dragging
        input.simulateDown(0, 100, 200);
        input.simulateMove(0, 120, 200); // drag starts
        assert(dragStartCount == 1, "Pointer 0 started drag");
        assert(input.isDragging(), "isDragging is true");

        // Pointer 1 arrives -> MUST cancel pointer 0's drag and start pinch
        input.simulateDown(1, 320, 200); // 200px apart on X
        assert(dragCancelCount == 1, "Pointer 0 drag was canceled on 2nd pointer arrival");
        assert(!input.isDragging(), "isDragging is false");
        assert(input.isPinching(), "isPinching is true");
        assert(pinchStartCount == 1, "PinchStart was triggered");

        // Move pointers apart: increase distance from 200 to 300
        input.simulateMove(1, 420, 200);
        assert(Math.abs(lastPinchRatio - 1.5) < 0.001, 'Pinch ratio is 1.5 (300/200), got $lastPinchRatio');
        assert(Math.abs(lastPinchDeltaRatio - 1.5) < 0.001, 'Delta ratio is 1.5, got $lastPinchDeltaRatio');

        // Release pointer 1 -> pinch ends
        input.simulateUp(1, 420, 200);
        assert(!input.isPinching(), "isPinching is false after pointer 1 up");
        assert(pinchEndCount == 1, "PinchEnd was triggered");

        // Release pointer 0 -> should NOT trigger click or dragEnd!
        input.simulateUp(0, 120, 200);
        assert(clickCount == 0, "Releasing pointer 0 after pinch did NOT trigger click");
        assert(dragEndCount == 0, "Releasing pointer 0 after pinch did NOT trigger dragEnd");
    }

    static function testCoordinateTransformations() {
        Sys.println(" - Testing coordinate transformations (window <-> UI <-> world <-> room)...");
        var input = new PointerInput();

        var camX = 1000.0;
        var camY = 500.0;
        var vWidth = 800.0;
        var vHeight = 600.0;
        var scale = 2.0;
        var uScale = 1.5;

        input.setViewport(camX, camY, vWidth, vHeight, scale, uScale);

        // 1. Window <-> UI
        var ui = input.windowToUi(300, 450);
        assert(Math.abs(ui.x - 200.0) < 0.001, 'windowToUi X: expected 200, got ${ui.x}');
        assert(Math.abs(ui.y - 300.0) < 0.001, 'windowToUi Y: expected 300, got ${ui.y}');

        var win = input.uiToWindow(200, 300);
        assert(Math.abs(win.x - 300.0) < 0.001, 'uiToWindow X: expected 300, got ${win.x}');
        assert(Math.abs(win.y - 450.0) < 0.001, 'uiToWindow Y: expected 450, got ${win.y}');

        // 2. Window <-> World
        // Screen center in window coordinates:
        var centerWinX = (vWidth * 0.5) * scale; // 400 * 2 = 800
        var centerWinY = (vHeight * 0.5) * scale; // 300 * 2 = 600

        var worldCenter = input.windowToWorld(centerWinX, centerWinY);
        assert(Math.abs(worldCenter.x - camX) < 0.001, 'Center of window converts to cameraX ($camX), got ${worldCenter.x}');
        assert(Math.abs(worldCenter.y - camY) < 0.001, 'Center of window converts to cameraY ($camY), got ${worldCenter.y}');

        // Round-trip world to window
        var backToWin = input.worldToWindow(camX, camY);
        assert(Math.abs(backToWin.x - centerWinX) < 0.001, 'worldToWindow round-trip X: expected $centerWinX, got ${backToWin.x}');
        assert(Math.abs(backToWin.y - centerWinY) < 0.001, 'worldToWindow round-trip Y: expected $centerWinY, got ${backToWin.y}');

        // 3. World to Room Grid
        // Room width = 512, Room height = 256
        // worldX = 1000, worldY = -200
        var room = input.worldToRoom(1000, -200);
        assert(room.rx == 1, 'Room RX is 1 (floor(1000/512)), got ${room.rx}');
        assert(room.ry == 0, 'Room RY is 0 (-floor(-200/256 + 1)), got ${room.ry}');

        // First floor above ground: worldX = 0, worldY = -300
        var room1 = input.worldToRoom(0, -300);
        assert(room1.rx == 0, 'Room1 RX is 0, got ${room1.rx}');
        assert(room1.ry == 1, 'Room1 RY is 1, got ${room1.ry}');
    }

    static function testCancelDoesNotValidateCommandOnRelease() {
        Sys.println(" - Testing cancel doesn't validate command on release...");
        var input = new PointerInput();

        var clicked = false;
        var dragged = false;
        var canceled = false;

        input.onClick = function(p) { clicked = true; };
        input.onDragEnd = function(p) { dragged = true; };
        input.onDragCancel = function(p) { canceled = true; };

        // Test cancel on potential click
        input.simulateDown(0, 100, 100);
        input.simulateCancel();
        input.simulateUp(0, 100, 100);

        assert(!clicked, "Click was NOT fired after cancel");
        assert(!dragged, "Drag was NOT fired after cancel");

        // Test cancel during active drag
        input.simulateDown(0, 100, 100);
        input.simulateMove(0, 150, 100);
        input.simulateCancel();
        assert(canceled, "onDragCancel was fired");
        input.simulateUp(0, 150, 100);

        assert(!clicked, "Click was NOT fired on release after drag cancel");
        assert(!dragged, "DragEnd was NOT fired on release after drag cancel");
    }

    static function testLongPress() {
        Sys.println(" - Testing long press...");
        var input = new PointerInput();
        input.longPressDuration = 0.5;

        var longPressed = false;
        var clicked = false;

        input.onLongPress = function(p) { longPressed = true; };
        input.onClick = function(p) { clicked = true; };

        input.simulateDown(0, 100, 100);
        input.update(0.2);
        assert(!longPressed, "Long press not fired before duration");

        input.update(0.35); // total 0.55 >= 0.5
        assert(longPressed, "Long press fired after duration reached");

        input.simulateUp(0, 100, 100);
        assert(!clicked, "Click was NOT fired on release after long press");
    }

    static function testWheel() {
        Sys.println(" - Testing mouse wheel...");
        var input = new PointerInput();
        var wheelDelta = 0.0;
        var wheelX = 0.0;
        var wheelY = 0.0;

        input.onWheel = function(d, x, y) {
            wheelDelta = d;
            wheelX = x;
            wheelY = y;
        };

        input.simulateWheel(-1.5, 250, 350);
        assert(wheelDelta == -1.5, 'Wheel delta matches (-1.5), got $wheelDelta');
        assert(wheelX == 250 && wheelY == 350, "Wheel coordinates match");
    }
}
