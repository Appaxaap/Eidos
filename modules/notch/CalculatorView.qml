pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"

// A calculator that drops out of the notch. Click the keys or type: digits,
// + - * / x ^ ( ) . %, Enter or = for the answer, Backspace, Escape clears.
// The answer shows as you type; clicking it copies it.
Column {
    id: root
    signal dismissed()
    spacing: theme.spacing.md
    // A height to fill (0: its own size). The keys grow to take up the room.
    property real fill: 0
    readonly property real keyHeight: fill > 0 ? Math.max(52, (fill - 112 - spacing - theme.spacing.sm * 4) / 5) : 52
    Theme { id: theme; host: root }
    focus: true

    property string expr: ""
    property string last: ""        // the sum just worked out, shown small above the answer
    property bool done: false       // = was pressed: a digit starts afresh, an operator carries on
    property bool copied: false
    readonly property var preview: evaluate(expr)

    function reset() { forceActiveFocus() }

    // ---- working it out ---------------------------------------------------
    // A small parser, not eval: only numbers and these signs mean anything.
    // sum := term (+|- term)*   term := power (*|/ power)*
    // power := unary (^ power)?  unary := - unary | postfix   postfix := atom %*
    function evaluate(text) {
        const src = String(text).replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/\s+/g, "")
        if (src === "") return { ok: false, value: 0 }
        let i = 0
        const peek = () => src[i]
        function atom() {
            if (peek() === "(") {
                i++
                const v = sum()
                if (peek() === ")") i++   // an unclosed bracket closes at the end
                return v
            }
            const m = /^(\d+\.?\d*|\.\d+)/.exec(src.slice(i))
            if (!m) throw new Error("number expected")
            i += m[0].length
            return parseFloat(m[0])
        }
        function postfix() {
            let v = atom()
            while (peek() === "%") { i++; v = v / 100 }
            return v
        }
        function unary() {
            if (peek() === "-") { i++; return -unary() }
            if (peek() === "+") { i++; return unary() }
            return postfix()
        }
        function power() {
            const base = unary()
            if (peek() === "^") { i++; return Math.pow(base, power()) }
            return base
        }
        function term() {
            let v = power()
            while (peek() === "*" || peek() === "/") {
                const op = src[i++]
                const r = power()
                v = op === "*" ? v * r : v / r
            }
            return v
        }
        function sum() {
            let v = term()
            while (peek() === "+" || peek() === "-") {
                const op = src[i++]
                const r = term()
                v = op === "+" ? v + r : v - r
            }
            return v
        }
        try {
            const v = sum()
            if (i !== src.length || !isFinite(v)) return { ok: false, value: 0 }
            return { ok: true, value: v }
        } catch (e) {
            return { ok: false, value: 0 }
        }
    }
    // Up to 12 significant digits, no trailing zeros; huge or tiny in e-notation.
    function format(v) {
        if (v === 0) return "0"
        const a = Math.abs(v)
        if (a >= 1e15 || a < 1e-9) return v.toExponential(6).replace(/\.?0+e/, "e")
        return String(parseFloat(v.toPrecision(12)))
    }

    // ---- keys -------------------------------------------------------------
    function isOperator(c) { return "+−×÷^".includes(c) }
    function press(key) {
        copied = false
        if (key === "AC") { expr = ""; last = ""; done = false; return }
        if (key === "⌫") { expr = done ? "" : expr.slice(0, -1); done = false; return }
        if (key === "=") {
            const r = evaluate(expr)
            if (!r.ok) return
            last = expr + " ="
            expr = format(r.value)
            done = true
            return
        }
        if (key === "()") {
            const open = (expr.match(/\(/g) || []).length - (expr.match(/\)/g) || []).length
            const end = expr.slice(-1)
            key = open > 0 && /[\d.)%]/.test(end) ? ")" : "("
        }
        if (done) {
            // After an answer, a sign carries on from it; anything else starts anew.
            if (!isOperator(key) && key !== "%") { expr = ""; last = "" }
            done = false
        }
        // Two signs in a row: the new one replaces the old, except a minus after one.
        if (isOperator(key) && key !== "−" && isOperator(expr.slice(-1))) expr = expr.slice(0, -1)
        if (key === "." ) {
            const number = expr.split(/[+−×÷^()%]/).pop()
            if (number.includes(".")) return
            if (number === "") key = "0."
        }
        expr += key
    }
    function copy() {
        const text = done ? expr : preview.ok ? format(preview.value) : ""
        if (text === "") return
        Quickshell.execDetached(["wl-copy", "--", text])
        copied = true
        copiedTimer.restart()
    }
    Timer { id: copiedTimer; interval: 1400; onTriggered: root.copied = false }

    Keys.onPressed: event => {
        const t = event.text
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || t === "=") press("=")
        else if (event.key === Qt.Key_Backspace) press("⌫")
        else if (event.key === Qt.Key_Escape) { if (expr === "") root.dismissed(); else press("AC") }
        else if (event.key === Qt.Key_Delete) press("AC")
        else if (event.key === Qt.Key_C && (event.modifiers & Qt.ControlModifier)) copy()
        else if (/^[0-9]$/.test(t)) press(t)
        else if (t === "." || t === ",") press(".")
        else if (t === "+") press("+")
        else if (t === "-") press("−")
        else if (t === "*" || t === "x" || t === "X") press("×")
        else if (t === "/") press("÷")
        else if (t === "^") press("^")
        else if (t === "%") press("%")
        else if (t === "(" || t === ")") { if (done) { expr = ""; done = false } expr += t }
        else return
        event.accepted = true
    }

    // ---- the display --------------------------------------------------------
    Rectangle {
        width: parent.width
        height: 112
        radius: theme.radius.lg
        color: theme.colors.notchRaised
        Column {
            anchors.fill: parent
            anchors.margins: theme.spacing.lg
            spacing: 2
            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: root.done ? root.last : root.expr === "" ? " " : root.expr
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.bodyLarge
                font.features: { "tnum": 1 }
            }
            StyledText {
                id: answer
                width: parent.width
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: root.copied ? "Copied"
                    : root.done ? root.expr
                    : root.expr === "" ? "0"
                    : root.preview.ok ? root.format(root.preview.value) : "…"
                color: root.copied ? theme.colors.accent : root.done ? theme.colors.primaryText : theme.colors.secondaryText
                font.pixelSize: root.done ? 44 : 34
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
                Behavior on font.pixelSize { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.copy()
                }
            }
        }
    }

    // ---- the keypad ---------------------------------------------------------
    Grid {
        id: pad
        width: parent.width
        columns: 4
        spacing: theme.spacing.sm
        readonly property real key: (width - spacing * 3) / 4
        Repeater {
            model: ["AC", "()", "%", "÷",
                    "7", "8", "9", "×",
                    "4", "5", "6", "−",
                    "1", "2", "3", "+",
                    "0", ".", "⌫", "="]
            Rectangle {
                id: keyCap
                required property string modelData
                readonly property bool sign: "÷×−+".includes(modelData)
                readonly property bool equals: modelData === "="
                readonly property bool tool: modelData === "AC" || modelData === "()" || modelData === "%" || modelData === "⌫"
                width: pad.key
                height: root.keyHeight
                radius: height / 2
                color: equals ? (keyMouse.containsMouse ? Qt.lighter(theme.colors.accent, 1.08) : theme.colors.accent)
                    : sign || tool ? (keyMouse.containsMouse ? Qt.lighter(theme.colors.notchHover, 1.15) : theme.colors.notchHover)
                    : keyMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                scale: keyMouse.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: theme.animation.press } }
                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                Glyph {
                    visible: keyCap.modelData === "⌫"
                    anchors.centerIn: parent
                    code: "arrow_back"
                    size: 18
                    color: theme.colors.primaryText
                }
                StyledText {
                    visible: keyCap.modelData !== "⌫"
                    anchors.centerIn: parent
                    text: keyCap.modelData
                    color: keyCap.equals ? (theme.colors.light ? theme.colors.notch : theme.colors.background)
                        : keyCap.sign ? theme.colors.accent : theme.colors.primaryText
                    font.pixelSize: keyCap.tool && keyCap.modelData.length > 1 ? theme.typography.body : 22
                    font.weight: keyCap.sign || keyCap.equals ? Font.Bold : Font.Medium
                }
                MouseArea {
                    id: keyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.press(keyCap.modelData); root.forceActiveFocus() }
                }
            }
        }
    }
}
