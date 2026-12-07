import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.mpris as Mpris

// Current song in a pill with previous / play / next. Nothing when no song.
Row {
    Repeater {
        model: Mpris.MultiplexerModel {}

        Rectangle {
            visible: model.track.length > 0
            implicitWidth: row.implicitWidth + 30
            implicitHeight: 58
            radius: height / 2
            color: "#17FFFFFF"
            border.color: "#1AFFFFFF"

            RowLayout {
                id: row
                anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter }
                spacing: 6

                Glyph { code: "music_note"; size: 20; color: "#FFFFFF" }
                Text {
                    Layout.maximumWidth: 260
                    Layout.leftMargin: 8
                    text: model.track
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: "#FFFFFF"
                    font { family: "Noto Sans"; pixelSize: 15; weight: Font.DemiBold }
                }
                Text {
                    Layout.maximumWidth: 180
                    Layout.leftMargin: 6
                    Layout.rightMargin: 12
                    text: model.artist || model.identity
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: "#99FFFFFF"
                    font { family: "Noto Sans"; pixelSize: 14 }
                }
                CircleButton {
                    size: 36; code: "skip_previous"; label: "Previous track"
                    visible: model.canGoPrevious
                    onClicked: model.container.Previous()
                }
                CircleButton {
                    size: 38; filled: true; label: "Play or pause"
                    code: model.playbackStatus === Mpris.PlaybackStatus.Playing ? "pause" : "play_arrow"
                    onClicked: model.container.PlayPause()
                }
                CircleButton {
                    size: 36; code: "skip_next"; label: "Next track"
                    visible: model.canGoNext
                    onClicked: model.container.Next()
                }
            }
        }
    }
}
