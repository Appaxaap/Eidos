#!/usr/bin/env bash
# The sound of a timer that has run out.
#
#   timer-sound.sh ring FILE SECONDS VOLUME   plays FILE over and over for that
#                    long; 0 plays it once, -1 goes on until it is stopped
#   timer-sound.sh add FILE FOLDER            keeps a copy of a sound of your own
#                    in FOLDER, at most three minutes of it; prints its path
set -uo pipefail

ring() {
    local file="$1" seconds="$2" volume="$3" began=$SECONDS left child=0 at fell=""
    trap 'kill "$child" 2>/dev/null; exit 0' TERM INT HUP
    while :; do
        # A sound that was deleted or cannot be played must not mean silence.
        [ -r "$file" ] || file="$(dirname "$(dirname "$(realpath "$0")")")/sounds/timer-clock.wav"
        left=$((seconds < 0 ? 86400 : seconds == 0 ? 180 : seconds - (SECONDS - began)))
        [ "$left" -gt 0 ] || break
        at=$EPOCHREALTIME
        timeout "$left" pw-play --volume "$volume" "$file" 2>/dev/null &
        child=$!
        wait "$child"
        [ $? -ne 1 ] || { [ -n "$fell" ] || file=""; fell=1; sleep 1; }
        [ "$seconds" -ne 0 ] || [ -z "$file" ] || break
        # Never faster than twice a second, however short the sound.
        [ $(((${EPOCHREALTIME/[.,]/} - ${at/[.,]/}) / 1000)) -ge 500 ] || sleep 0.5
        sleep 0.25 & child=$!
        wait "$child"
    done
}

add() {
    local file="$1" folder="$2" name out n=2
    mkdir -p "$folder" || exit 1
    name="$(basename "$file")"; name="${name%.*}"
    name="$(printf '%s' "$name" | tr -d '|/\\\n' | cut -c1-60)"
    out="$folder/$name.ogg"
    while [ -e "$out" ]; do out="$folder/$name $n.ogg"; n=$((n + 1)); done
    if command -v ffmpeg >/dev/null; then
        # Only the sound (songs carry a picture), as loud as the other alarms.
        if ! ffmpeg -nostdin -v error -i "file:$file" -map 0:a:0 -t 180 -af loudnorm=I=-14:TP=-1 -ar 48000 -ac 2 -c:a libvorbis -q:a 5 -map_metadata -1 "file:$out" 2>/dev/null; then
            rm -f "$out"; echo "This file has no sound that can be played" >&2; exit 1
        fi
    else
        case "${file,,}" in
            *.wav | *.ogg | *.oga | *.flac | *.mp3) out="${out%.ogg}.${file##*.}"; cp -- "$file" "$out" || exit 1 ;;
            *) echo "This kind of file needs ffmpeg" >&2; exit 1 ;;
        esac
    fi
    echo "$out"
}

case "${1:-}" in
    ring) ring "${2:?file}" "${3:?seconds}" "${4:-1}" ;;
    add) add "${2:?file}" "${3:?folder}" ;;
    *) sed -n '2,8p' "$0"; exit 1 ;;
esac
