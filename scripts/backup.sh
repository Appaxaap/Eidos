#!/usr/bin/env bash
# Eidos backups, for Settings > Backup.
#
#   backup.sh create STATE [LABEL]   make one; prints its path
#   backup.sh list                   one line each: path|bytes|unix time
#   backup.sh restore STATE FILE     backs up first, puts FILE back, restarts Eidos
#   backup.sh delete FILE
#
# STATE is Eidos's state folder (Quickshell's statePath).
#
# A backup holds what you chose, never Eidos itself, so putting one back can
# not undo an update or remove a feature:
#   state/      settings.json, the pictures picked for icons and tiles, and
#               your own timer sounds
#   colours/    from ~/.local/state/eidos: saved custom colours, the music
#               player's list, volume and equalizer
#   playlists/  the lists in Music/Playlists (the lists only, never the songs)
#   notes/      what you wrote in Notes. Put back, they join the notes there
#               are by then: none is lost, and the last edited of two is kept
# and a note of the lock screen in use, which KDE keeps. Shortcuts, the minimize
# animation and the lock screen are handed to KDE again after a restore.
# Older backups also hold Eidos, notifications and clipboard history: those
# parts are left alone.
# Each part is stored under its own name, not where it sat, so a backup
# restores onto another computer or user too.
set -uo pipefail

program="$(dirname "$(dirname "$(realpath "$0")")")"
folder="$program/backups"
colours="${XDG_STATE_HOME:-$HOME/.local/state}/eidos"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
lock="$data/plasma/shells/org.kde.plasma.desktop"
# As in player.py: the music folder, unless that is the home folder itself.
music="$(xdg-user-dir MUSIC 2>/dev/null)"
{ [ -n "$music" ] && [ "$music" != "$HOME" ]; } || music="$HOME/Music"
playlists="$music/Playlists"

# Where each part lives, by its name in the backup.
place() {
    case "$1" in
        state) echo "$state" ;;
        colours) echo "$colours" ;;
        playlists) echo "$playlists" ;;
        notes) echo "$data/eidos" ;;
    esac
}

# The lock screen KDE shows: "island 6.8" (the design and the Plasma version it
# was made for), "none", or "paused" while a Plasma update has set ours aside.
lock_in_use() {
    if [ -e "$lock/paused" ]; then echo paused; return; fi
    design="$(grep -ow 'IslandPanel\|LockPanel' "$lock/contents/lockscreen/Panel.qml" 2>/dev/null | tail -1)"
    if [ ! -e "$lock/made-by-eidos" ] || [ -z "$design" ]; then echo none; return; fi
    [ "$design" = IslandPanel ] && design=island || design=classic
    echo "$design $(cat "$lock/plasma-version" 2>/dev/null)"
}

create() {
    state="${1:?state folder}"; label="${2:-}"
    mkdir -p "$folder" || exit 1
    name="Eidos backup $(date '+%Y-%m-%d %H-%M-%S')${label:+ - $label}.tar.gz"
    stage="$(mktemp -d)" || exit 1
    trap 'rm -rf "$stage"' EXIT
    mkdir "$stage/state" "$stage/colours"
    for item in settings.json icons tile-icons sounds; do
        [ ! -e "$state/$item" ] || cp -a "$state/$item" "$stage/state/" || exit 1
    done
    for item in custom-colours player.json; do
        [ ! -e "$colours/$item" ] || cp -a "$colours/$item" "$stage/colours/" || exit 1
    done
    parts=(state colours)
    # Only the lists: songs may be kept in that folder too.
    if [ -n "$(find "$playlists/" -maxdepth 1 -type f \( -iname '*.m3u8' -o -iname '*.m3u' -o -iname '*.pls' \) -print -quit 2>/dev/null)" ]; then
        mkdir "$stage/playlists"
        find "$playlists/" -maxdepth 1 -type f \( -iname '*.m3u8' -o -iname '*.m3u' -o -iname '*.pls' \) -exec cp -p -t "$stage/playlists" {} + || exit 1
        parts+=(playlists)
    fi
    if [ -f "$data/eidos/notes.json" ]; then
        mkdir "$stage/notes" && cp -a "$data/eidos/notes.json" "$stage/notes/" || exit 1
        parts+=(notes)
    fi
    # Where things were, so a restore elsewhere can point settings at the new places.
    printf 'Eidos backup\nmade %s\nstate %s\nhome %s\nlock %s\n' "$(date -Iseconds)" "$(realpath "$state")" "$HOME" "$(lock_in_use)" > "$stage/eidos-backup.txt"
    tar -czf "$folder/$name.part" -C "$stage" \
        eidos-backup.txt "${parts[@]}" || { rm -f "$folder/$name.part"; exit 1; }
    mv "$folder/$name.part" "$folder/$name"
    rm -rf "$stage"; trap - EXIT
    echo "$folder/$name"
}

list() {
    [ -d "$folder" ] || exit 0
    for file in "$folder"/*.tar.gz; do
        [ -e "$file" ] || continue
        printf '%s|%s|%s\n' "$file" "$(stat -c %s "$file")" "$(stat -c %Y "$file")"
    done
}

note() { sed -n "s/^$1 //p" "$unpack/eidos-backup.txt"; }

# What KDE keeps for Eidos and Eidos does not hand over as it starts.
tell_kde() {
    # One setting per line, in this order; the usual value when it is not there.
    mapfile -t kept < <(python3 -c '
import json, sys
s = json.load(open(sys.argv[1]))
edge = "bottom" if s.get("minimizeBottom") else "top" if s.get("minimizeTop") else "off"
for v in (s.get("shortcutOverrides", ""), s.get("customShortcuts", ""), edge, s.get("altTab", ""), s.get("overview", ""), str(bool(s.get("clock24"))).lower()):
    print(str(v).replace("\n", " "))' "$state/settings.json" 2>/dev/null)
    [ "${#kept[@]}" = 6 ] || return 0
    python3 "$program/scripts/install-shortcuts.py" --overrides "${kept[0]}" --custom "${kept[1]}"
    bash "$program/scripts/minimize.sh" "${kept[2]}"
    # Eidos hands over its own designs itself, but not a return to KDE's.
    [ "${kept[3]}" != kde ] || bash "$program/scripts/switcher.sh" kde
    [ "${kept[4]}" != kde ] || bash "$program/scripts/overview.sh" kde
    # Only for the Plasma version it was used with: another may not unlock.
    read -r design version <<< "$(note lock)"
    now="$(lock_in_use)"
    [ "$now" != paused ] && [ "$now" != "$design $version" ] || return 0
    case "$design" in
        island|classic)
            plasma="$(QT_QPA_PLATFORM=offscreen timeout 10 plasmashell --version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' | head -1)"
            [ -z "$version" ] || [ "$plasma" != "$version" ] || bash "$program/scripts/install-lockscreen.sh" "$design" "${kept[5]}" ;;
        none) [ "$now" = none ] || bash "$program/scripts/install-lockscreen.sh" --remove ;;
    esac
}

# Puts the parts in folder $1 in place. New files, not written into.
put() {
    for part in state colours playlists notes; do
        [ -d "$1/$part" ] || continue
        to="$(place "$part")"
        mkdir -p "$to" && cp -a --remove-destination "$1/$part/." "$to/" || return 1
    done
}

# Restore runs on its own, so a problem is told in a notification too.
fail() { problem="$1"; echo "$1" >&2; exit 1; }
leave() {
    rm -rf "$unpack"
    if [ -n "$started" ]; then
        systemctl --user start eidos.service
        [ -z "$problem" ] || sleep 3   # Eidos shows the notification
    fi
    [ -z "$problem" ] || [ -n "${EIDOS_NO_RESTART:-}" ] || notify-send -a Eidos "Backup not restored" "$problem" 2>/dev/null
}

restore() {
    state="${1:?state folder}"; file="${2:?backup file}"
    started='' problem=''
    unpack="$(mktemp -d)" || exit 1
    # Whatever happens from here on, Eidos comes back.
    trap leave EXIT
    [ -f "$file" ] || fail "That backup is not there any more: $file"
    tar -tzf "$file" eidos-backup.txt >/dev/null 2>&1 || fail "This is not an Eidos backup, or it is damaged. Nothing was changed."
    mkdir "$unpack/all" "$unpack/new" "$unpack/old"
    tar -xzf "$file" -C "$unpack/all" 2>/dev/null || fail "This backup is damaged. Nothing was changed."
    mv "$unpack/all/eidos-backup.txt" "$unpack/"
    # Settings only, whatever else an older backup holds.
    for item in state/{settings.json,icons,tile-icons,sounds} colours/{custom-colours,player.json} playlists notes/notes.json; do
        [ -e "$unpack/all/$item" ] || continue
        mkdir -p "$(dirname "$unpack/new/$item")"
        mv "$unpack/all/$item" "$unpack/new/$item" || fail "The backup could not be unpacked. Nothing was changed."
    done
    # Looked at before anything is touched: a damaged file is not put back.
    for item in state/settings.json colours/player.json; do
        [ -e "$unpack/new/$item" ] || continue
        python3 -c 'import json, sys; sys.exit(not isinstance(json.load(open(sys.argv[1], encoding="utf-8")), dict))' "$unpack/new/$item" 2>/dev/null \
            || fail "This backup is damaged. Nothing was changed."
    done
    if [ -e "$unpack/new/notes/notes.json" ]; then
        python3 -c 'import json, sys; sys.exit(not all(isinstance(n, dict) for n in json.load(open(sys.argv[1], encoding="utf-8"))["notes"]))' "$unpack/new/notes/notes.json" 2>/dev/null \
            || fail "The notes in this backup are damaged. Nothing was changed."
    fi
    [ -e "$unpack/new/state/settings.json" ] || fail "There are no settings in this backup. Nothing was changed."
    # The music player saves its list as it stops, so it stops before that is
    # put back. It starts again when it is opened.
    # (EIDOS_NO_RESTART=1 leaves everything running, for trying this out.)
    if [ -z "${EIDOS_NO_RESTART:-}" ] && [ -f "$unpack/new/colours/player.json" ]; then
        systemctl --user stop eidos-player.service 2>/dev/null
    fi
    # Whatever is there now is kept first, so a restore can be undone.
    before="$(create "$state" "before restore")" || fail "Your settings of now could not be backed up first, so nothing was changed."
    tar -xzf "$before" -C "$unpack/old" || fail "Your settings of now could not be backed up first, so nothing was changed."
    # A running Eidos would write its own settings over the restored ones.
    if [ -z "${EIDOS_NO_RESTART:-}" ] && systemctl --user is-active --quiet eidos.service; then
        started=1
        systemctl --user stop eidos.service
    fi
    was="$(note state)"; now="$(realpath "$state")"
    # Settings, the player and playlists name files by full path. Restored as
    # another user or on another computer, those are pointed at the new places.
    python3 - "$was" "$now" "$(note home)" "$HOME" "$unpack/new/state/settings.json" "$unpack/new/colours/player.json" "$unpack"/new/playlists/* <<'PY' || fail "The backup could not be read. Nothing was changed."
import json, os, re, sys
state, new_state, home, new_home, *files = sys.argv[1:]
swaps = [(a, b) for a, b in ((state, new_state), (home, new_home)) if a and a != b]
for path in files if swaps else []:
    if not os.path.isfile(path):
        continue
    with open(path, encoding="utf-8", errors="surrogateescape", newline="") as f:
        text = f.read()
    for old, new in swaps:   # whole folder names only: /home/jo is not /home/joan
        text = re.sub(re.escape(old) + r"(?![\w.-])", lambda _: new, text)
    with open(path, "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
        f.write(text)
# Settings newer than the backup stay as they are now, and so does one that
# has become another kind of value since.
def kind(value):
    return "number" if isinstance(value, (int, float)) and not isinstance(value, bool) else type(value)
try:
    with open(new_state + "/settings.json", encoding="utf-8") as f:
        now = dict(json.load(f))
except (OSError, ValueError, TypeError):
    now = {}
with open(files[0], encoding="utf-8") as f:
    kept = json.load(f)
now.update({k: v for k, v in kept.items() if k not in now or kind(now[k]) == kind(v)})
with open(files[0], "w", encoding="utf-8") as f:
    json.dump(now, f, ensure_ascii=False, indent=4)
PY
    # Notes written since the backup stay, and so does what was changed later in
    # one that is in both. (Notes that can not be read now are in the backup
    # that was just made.)
    if [ -e "$unpack/new/notes/notes.json" ] && [ -e "$data/eidos/notes.json" ]; then
        python3 - "$unpack/new/notes/notes.json" "$data/eidos/notes.json" <<'PY' || fail "The notes in the backup could not be read. Nothing was changed."
import json, sys
kept_path, now_path = sys.argv[1:]
with open(kept_path, encoding="utf-8") as f:
    kept = json.load(f)
try:
    with open(now_path, encoding="utf-8") as f:
        now = [n for n in json.load(f)["notes"] if isinstance(n, dict) and n.get("id")]
except (OSError, ValueError, TypeError, KeyError):
    now = []
notes = {n["id"]: n for n in now}
for n in kept["notes"]:
    if n.get("id") and (n["id"] not in notes or (n.get("edited") or 0) >= (notes[n["id"]].get("edited") or 0)):
        notes[n["id"]] = n
kept["notes"] = list(notes.values())
with open(kept_path, "w", encoding="utf-8") as f:
    json.dump(kept, f, ensure_ascii=False, indent=1)
PY
    fi
    if ! put "$unpack/new"; then
        put "$unpack/old"
        fail "The backup could not be put back, so your settings were left as they were."
    fi
    [ -n "${EIDOS_NO_RESTART:-}" ] || tell_kde
}

delete() {
    file="${1:?backup file}"
    case "$(realpath "$file")" in
        "$folder"/*.tar.gz) rm -f "$file" ;;
        *) echo "Only backups in $folder are deleted" >&2; exit 1 ;;
    esac
}

command="${1:-}"; shift || true
case "$command" in
    create) create "$@" ;;
    list) list ;;
    restore) restore "$@" ;;
    delete) delete "$@" ;;
    *) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
