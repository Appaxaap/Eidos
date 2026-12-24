pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"

// Settings > Quick settings: your own Pixel tiles. Each has a picture (copied
// into Eidos's own folder, so moving the original does not lose it), a title,
// a line under it, and what it opens: a file, a folder or a website.
// Saving a new one puts it on the tiles; the pencil can move or take it off.
Rectangle {
    id: root
    required property var prefs
    width: parent ? parent.width : 400
    height: body.implicitHeight + theme.spacing.lg * 2
    radius: 20
    color: theme.colors.card
    Theme { id: theme; host: root }

    // The form: a new tile, or the one being changed (editingId).
    property string editingId: ""
    property string icon: ""
    property string kind: "web"
    property string appIcon: ""          // an App tile: the app's own icon name
    property string browsing: ""         // "" or what the browser is picking: "icon", "file" or "folder"
    property string appSearch: ""
    readonly property bool ready: titleField.text.trim() !== "" && linkField.text.trim() !== ""
    // Installed apps, by name, for an App tile.
    readonly property var apps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .slice().sort((a, b) => a.name.localeCompare(b.name))
    readonly property var appsShown: appSearch.trim() === "" ? apps
        : apps.filter(e => (e.name + " " + (e.genericName || "") + " " + e.id).toLowerCase().includes(appSearch.trim().toLowerCase()))
    function appEntry(id) { return id ? DesktopEntries.byId(id) : null }
    function iconOf(name) { return name ? Quickshell.iconPath(name, true) : "" }
    function pickApp(e) {
        const before = appEntry(linkField.text)
        // The title follows the app, unless one of your own was typed.
        if (titleField.text.trim() === "" || (before && titleField.text === before.name)) titleField.text = e.name
        linkField.text = e.id
        appIcon = e.icon || ""
    }
    readonly property string iconFolder: Quickshell.statePath("tile-icons")

    function clearForm() {
        editingId = ""; icon = ""; kind = "web"; appIcon = ""; browsing = ""; appSearch = ""
        titleField.text = ""; subField.text = ""; linkField.text = ""
    }
    function startEdit(t) {
        editingId = t.id; icon = t.icon || ""; kind = t.kind || "web"; appIcon = t.appIcon || ""; browsing = ""; appSearch = ""
        titleField.text = t.title || ""; subField.text = t.sub || ""; linkField.text = t.target || ""
    }
    function tilesNow() {
        const raw = String(prefs.values.quickTiles || "")
        return raw === "" ? prefs.quickTilesStarting.slice() : raw === "-" ? [] : raw.split(",")
    }
    function store(list) { prefs.values.pixelCustomTiles = JSON.stringify(list) }

    function save() {
        if (!ready) return
        const list = prefs.customTiles.slice()
        const id = editingId !== "" ? editingId : "t" + Date.now()
        // A picture from elsewhere is copied in, named after the tile.
        let picture = icon
        const tile = { id: id, title: titleField.text.trim(), sub: subField.text.trim(), icon: picture, kind: kind, target: linkField.text.trim(),
            appIcon: kind === "app" ? appIcon : "" }
        if (picture !== "" && !picture.startsWith(iconFolder + "/")) {
            const ext = (picture.match(/\.[A-Za-z0-9]+$/) || [".png"])[0].toLowerCase()
            tile.icon = iconFolder + "/" + id + "-" + Date.now() + ext
            copier.tile = tile
            copier.command = ["sh", "-c", 'mkdir -p "$1" && cp -f "$2" "$3"', "sh", iconFolder, picture, tile.icon]
            copier.running = true
            clearForm()
            return
        }
        keep(tile)
        clearForm()
    }
    // The picture is copied first, then the tile kept, so it shows at once.
    Process {
        id: copier
        property var tile: null
        onExited: code => {
            if (code !== 0) tile.icon = ""
            root.keep(tile)
        }
    }
    function keep(tile) {
        const list = prefs.customTiles.slice()
        const id = tile.id
        const at = list.findIndex(t => t.id === id)
        // A picture copied in before and now replaced or taken off goes.
        const old = at >= 0 ? String(list[at].icon || "") : ""
        if (old.startsWith(iconFolder + "/") && old !== tile.icon) Quickshell.execDetached(["rm", "-f", old])
        if (at >= 0) list[at] = tile; else list.push(tile)
        store(list)
        // A new tile goes on the end of the tiles.
        if (at < 0) {
            const tiles = tilesNow()
            if (!tiles.includes("custom:" + id)) tiles.push("custom:" + id)
            prefs.values.quickTiles = tiles.join(",")
        }
    }

    function remove(t) {
        store(prefs.customTiles.filter(x => x.id !== t.id))
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-") {
            const kept = raw.split(",").filter(x => x !== "custom:" + t.id)
            prefs.values.quickTiles = kept.length ? kept.join(",") : "-"
        }
        if (t.icon && t.icon.startsWith(iconFolder + "/")) Quickshell.execDetached(["rm", "-f", t.icon])
        if (editingId === t.id) clearForm()
    }
    function putOn(t) {
        const tiles = tilesNow()
        if (!tiles.includes("custom:" + t.id)) { tiles.push("custom:" + t.id); prefs.values.quickTiles = tiles.join(",") }
    }
    function isOn(t) { return tilesNow().includes("custom:" + t.id) }

    // Browse and the picture open the browser in the card (see FilePicker):
    // a dialog window opened behind other windows, or closed the panel.
    function choose(what) { browsing = browsing === what ? "" : what }
    // Another kind: what was in the link box belonged to the last one.
    function setKind(k) {
        if (k === kind) return
        const before = appEntry(linkField.text)
        if (kind === "app" && before && titleField.text === before.name) titleField.text = ""
        kind = k; browsing = ""; linkField.text = ""; appIcon = ""
    }

    component Field: Rectangle {
        id: field
        property alias text: input.text
        property string placeholder: ""
        height: 38; radius: 12
        color: theme.colors.notchRaised
        border.width: input.activeFocus ? 1 : 0
        border.color: theme.colors.accent
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 12; anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.caption
            font.family: Fonts.text
            selectionColor: theme.colors.accent
            selectByMouse: true
            StyledText {
                visible: input.text === "" && !input.activeFocus
                anchors.verticalCenter: parent.verticalCenter
                text: field.placeholder
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
        }
    }
    component Chip: Rectangle {
        id: chip
        property string label: ""
        property string glyph: ""
        property bool on: false
        property bool strong: false
        signal clicked()
        width: chipRow.implicitWidth + 24; height: 32; radius: 16
        color: on || strong ? theme.colors.accent : chipMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        opacity: enabled ? 1 : 0.4
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            Glyph { visible: chip.glyph !== ""; anchors.verticalCenter: parent.verticalCenter; code: chip.glyph; size: 15; color: chip.on || chip.strong ? "#17171B" : theme.colors.primaryText }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: chip.label; color: chip.on || chip.strong ? "#17171B" : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
        }
        MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
    }
    // A tile's picture, or the glyph for what it opens.
    component TileIcon: Item {
        id: ti
        property string path: ""
        property string kind: "web"
        property string app: ""          // an app's icon name, used when there is no picture
        property int size: 22
        width: size; height: size
        Image {
            id: pic
            anchors.fill: parent
            visible: status === Image.Ready
            source: ti.path !== "" ? "file://" + ti.path : ti.app !== "" ? root.iconOf(ti.app) : ""
            sourceSize: Qt.size(ti.size * 2, ti.size * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
            cache: false
        }
        Glyph {
            visible: pic.status !== Image.Ready
            anchors.centerIn: parent
            code: ti.kind === "folder" ? "folder" : ti.kind === "file" ? "draft" : ti.kind === "app" ? "apps" : "language"
            size: Math.round(ti.size * 0.8)
            color: theme.colors.accent
        }
    }

    Column {
        id: body
        x: theme.spacing.lg; y: theme.spacing.lg
        width: parent.width - x * 2
        spacing: theme.spacing.md

        Item {
            width: parent.width
            height: heading.implicitHeight
            StyledText { id: heading; text: "Custom tiles"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
            StyledText {
                anchors.right: parent.right; anchors.verticalCenter: heading.verticalCenter
                text: "Tiles of your own: a website, file, folder or app"
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
        }

        // The ones made so far.
        Repeater {
            model: root.prefs.customTiles
            Rectangle {
                id: made
                required property var modelData
                width: body.width
                height: 56; radius: 16
                color: root.editingId === made.modelData.id ? theme.colors.notchHover : theme.colors.notchRaised
                Rectangle {
                    id: madeIcon
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    width: 38; height: 38; radius: 12
                    color: theme.colors.card
                    TileIcon {
                        anchors.centerIn: parent
                        path: made.modelData.icon || ""
                        kind: made.modelData.kind
                        app: made.modelData.appIcon || ""
                    }
                }
                Column {
                    anchors.left: madeIcon.right; anchors.leftMargin: 12
                    anchors.right: madeButtons.left; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText { width: parent.width; elide: Text.ElideRight; text: made.modelData.title + (made.modelData.sub ? " · " + made.modelData.sub : ""); color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                    StyledText {
                        width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText
                        text: made.modelData.kind === "app" ? "App · " + (root.appEntry(made.modelData.target) ? root.appEntry(made.modelData.target).name : made.modelData.target) : made.modelData.target
                        color: theme.colors.secondaryText; font.pixelSize: theme.typography.label
                    }
                }
                Row {
                    id: madeButtons
                    anchors.right: parent.right; anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Chip { visible: !root.isOn(made.modelData); glyph: "add"; label: "Add to tiles"; onClicked: root.putOn(made.modelData) }
                    Chip { glyph: "edit"; label: "Edit"; onClicked: root.startEdit(made.modelData) }
                    Chip { glyph: "delete"; label: "Delete"; onClicked: root.remove(made.modelData) }
                }
            }
        }

        // The form.
        StyledText {
            text: root.editingId !== "" ? "Change this tile" : "New tile"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
            font.weight: Font.DemiBold
        }
        Row {
            width: parent.width
            spacing: theme.spacing.md
            // The picture: click to choose one.
            Rectangle {
                id: iconBox
                width: 84; height: 84; radius: 20
                color: iconMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                border.width: 1
                border.color: theme.colors.border
                TileIcon { anchors.centerIn: parent; anchors.verticalCenterOffset: -8; size: 34; path: root.icon; kind: root.kind; app: root.kind === "app" ? root.appIcon : "" }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 8
                    text: root.icon !== "" ? "Change" : "Picture"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.label
                }
                MouseArea { id: iconMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.choose("icon") }
                // Back to the plain glyph.
                Rectangle {
                    visible: root.icon !== ""
                    x: parent.width - width + 6; y: -6
                    width: 22; height: 22; radius: 11
                    color: clearMouse.containsMouse ? theme.colors.notchHover : theme.colors.card
                    Glyph { anchors.centerIn: parent; code: "close"; size: 13; color: theme.colors.primaryText }
                    MouseArea { id: clearMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.icon = "" }
                }
            }
            Column {
                width: parent.width - iconBox.width - parent.spacing
                spacing: theme.spacing.sm
                Field { id: titleField; width: parent.width; placeholder: "Title" }
                Field { id: subField; width: parent.width; placeholder: "Description (the line under the title)" }
            }
        }
        FilePicker {
            visible: root.browsing === "icon"
            width: parent.width
            mode: "picture"
            onPicked: path => { root.icon = path; root.browsing = "" }
            onCancelled: root.browsing = ""
        }
        // What it opens.
        Row {
            spacing: theme.spacing.sm
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Opens a"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption; rightPadding: 4 }
            Chip { glyph: "language"; label: "Website"; on: root.kind === "web"; onClicked: root.setKind("web") }
            Chip { glyph: "draft"; label: "File"; on: root.kind === "file"; onClicked: root.setKind("file") }
            Chip { glyph: "folder"; label: "Folder"; on: root.kind === "folder"; onClicked: root.setKind("folder") }
            Chip { glyph: "apps"; label: "App"; on: root.kind === "app"; onClicked: root.setKind("app") }
        }
        Row {
            visible: root.kind !== "app"
            width: parent.width
            spacing: theme.spacing.sm
            Field {
                id: linkField
                width: parent.width - (browse.visible ? browse.width + parent.spacing : 0)
                placeholder: root.kind === "web" ? "Website address, like example.com" : root.kind === "folder" ? "Folder, like ~/Documents" : "File, like ~/Documents/notes.txt"
            }
            Chip { id: browse; visible: root.kind === "file" || root.kind === "folder"; on: root.browsing === root.kind; anchors.verticalCenter: parent.verticalCenter; glyph: "folder"; label: "Browse…"; onClicked: root.choose(root.kind) }
        }
        FilePicker {
            visible: root.browsing !== "" && root.browsing === root.kind
            width: parent.width
            mode: root.kind === "folder" ? "folder" : "file"
            onPicked: path => {
                linkField.text = path
                // A title from the name, if none was typed.
                if (titleField.text.trim() === "") titleField.text = path.split("/").pop() || path
                root.browsing = ""
            }
            onCancelled: root.browsing = ""
        }
        // An App tile: pick one of the installed apps.
        Rectangle {
            visible: root.kind === "app"
            width: parent.width
            height: 300; radius: 14
            color: theme.colors.notchRaised
            clip: true
            Field {
                id: appFind
                x: 8; y: 8
                width: parent.width - 16
                color: theme.colors.card
                placeholder: "Search apps"
                onTextChanged: root.appSearch = text
            }
            ListView {
                id: appList
                anchors.top: appFind.bottom; anchors.topMargin: 6
                anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                x: 6; width: parent.width - 12
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 650
                maximumFlickVelocity: 12000
                FastWheel { flickable: appList }
                model: root.appsShown
                delegate: Rectangle {
                    id: appRow
                    required property var modelData
                    readonly property bool chosen: linkField.text === modelData.id
                    width: appList.width
                    height: 38; radius: 10
                    color: chosen ? theme.colors.notchHover : appMouse.containsMouse ? theme.colors.notchHover : "transparent"
                    Image {
                        id: appPic
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 24; height: 24
                        source: root.iconOf(appRow.modelData.icon)
                        sourceSize: Qt.size(48, 48)
                        // Not asynchronous: that loads the icon on another thread
                        // while iconOf() looks icons up on this one, and KDE's icon
                        // loader is not thread safe. Typing a search crashed Eidos.
                    }
                    StyledText {
                        x: 42; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 34
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: appRow.modelData.name + (appRow.modelData.genericName ? "  ·  " + appRow.modelData.genericName : "")
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.caption
                    }
                    Glyph { visible: appRow.chosen; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; code: "check"; size: 15; color: theme.colors.accent }
                    MouseArea { id: appMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pickApp(appRow.modelData) }
                }
            }
        }
        Row {
            spacing: theme.spacing.sm
            Chip {
                strong: true
                enabled: root.ready
                glyph: root.editingId !== "" ? "check" : "add"
                label: root.editingId !== "" ? "Save changes" : "Add to tiles"
                onClicked: root.save()
            }
            Chip { visible: root.editingId !== "" || root.ready; label: "Cancel"; onClicked: root.clearForm() }
        }
    }
}
