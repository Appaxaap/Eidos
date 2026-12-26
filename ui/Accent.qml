pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The accent colour, taken from the wallpaper or from KDE's colour settings.
// Both follow changes while Eidos runs.
Singleton {
    id: root
    property bool fromWallpaper: true
    readonly property color color: fromWallpaper && wallpaperColor.a > 0 ? wallpaperColor : systemColor
    property color systemColor: "#3DAEE9"
    // What the bar and panels are drawn on. Theme picks shades and text that read on it.
    property color background: "#000000"
    property real backgroundTransparency: 0
    // Cards (the lighter boxes on the panels): a chosen colour, or none to
    // keep the automatic shade lighter than the background.
    property bool cardCustom: false
    property color cardColor: "transparent"
    property real cardTransparency: 0
    // Pixel style quick settings have card colours of their own, and so does
    // everything that opens inside them (settings pages, lists, switches).
    property bool pixelCardCustom: false
    property color pixelCardColor: "transparent"
    property real pixelCardTransparency: 0
    readonly property color darkTint: Qt.hsla(Math.max(0, color.hslHue), Math.min(color.hslSaturation, 0.45), 0.1, 1)
    property url wallpaper: ""
    readonly property color wallpaperColor: pick(quantizer.colors)
    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"

    // The most vivid colour in the picture. A picture without one gives a soft
    // tint of its own lightest tone. Lightness is fixed so it reads on black.
    function pick(colors) {
        if (!colors || colors.length === 0) return "transparent"
        const usable = Array.from(colors).filter(c => c.hslSaturation > 0.25 && c.hslLightness > 0.2 && c.hslLightness < 0.85)
        if (usable.length) {
            const score = c => c.hslSaturation * (1 - Math.abs(c.hslLightness - 0.55))
            const best = usable.reduce((a, b) => score(b) > score(a) ? b : a)
            return Qt.hsla(Math.max(0, best.hslHue), Math.min(Math.max(best.hslSaturation, 0.5), 0.8), 0.72, 1)
        }
        const light = Array.from(colors).reduce((a, b) => b.hslLightness > a.hslLightness ? b : a)
        return Qt.hsla(Math.max(0, light.hslHue), Math.min(light.hslSaturation, 0.18), 0.76, 1)
    }

    // Ghostty takes the accent too, if it is set up (open windows reload).
    onColorChanged: share.restart()
    Timer {
        id: share
        interval: 800
        onTriggered: Quickshell.execDetached(["sh", "-c",
            'dir=$1; c=$2; [ -f "$dir/config" ] || exit 0; ' +
            'new=$(printf "cursor-color = %s\\nselection-background = %s\\nselection-foreground = #000000\\npalette = 4=%s" "$c" "$c" "$c"); ' +
            '[ "$new" = "$(cat "$dir/eidos-colors" 2>/dev/null)" ] && exit 0; ' +
            'printf "%s\\n" "$new" > "$dir/eidos-colors"; pkill -USR2 -x ghostty',
            "sh", root.config + "/ghostty", root.color.toString()])
    }

    // Reading a large wallpaper takes hundreds of MB, so a short-lived helper
    // does it once and the shell only ever opens its small copy.
    property url small: ""
    onWallpaperChanged: shrink.start()
    Process {
        id: shrink
        property url asked
        function start() {
            if (running) return
            asked = root.wallpaper
            if (asked.toString() === "") { root.small = ""; return }
            command = ["python3", "-c", `
import hashlib, os, pathlib, sys, urllib.parse
source = urllib.parse.unquote(sys.argv[1].removeprefix("file://"))
folder = pathlib.Path(os.environ.get("XDG_CACHE_HOME") or pathlib.Path.home() / ".cache") / "eidos"
name = hashlib.sha1(f"{source} {os.stat(source).st_mtime_ns}".encode()).hexdigest()[:16]
target = folder / f"wallpaper-{name}.png"
if not target.exists():
    import gi
    gi.require_version("GdkPixbuf", "2.0")
    from gi.repository import GdkPixbuf
    folder.mkdir(parents=True, exist_ok=True)
    GdkPixbuf.Pixbuf.new_from_file_at_scale(source, 192, 192, True).savev(str(target), "png", [], [])
    for old in folder.glob("wallpaper-*.png"):
        if old != target: old.unlink()
print(target)`, asked.toString()]
            running = true
        }
        stdout: StdioCollector { id: copy }
        onExited: exitCode => {
            if (asked !== root.wallpaper) { Qt.callLater(start); return }
            // Without the helper the wallpaper is read directly, as large as it is.
            root.small = exitCode === 0 ? "file://" + copy.text.trim() : root.wallpaper
        }
    }

    ColorQuantizer {
        id: quantizer
        source: root.small
        depth: 5
        rescaleSize: 192
    }

    FileView {
        path: root.config + "/plasma-org.kde.plasma.desktop-appletsrc"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const match = text().match(/^Image=(.+)$/m)
            if (!match) return
            const image = match[1].startsWith("/") ? "file://" + match[1] : match[1]
            // Wallpaper packages are folders; only plain picture files are read.
            root.wallpaper = /\.(png|jpe?g|webp|bmp)$/i.test(image) ? image : ""
        }
    }
    FileView {
        path: root.config + "/kdeglobals"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            // A chosen accent colour wins over the colour scheme's highlight.
            const content = text()
            const match = content.match(/^AccentColor=(\d+),(\d+),(\d+)/m)
                ?? content.match(/\[Colors:Selection\][^\[]*?BackgroundNormal=(\d+),(\d+),(\d+)/)
            if (match) root.systemColor = Qt.rgba(match[1] / 255, match[2] / 255, match[3] / 255, 1)
        }
    }
}
