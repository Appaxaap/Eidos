#!/usr/bin/env bash
# Eidos backups, for Settings > Backup.
#
#   backup.sh create STATE [LABEL]   make one; prints its path
#   backup.sh list                   one line each: path|bytes|unix time
#   backup.sh restore STATE FILE     backs up first, puts FILE back, restarts Eidos
#   backup.sh delete FILE
#
# STATE is Eidos's state folder (Quickshell's statePath): settings, saved
# notifications, weather, custom tile pictures.
#
# A backup holds everything that makes Eidos yours:
#   program/    Eidos itself (this folder, without its backups or .bak files)
#   state/      STATE
#   colours/    ~/.local/state/eidos  (saved custom colours)
#   clipboard/  ~/.local/share/eidos  (clipboard history)
# Each part is stored under its own name, not where it sat, so a backup
# restores onto another computer or user too.
set -uo pipefail

program="$(dirname "$(dirname "$(realpath "$0")")")"
folder="$program/backups"
colours="${XDG_STATE_HOME:-$HOME/.local/state}/eidos"
clipboard="${XDG_DATA_HOME:-$HOME/.local/share}/eidos"

# Where each part lives, by its name in the backup.
place() {
    case "$1" in
        program) echo "$program" ;;
        state) echo "$state" ;;
        colours) echo "$colours" ;;
        clipboard) echo "$clipboard" ;;
    esac
}

create() {
    state="${1:?state folder}"; label="${2:-}"
    mkdir -p "$folder" || exit 1
    name="Eidos backup $(date '+%Y-%m-%d %H-%M-%S')${label:+ - $label}.tar.gz"
    stage="$(mktemp -d)" || exit 1
    trap 'rm -rf "$stage"' EXIT
    parts=()
    for part in program state colours clipboard; do
        from="$(place "$part")"
        [ -d "$from" ] || continue
        ln -s "$from" "$stage/$part"
        parts+=("$part")   # -h below: stored as what the link points to
    done
    # Where things were, so a restore elsewhere can point settings at the new places.
    printf 'Eidos backup\nmade %s\nfrom %s\nstate %s\n' "$(date -Iseconds)" "$program" "$(realpath "$state")" > "$stage/eidos-backup.txt"
    tar -czhf "$folder/$name.part" -C "$stage" \
        --exclude='program/backups' --exclude='*.bak*' --exclude='program/zz-*' --exclude='__pycache__' \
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

restore() {
    state="${1:?state folder}"; file="${2:?backup file}"
    [ -f "$file" ] || { echo "No such backup: $file" >&2; exit 1; }
    tar -tzf "$file" eidos-backup.txt >/dev/null 2>&1 || { echo "Not an Eidos backup: $file" >&2; exit 1; }
    # Whatever is there now is kept first, so a restore can be undone.
    create "$state" "before restore" >/dev/null || exit 1
    unpack="$(mktemp -d)" || exit 1
    trap 'rm -rf "$unpack"' EXIT
    tar -xzf "$file" -C "$unpack" || exit 1
    for part in program state colours clipboard; do
        [ -d "$unpack/$part" ] || continue
        to="$(place "$part")"
        mkdir -p "$to"
        cp -a "$unpack/$part/." "$to/" || exit 1
    done
    # Pictures are kept in the state folder and settings name them by full
    # path. Restored as another user or on another computer, that folder is
    # somewhere else: the settings are pointed at it.
    was="$(sed -n 's/^state //p' "$unpack/eidos-backup.txt")"
    now="$(realpath "$state")"
    if [ -n "$was" ] && [ "$was" != "$now" ]; then
        for f in "$now"/settings.json "$now"/notifications.json; do
            [ -f "$f" ] && python3 -c 'import sys; p, a, b = sys.argv[1:]; t = open(p).read(); open(p, "w").write(t.replace(a, b))' "$f" "$was" "$now"
        done
    fi
    # Eidos reads its settings as it starts, so it starts again.
    # (EIDOS_NO_RESTART=1 leaves it running, for trying this out.)
    if [ -z "${EIDOS_NO_RESTART:-}" ] && systemctl --user is-active --quiet eidos.service; then
        systemctl --user restart eidos.service
    fi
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
