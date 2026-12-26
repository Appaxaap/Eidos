import QtQuick
import QtQuick.Effects
import "../../ui"

// The electricity that runs along the equalizer when a preset is chosen.
// Adapted from the equalizer of novae (https://github.com/novae-dots/plugins),
// GPL-3.0, like Eidos.
Canvas {
    id: root
    property var points: []              // the knobs' middles, left to right
    property real railTop: 0
    property real railBottom: height
    property color accent: "white"
    property color core: "white"
    readonly property real sweep: 550    // ms to reach the last knob
    readonly property real duration: 1100
    property real elapsed: 0
    readonly property real fade: Math.pow(1 - Math.max(0, elapsed - sweep - 50) / (duration - sweep - 50), 2)
    // How many knobs it has reached.
    readonly property real reach: points.length * Math.sin(Math.min(1, elapsed / sweep) * Math.PI / 2)
    visible: run.running

    function play() { if (!Motion.reduced && points.length > 1) run.restart() }
    // A knob jumps a little as it is struck.
    function strikeAt(index: int): real {
        const distance = reach - index
        return run.running && distance > 0 && distance < 1 ? Math.sin(distance * Math.PI) * fade : 0
    }
    NumberAnimation { id: run; target: root; property: "elapsed"; from: 0; to: root.duration; duration: root.duration }
    onElapsedChanged: requestPaint()

    layer.enabled: visible
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: root.accent
        shadowBlur: 0.9
        shadowOpacity: 0.7
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
    }

    onPaint: region => {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (!run.running) return
        const p = points
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        // A ring of light spreads from each rail as it is reached.
        for (let i = 0; i < p.length; i++) {
            if (i + 0.4 > reach) break
            const arrival = Math.asin(Math.min(1, (i + 0.4) / p.length)) / (Math.PI / 2) * sweep
            const glow = Math.pow(2, -9 * Math.max(0, Math.min(1, (elapsed - arrival) / 1000))) * fade
            const r = 6 + 12 * (1 - glow)
            ctx.beginPath()
            ctx.arc(p[i].x, railTop, r, Math.PI, 2 * Math.PI)
            ctx.arc(p[i].x, railBottom, r, 0, Math.PI)
            ctx.closePath()
            ctx.strokeStyle = accent
            ctx.globalAlpha = 0.13 * glow; ctx.lineWidth = 12 + 4 * glow; ctx.stroke()
            ctx.globalAlpha = 0.14 * glow; ctx.lineWidth = 4 + 3 * glow; ctx.stroke()
        }
        const tip = Math.min(reach, p.length - 1)
        if (tip <= 0) return
        const phase = elapsed * 0.014
        // Three jagged strands, widest and faintest first.
        const strands = [[15, 0.32, accent, 15], [7.5, 0.58, Qt.lighter(accent, 1.18), 10], [3.5, 0.8, Qt.lighter(accent, 1.3), 5]]
        for (let s = 0; s < strands.length; s++) {
            const [thick, alpha, colour, swing] = strands[s]
            ctx.beginPath()
            ctx.moveTo(p[0].x, p[0].y)
            for (let i = 0; i < tip; i++) {
                const a = p[i], b = p[i + 1], end = Math.min(1, tip - i)
                for (let step = 1; step <= 8; step++) {
                    const t = Math.min(end, step / 8), angle = phase + i * 1.9 + s * 1.7
                    const bend = Math.sin(Math.PI * t) * swing * fade
                    ctx.lineTo(a.x + (b.x - a.x) * t + bend * 0.42 * Math.cos(angle * 0.73 + step * 2.4),
                        a.y + (b.y - a.y) * t + bend * (Math.sin(angle + step * 2.8) + 0.48 * Math.cos(angle * 0.63 - step * 1.6)))
                    if (t === end) break
                }
            }
            ctx.strokeStyle = colour; ctx.lineWidth = thick; ctx.globalAlpha = alpha * fade
            ctx.stroke()
        }
        // The bright line from knob to knob, over the glow.
        const last = Math.ceil(tip), part = tip - (last - 1), a = p[last - 1], b = p[last]
        ctx.beginPath()
        ctx.moveTo(p[0].x, p[0].y)
        for (let i = 1; i < last; i++) ctx.lineTo(p[i].x, p[i].y)
        ctx.lineTo(a.x + (b.x - a.x) * part, a.y + (b.y - a.y) * part)
        ctx.strokeStyle = core; ctx.lineWidth = 3.5; ctx.globalAlpha = fade
        ctx.stroke()
        ctx.globalAlpha = 1
    }
}
