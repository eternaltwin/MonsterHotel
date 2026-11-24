package mh.input;

import mh.input.Pointer;

/**
 * Clean, testable pointer and gesture tracker.
 * Unifies mouse and touch inputs, provides coordinate conversions (window -> UI -> world -> room),
 * isolates gestures (single pointer click/drag vs multi-touch pinch), and manages cancel states.
 */
class PointerInput {
    public var dragThreshold:Float = 5.0;
    public var longPressDuration:Float = 0.5;

    // Viewport & transformation parameters
    public var cameraX:Float = 0.0;
    public var cameraY:Float = 0.0;
    public var viewWidth:Float = 1024.0;
    public var viewHeight:Float = 768.0;
    public var totalScale:Float = 1.0;
    public var uiScale:Float = 1.0;
    public var roomWidth:Float = 512.0;
    public var roomHeight:Float = 256.0;

    // Callbacks
    public var onClick:Pointer->Void;
    public var onDragStart:Pointer->Void;
    public var onDrag:Pointer->Float->Float->Void; // pointer, dx, dy
    public var onDragEnd:Pointer->Void;
    public var onDragCancel:Pointer->Void;
    public var onLongPress:Pointer->Void;
    public var onPinchStart:Float->Float->Float->Void; // centerX, centerY, initialDistance
    public var onPinch:Float->Float->Float->Float->Void; // centerX, centerY, ratio, deltaRatio
    public var onPinchEnd:Void->Void;
    public var onWheel:Float->Float->Float->Void; // delta, x, y

    // State tracking
    var pointers:Map<Int, Pointer>;
    var activeDownList:Array<Pointer>;
    var pinching:Bool = false;
    var draggingPointer:Null<Pointer> = null;
    var initialPinchDist:Float = 0.0;
    var lastPinchDist:Float = 0.0;

    #if heaps
    var attachedWindow:Null<hxd.Window> = null;
    var eventHandler:Null<hxd.Event->Void> = null;
    #end

    public function new() {
        pointers = new Map();
        activeDownList = [];
    }

    /**
     * Updates viewport transformation parameters used for coordinate conversions.
     */
    public function setViewport(camX:Float, camY:Float, vWidth:Float, vHeight:Float, scale:Float, ?uScale:Float = 1.0):Void {
        this.cameraX = camX;
        this.cameraY = camY;
        this.viewWidth = vWidth;
        this.viewHeight = vHeight;
        this.totalScale = scale > 0 ? scale : 1.0;
        this.uiScale = uScale > 0 ? uScale : 1.0;
    }

    /**
     * Converts window coordinates to UI space.
     */
    public inline function windowToUi(wx:Float, wy:Float):{ x:Float, y:Float } {
        return {
            x: wx / uiScale,
            y: wy / uiScale
        };
    }

    /**
     * Converts UI coordinates to window space.
     */
    public inline function uiToWindow(ux:Float, uy:Float):{ x:Float, y:Float } {
        return {
            x: ux * uiScale,
            y: uy * uiScale
        };
    }

    /**
     * Converts window coordinates to world (scene) space.
     * Takes camera center, viewport size, and totalScale into account.
     */
    public function windowToWorld(wx:Float, wy:Float):{ x:Float, y:Float } {
        var scrollerX = -cameraX + (viewWidth * 0.5);
        var scrollerY = -cameraY + (viewHeight * 0.5);
        return {
            x: (wx / totalScale) - scrollerX,
            y: (wy / totalScale) - scrollerY
        };
    }

    /**
     * Converts world (scene) coordinates to window space.
     */
    public function worldToWindow(worldX:Float, worldY:Float):{ x:Float, y:Float } {
        var scrollerX = -cameraX + (viewWidth * 0.5);
        var scrollerY = -cameraY + (viewHeight * 0.5);
        return {
            x: (worldX + scrollerX) * totalScale,
            y: (worldY + scrollerY) * totalScale
        };
    }

    /**
     * Converts world coordinates to hotel room grid coordinates.
     * roomX: horizontal cell index.
     * roomY: vertical cell index (y increases upward: room 0 is ground floor, positive goes up).
     */
    public inline function worldToRoom(worldX:Float, worldY:Float):{ rx:Int, ry:Int } {
        var rx = Math.floor(worldX / roomWidth);
        var ry = -Math.floor((worldY / roomHeight) + 1.0);
        return { rx: rx, ry: ry };
    }

    /**
     * Directly converts window coordinates to hotel room grid coordinates.
     */
    public function windowToRoom(wx:Float, wy:Float):{ rx:Int, ry:Int } {
        var w = windowToWorld(wx, wy);
        return worldToRoom(w.x, w.y);
    }

    /**
     * Returns an existing or newly initialized pointer by ID.
     */
    public function getOrCreatePointer(id:Int):Pointer {
        var p = pointers.get(id);
        if (p == null) {
            p = new Pointer(id);
            pointers.set(id, p);
        }
        return p;
    }

    public function getPointer(id:Int):Null<Pointer> {
        return pointers.get(id);
    }

    public inline function isPinching():Bool {
        return pinching;
    }

    public inline function isDragging():Bool {
        return draggingPointer != null;
    }

    public inline function getActivePointerCount():Int {
        return activeDownList.length;
    }

    // =========================================================================
    // Pointer Events and Gesture Handling
    // =========================================================================

    public function simulateDown(id:Int, x:Float, y:Float, ?button:Int = 0, ?time:Float = 0.0):Void {
        var p = getOrCreatePointer(id);
        p.x = x;
        p.y = y;
        p.startX = x;
        p.startY = y;
        p.isDown = true;
        p.active = true;
        p.isDrag = false;
        p.isCanceled = false;
        p.isLongPressed = false;
        p.holdTime = 0.0;
        p.button = button;

        if (!activeDownList.contains(p)) {
            activeDownList.push(p);
        }

        // Gesture Isolation:
        // If a second pointer arrives while a single-pointer drag/click was active,
        // cancel the single pointer action and transition to pinch.
        if (activeDownList.length >= 2) {
            if (draggingPointer != null) {
                var prevDrag = draggingPointer;
                draggingPointer = null;
                prevDrag.isDrag = false;
                prevDrag.isCanceled = true;
                if (onDragCancel != null) {
                    onDragCancel(prevDrag);
                }
            }

            // Mark all existing pointers as canceled for click/tap
            for (ptr in activeDownList) {
                ptr.isCanceled = true;
            }

            // Initiate pinch
            pinching = true;
            var p1 = activeDownList[0];
            var p2 = activeDownList[1];
            var cx = (p1.x + p2.x) * 0.5;
            var cy = (p1.y + p2.y) * 0.5;
            var dist = distanceBetween(p1, p2);
            initialPinchDist = dist;
            lastPinchDist = dist;

            if (onPinchStart != null) {
                onPinchStart(cx, cy, dist);
            }
        }
    }

    public function simulateMove(id:Int, x:Float, y:Float, ?time:Float = 0.0):Void {
        var p = getOrCreatePointer(id);
        var oldX = p.x;
        var oldY = p.y;
        p.x = x;
        p.y = y;

        if (!p.isDown) {
            return;
        }

        if (pinching && activeDownList.length >= 2) {
            var p1 = activeDownList[0];
            var p2 = activeDownList[1];
            var cx = (p1.x + p2.x) * 0.5;
            var cy = (p1.y + p2.y) * 0.5;
            var dist = distanceBetween(p1, p2);
            var ratio = initialPinchDist > 0 ? (dist / initialPinchDist) : 1.0;
            var deltaRatio = lastPinchDist > 0 ? (dist / lastPinchDist) : 1.0;
            lastPinchDist = dist;

            if (onPinch != null) {
                onPinch(cx, cy, ratio, deltaRatio);
            }
            return;
        }

        if (p.isCanceled) {
            return;
        }

        // Single-pointer drag check
        if (!pinching && activeDownList.length == 1) {
            if (!p.isDrag) {
                if (p.distanceFromStart() >= dragThreshold) {
                    p.isDrag = true;
                    draggingPointer = p;
                    if (onDragStart != null) {
                        onDragStart(p);
                    }
                }
            }

            if (p.isDrag) {
                var dx = x - oldX;
                var dy = y - oldY;
                if (onDrag != null) {
                    onDrag(p, dx, dy);
                }
            }
        }
    }

    public function simulateUp(id:Int, x:Float, y:Float, ?button:Int = 0, ?time:Float = 0.0):Void {
        var p = getOrCreatePointer(id);
        p.x = x;
        p.y = y;
        p.isDown = false;

        activeDownList.remove(p);

        if (pinching) {
            if (activeDownList.length < 2) {
                pinching = false;
                if (onPinchEnd != null) {
                    onPinchEnd();
                }
            }
            // In pinch mode, releasing never triggers click or drag
            p.active = false;
            return;
        }

        if (p.isCanceled) {
            p.active = false;
            return;
        }

        if (p.isDrag) {
            p.isDrag = false;
            if (draggingPointer == p) {
                draggingPointer = null;
            }
            if (onDragEnd != null) {
                onDragEnd(p);
            }
        } else if (!p.isLongPressed) {
            // Valid single click / tap
            if (onClick != null) {
                onClick(p);
            }
        }

        p.active = false;
    }

    public function simulateCancel(?id:Int = -1):Void {
        if (id >= 0) {
            var p = pointers.get(id);
            if (p != null) {
                p.isCanceled = true;
                p.isDown = false;
                activeDownList.remove(p);
                if (draggingPointer == p) {
                    draggingPointer = null;
                    if (onDragCancel != null) onDragCancel(p);
                }
            }
        } else {
            // Cancel all
            cancelAll();
        }

        if (pinching && activeDownList.length < 2) {
            pinching = false;
            if (onPinchEnd != null) {
                onPinchEnd();
            }
        }
    }

    public function cancelAll():Void {
        if (draggingPointer != null) {
            var dp = draggingPointer;
            draggingPointer = null;
            dp.isDrag = false;
            if (onDragCancel != null) {
                onDragCancel(dp);
            }
        }

        for (p in activeDownList) {
            p.isCanceled = true;
            p.isDown = false;
        }
        activeDownList = [];

        if (pinching) {
            pinching = false;
            if (onPinchEnd != null) {
                onPinchEnd();
            }
        }
    }

    public function simulateWheel(delta:Float, ?x:Float = 0.0, ?y:Float = 0.0):Void {
        if (onWheel != null) {
            onWheel(delta, x, y);
        }
    }

    /**
     * Updates long-press timers for active down pointers.
     */
    public function update(dt:Float):Void {
        if (pinching || activeDownList.length != 1) {
            return;
        }

        var p = activeDownList[0];
        if (p.isDown && !p.isDrag && !p.isCanceled && !p.isLongPressed) {
            p.holdTime += dt;
            if (p.holdTime >= longPressDuration) {
                p.isLongPressed = true;
                if (onLongPress != null) {
                    onLongPress(p);
                }
            }
        }
    }

    inline function distanceBetween(p1:Pointer, p2:Pointer):Float {
        var dx = p1.x - p2.x;
        var dy = p1.y - p2.y;
        return Math.sqrt(dx * dx + dy * dy);
    }

    // =========================================================================
    // HashLink / Heaps Event Adapter (#if heaps)
    // =========================================================================

    #if heaps
    public function attachToWindow(?win:hxd.Window):Void {
        detachFromWindow();
        if (win == null) {
            win = hxd.Window.getInstance();
        }
        if (win == null) return;

        attachedWindow = win;
        eventHandler = function(e:hxd.Event) {
            handleHxdEvent(e);
        };
        win.addEventTarget(eventHandler);
    }

    public function detachFromWindow():Void {
        if (attachedWindow != null && eventHandler != null) attachedWindow.removeEventTarget(eventHandler);
        attachedWindow = null;
        eventHandler = null;
    }

    function handleHxdEvent(e:hxd.Event):Void {
        var tid = e.touchId;
        switch (e.kind) {
            case EPush:
                simulateDown(tid, e.relX, e.relY, e.button);
            case EMove:
                simulateMove(tid, e.relX, e.relY);
            case ERelease, EReleaseOutside:
                simulateUp(tid, e.relX, e.relY, e.button);
            case EWheel:
                simulateWheel(e.wheelDelta, e.relX, e.relY);
            case EFocusLost:
                cancelAll();
            default:
        }
    }
    #end
}
