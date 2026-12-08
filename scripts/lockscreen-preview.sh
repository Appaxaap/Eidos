#!/bin/bash
# Shows the Eidos lock screen without installing it or locking the session.
# Close it with Esc on the clock screen (or unlock with your password).
#   --island   try the experimental island design instead (nothing is installed)
#   --typing   start on the password screen (used for screenshots)
#   --idle     stay on the clock screen even if the mouse moves (used for screenshots)
set -e
src="$(cd "$(dirname "$0")/.." && pwd)/lockscreen"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
pkg="$tmp/plasma/shells/org.eidos.lockpreview"
mkdir -p "$pkg/contents"
cp -r "$src" "$pkg/contents/lockscreen"
cat > "$pkg/metadata.json" <<'JSON'
{ "KPackageStructure": "Plasma/Shell", "X-Plasma-APIVersion": "2", "KPlugin": { "Id": "org.eidos.lockpreview", "Name": "Eidos lock preview" } }
JSON
sed -i 's/readonly property bool preview: false/readonly property bool preview: true/' "$pkg/contents/lockscreen/LockScreen.qml"
if [ "$1" = "--island" ]; then
    sed -i 's/^        LockPanel {$/        IslandPanel {/' "$pkg/contents/lockscreen/LockScreenUi.qml"
    shift
fi
[ "$1" = "--typing" ] && sed -i 's/property bool uiVisible: false/property bool uiVisible: true/' "$pkg/contents/lockscreen/LockScreenUi.qml"
[ "$1" = "--idle" ] && sed -i "s/uiVisible = seenPositionChange;//" "$pkg/contents/lockscreen/LockScreenUi.qml"
XDG_DATA_DIRS="$tmp:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" /usr/lib/kscreenlocker_greet --testing --shell org.eidos.lockpreview
