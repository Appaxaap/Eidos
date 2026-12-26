pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// What was put on a screenshot: blurred, pixelated, highlighted and covered
// boxes. Laid over the picture twice, on the screen and in the part that is
// saved, so what is saved is what was seen.
// A mark is { kind, x, y, width, height, amount (0..1), color }, in the
// overlay's own coordinates.
Item {
    id: root
    required property Item picture     // what is blurred
    property var marks: []
    property real originX: 0           // where the picture's corner is in those coordinates
    property real originY: 0

    Repeater {
        // Counted, not listed: a box being dragged is changed, not made anew.
        model: root.marks.length
        Item {
            id: mark
            required property int index
            readonly property var entry: root.marks[index] ?? ({ kind: "", x: 0, y: 0, width: 0, height: 0, amount: 0, color: "black" })
            x: entry.x - root.originX
            y: entry.y - root.originY
            width: entry.width
            height: entry.height
            clip: true

            Loader {
                anchors.fill: parent
                active: mark.width >= 1 && mark.height >= 1
                sourceComponent: mark.entry.kind === "blur" ? blurred : mark.entry.kind === "pixelate" ? pixels : plain
            }
            Component {
                id: blurred
                // The detail is thrown away first, keeping one point out of
                // every so many, and what is left is smoothed. Even the weakest
                // blur hides words, and nothing sharp is left underneath.
                Item {
                    ShaderEffectSource {
                        id: smear
                        readonly property real block: 12 + mark.entry.amount * 28
                        anchors.fill: parent
                        sourceItem: root.picture
                        sourceRect: Qt.rect(mark.x, mark.y, mark.width, mark.height)
                        textureSize: Qt.size(Math.max(1, Math.round(mark.width / block)), Math.max(1, Math.round(mark.height / block)))
                        smooth: true
                    }
                    MultiEffect {
                        anchors.fill: smear
                        source: smear
                        autoPaddingEnabled: false
                        blurEnabled: true
                        blur: 1
                        blurMax: 32
                    }
                }
            }
            Component {
                id: pixels
                ShaderEffectSource {
                    readonly property real block: 10 + mark.entry.amount * 30
                    sourceItem: root.picture
                    sourceRect: Qt.rect(mark.x, mark.y, mark.width, mark.height)
                    textureSize: Qt.size(Math.max(1, Math.round(mark.width / block)), Math.max(1, Math.round(mark.height / block)))
                    smooth: false
                }
            }
            Component {
                id: plain
                // A marker lets the words show through on light and dark; a cover hides everything.
                Rectangle { color: mark.entry.color; opacity: mark.entry.kind === "highlight" ? 0.4 : 1 }
            }
        }
    }
}
