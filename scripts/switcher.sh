#!/usr/bin/env bash
# Chooses what Alt+Tab looks like:  switcher.sh cards|drop|kde [bar|notch|island] [colour]
# Only writes and tells KWin when something is really different.
set -euo pipefail
here="$(dirname "$(realpath "$0")")"
tabbox="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/tabbox"
changed=
bg="${3:-#000000}"
[[ $bg =~ ^#[0-9A-Fa-f]{6}$ ]] || bg="#000000"   # it goes into QML

# KWin takes switchers from packages, and keeps a loaded one until logout, so
# each version of a design gets its own name. The drop one comes twice: below
# the bar, or from the very top for the notch and island styles.
package() {  # id, name, source, top: sets $id
    local new dir old
    new="$(sed -e "s|0 /\*TOP\*/|$4|" -e "s|\"#000000\" /\*BG\*/|\"$bg\"|" "$3")"
    id="$1-$(printf '%s' "$new" | sha1sum | cut -c1-6)"
    dir="$tabbox/$id"
    # Only packages made by this script are cleared away.
    for old in "$tabbox/$1" "$tabbox/$1"-??????; do
        if [ "$old" != "$dir" ] && [ -f "$old/contents/ui/main.qml" ]; then
            rm -f "$old/contents/ui/main.qml" "$old/metadata.json"
            rmdir "$old/contents/ui" "$old/contents" "$old"
        fi
    done
    [ -f "$dir/contents/ui/main.qml" ] && return
    mkdir -p "$dir/contents/ui"
    printf '%s\n' "$new" > "$dir/contents/ui/main.qml"
    printf '{ "KPackageStructure": "KWin/WindowSwitcher", "X-Plasma-API": "declarativeappletscript", "KPlugin": { "Id": "%s", "Name": "%s", "License": "GPL" } }\n' "$id" "$2" > "$dir/metadata.json"
    changed=1
}
shopt -s nullglob
package eidos-cards "Eidos cards" "$here/switcher/cards.qml" 0; cards=$id
package eidos-drop "Eidos drop" "$here/switcher/drop.qml" 32; drop=$id
package eidos-droptop "Eidos drop (top)" "$here/switcher/drop.qml" 0; droptop=$id
# The first version's name for the last one.
if [ -f "$tabbox/eidos-drop-top/contents/ui/main.qml" ]; then
    rm -f "$tabbox/eidos-drop-top/contents/ui/main.qml" "$tabbox/eidos-drop-top/metadata.json"
    rmdir "$tabbox"/eidos-drop-top/{contents/ui,contents,}
fi

case "${1:-cards}" in
    drop) [ "${2:-bar}" = bar ] && layout=$drop || layout=$droptop; delay=0 ;;
    kde) layout=org.kde.breeze.desktop; delay= ;;
    *) layout=$cards; delay=0 ;;
esac
# KWin waits 90 ms before showing a switcher, so a quick tap shows nothing.
# Eidos's open at once; KDE's own gets its normal wait back.
if [ "$(kreadconfig6 --file kwinrc --group TabBox --key DelayTime)" != "$delay" ]; then
    if [ -n "$delay" ]; then
        kwriteconfig6 --file kwinrc --group TabBox --key DelayTime "$delay"
    else
        kwriteconfig6 --file kwinrc --group TabBox --key DelayTime --delete
    fi
    changed=1
fi
if [ "$(kreadconfig6 --file kwinrc --group TabBox --key LayoutName)" != "$layout" ]; then
    kwriteconfig6 --file kwinrc --group TabBox --key LayoutName "$layout"
    changed=1
fi
if [ -n "$changed" ]; then
    qdbus6 org.kde.KWin /KWin reconfigure
fi
echo "Alt+Tab: $layout"
