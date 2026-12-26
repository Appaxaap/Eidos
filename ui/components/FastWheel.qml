import QtQuick

// Scrolling for a Flickable or ListView: put it inside one.
// - The mouse wheel: each notch moves `step` pixels with a short glide,
//   notches in a row add up, and a touchpad scrolls one to one.
// - A flick: dragged and let go while moving, the list slides on and slows
//   down evenly, the faster the further, like the notifications thrown away.
//   (Qt's own flick gave no glide here.)
WheelHandler {
    id: wheel
    required property Flickable flickable
    property real step: 180
    property real braking: 0.0022          // pixels a millisecond, lost every millisecond
    target: null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    property real goal: 0
    property NumberAnimation glide: NumberAnimation {
        target: wheel.flickable
        property: "contentY"
        duration: 260
        easing.type: Easing.OutCubic
    }
    // Slows down evenly: OutQuad is exactly that.
    property NumberAnimation coast: NumberAnimation {
        target: wheel.flickable
        property: "contentY"
        easing.type: Easing.OutQuad
    }

    function top() { return flickable.originY - flickable.topMargin }
    function bottom() { return flickable.originY + flickable.contentHeight + flickable.bottomMargin - flickable.height }

    // A touchpad is told by its scroll having a begin and an end, as fingers
    // do. Not by the device: here a wheel mouse calls itself a touchpad and
    // sends a pixel or two a step (with the notch in eighths, 15 at a time).
    onWheel: event => {
        const fingers = event.phase !== Qt.NoScrollPhase
        scrollBy(event.angleDelta.y / 120, fingers ? event.pixelDelta.y : 0)
    }
    // notches: wheel clicks (up is positive); pixels: a touchpad's own distance.
    function scrollBy(notches, pixels) {
        const f = flickable
        coast.stop()
        if (bottom() <= top()) return
        if (pixels !== 0) {                      // a touchpad: follow the fingers
            glide.stop()
            f.contentY = Math.max(top(), Math.min(bottom(), f.contentY - pixels))
            return
        }
        if (!glide.running) goal = f.contentY
        goal = Math.max(top(), Math.min(bottom(), goal - notches * step))
        glide.stop()
        glide.to = goal
        glide.start()
    }

    // ---- the flick ----
    property real speed: 0          // of the content, pixels a millisecond
    property real lastY: 0
    property real lastTime: 0
    // v: the speed at the moment of letting go.
    function throwAt(v) {
        const f = flickable
        if (Math.abs(v) < 0.25 || bottom() <= top()) return
        let distance = v * v / (2 * braking)
        let time = Math.abs(v) / braking
        const room = v > 0 ? bottom() - f.contentY : f.contentY - top()
        if (room <= 1) return
        // Running into an end: it stops there, as soon as it would have got there.
        if (distance > room) {
            time = time * (1 - Math.sqrt(1 - room / distance))
            distance = room
        }
        coast.stop()
        coast.to = f.contentY + Math.sign(v) * distance
        coast.duration = Math.max(120, Math.min(2200, time))
        coast.start()
    }
    property Connections watch: Connections {
        target: wheel.flickable
        function onDraggingChanged() {
            const f = wheel.flickable
            if (f.dragging) {
                wheel.coast.stop(); wheel.glide.stop()
                wheel.speed = 0; wheel.lastY = f.contentY; wheel.lastTime = Date.now()
                return
            }
            // Let go: thrown if it was still moving a moment ago.
            const v = Date.now() - wheel.lastTime < 90 ? wheel.speed : 0
            if (Math.abs(v) < 0.25) return
            if (f.flicking) f.cancelFlick()
            wheel.throwAt(v)
        }
        function onContentYChanged() {
            const f = wheel.flickable
            if (!f.dragging) return
            const now = Date.now()
            const dt = now - wheel.lastTime
            if (dt <= 0) return
            const v = (f.contentY - wheel.lastY) / dt
            wheel.speed = dt > 60 ? v : 0.5 * wheel.speed + 0.5 * v
            wheel.lastY = f.contentY
            wheel.lastTime = now
        }
        function onMovementStarted() { if (wheel.flickable.dragging) wheel.coast.stop() }
    }
}
