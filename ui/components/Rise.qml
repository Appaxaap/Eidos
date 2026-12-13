import QtQuick
import ".."

// Drop inside a delegate: fades it in and lifts it a little, one after another.
// Rise { target: root; order: index }
Item {
    id: rise
    required property Item target
    property int order: 0
    property int distance: 8
    Theme { id: theme }
    visible: false
    width: 0; height: 0

    Translate { id: lift; y: rise.distance }
    Component.onCompleted: {
        rise.target.opacity = 0
        rise.target.transform = lift
        start.start()
    }
    SequentialAnimation {
        id: start
        PauseAnimation { duration: rise.order < 8 ? rise.order * theme.animation.stagger : 0 }
        ParallelAnimation {
            NumberAnimation { target: rise.target; property: "opacity"; to: 1; duration: theme.animation.normal; easing.type: Easing.OutCubic }
            NumberAnimation { target: lift; property: "y"; to: 0; duration: theme.animation.slow; easing.type: Easing.OutCubic }
        }
    }
}
