#!/usr/bin/env bash
# Chooses what the top left corner opens:  overview.sh eidos|kde [bar|notch|island] [colour]
# Only writes and tells KWin when something is really different.
set -euo pipefail
here="$(dirname "$(realpath "$0")")"
scripts="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts"
want="${1:-eidos}"
top=0
[ "${2:-bar}" = bar ] && top=32
bg="${3:-#000000}"
[[ $bg =~ ^#[0-9A-Fa-f]{6}$ ]] || bg="#000000"   # it goes into QML
changed='' corner=''

get() { kreadconfig6 --file kwinrc --group "$1" --key "$2"; }
set_() { kwriteconfig6 --file kwinrc --group "$1" --key "$2" "$3"; }
unset_() { kwriteconfig6 --file kwinrc --group "$1" --key "$2" --delete; }
kwin() { qdbus6 org.kde.KWin "$@" > /dev/null; }

# KWin keeps a loaded script's code until logout, so each version gets its own name.
id=
if [ "$want" = eidos ]; then
    new="$(sed -e "s|0 /\*TOP\*/|$top|" -e "s|\"#000000\" /\*BG\*/|\"$bg\"|" "$here/overview/main.qml")"
    id="eidos-overview-$(printf '%s' "$new" | sha1sum | cut -c1-6)"
    if [ ! -f "$scripts/$id/contents/ui/main.qml" ]; then
        mkdir -p "$scripts/$id/contents/ui"
        printf '%s\n' "$new" > "$scripts/$id/contents/ui/main.qml"
        printf '{ "KPackageStructure": "KWin/Script", "X-Plasma-API": "declarativescript", "X-Plasma-MainScript": "ui/main.qml", "KPlugin": { "Id": "%s", "Name": "Eidos overview", "License": "GPL" } }\n' "$id" > "$scripts/$id/metadata.json"
        changed=1
    fi
    if [ "$(get Plugins "${id}Enabled")" != true ]; then
        set_ Plugins "${id}Enabled" true
        changed=1
    fi
fi

# Switch off and clear away every other version. Only this script makes them.
shopt -s nullglob
for dir in "$scripts"/eidos-overview-??????; do
    old="$(basename "$dir")"
    [ "$old" = "$id" ] && continue
    unset_ Plugins "${old}Enabled"
    kwin /Scripting org.kde.kwin.Scripting.unloadScript "$old" || true
    rm -f "$dir/contents/ui/main.qml" "$dir/metadata.json"
    rmdir "$dir/contents/ui" "$dir/contents" "$dir"
    changed=1
done

# KDE's overview also opens from the top left corner (7), so it gives that up
# while ours is in use and gets back exactly what it had afterwards.
saved="$(get Effect-overview EidosSaved)"
if [ "$want" = eidos ] && [ -z "$saved" ]; then
    now="$(get Effect-overview BorderActivate)"
    set_ Effect-overview EidosSaved "${now:-unset}"
    rest="$(printf '%s' "${now:-7}" | tr ',' '\n' | grep -vx 7 | paste -sd, || true)"
    set_ Effect-overview BorderActivate "${rest:-9}"
    corner=1
elif [ "$want" != eidos ] && [ -n "$saved" ]; then
    if [ "$saved" = unset ]; then
        unset_ Effect-overview BorderActivate
    else
        set_ Effect-overview BorderActivate "$saved"
    fi
    unset_ Effect-overview EidosSaved
    corner=1
fi

if [ -n "$changed$corner" ]; then
    kwin /KWin reconfigure
    [ -z "$corner" ] || kwin /Effects org.kde.kwin.Effects.reconfigureEffect overview
fi
# A running KWin may not notice a script added just now, so load it ourselves.
if [ -n "$id" ] && [ "$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded "$id")" != true ]; then
    kwin /Scripting org.kde.kwin.Scripting.loadDeclarativeScript "$scripts/$id/contents/ui/main.qml" "$id"
    kwin /Scripting org.kde.kwin.Scripting.start
fi

# Meta+W follows the corner: it opens ours while ours is in use, and KDE's
# gets it back afterwards. Done once, so a key chosen later is left alone.
meta_w=268435543
acc() { gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
    --method "org.kde.KGlobalAccel.$1" "${@:2}" 2> /dev/null; }
has_w() { grep -qw "$meta_w" <<< "$(acc shortcut "$1")"; }
kde_ov="['kwin','Overview','KWin','Toggle Overview']"
eidos_ov="['kwin','Eidos Overview','KWin','Open the Eidos overview']"
took="$(get Effect-overview EidosTookMetaW)"
if [ "$want" = eidos ] && [ -z "$took" ]; then
    had=no
    if has_w "$kde_ov"; then
        had=yes
        acc setForeignShortcut "$kde_ov" "@ai []" > /dev/null
    fi
    acc setForeignShortcut "$eidos_ov" "[$meta_w]" > /dev/null
    # KWin may not have the action yet: then the next run tries again.
    if has_w "$eidos_ov"; then set_ Effect-overview EidosTookMetaW "$had"; fi
elif [ "$want" != eidos ] && [ -n "$took" ]; then
    acc setForeignShortcut "$eidos_ov" "@ai []" > /dev/null
    [ "$took" = yes ] && acc setForeignShortcut "$kde_ov" "[$meta_w]" > /dev/null
    unset_ Effect-overview EidosTookMetaW
fi
echo "Top left corner: ${id:-KDE overview}"
