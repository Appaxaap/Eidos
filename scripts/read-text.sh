#!/usr/bin/env bash
# Copies the words in a picture to the clipboard and prints them:  read-text.sh picture.png
# Reads every language installed for Tesseract (tesseract-data-*), English first.
# Exit: 0 copied, 2 Tesseract is missing, 3 no words found.
set -euo pipefail
command -v tesseract >/dev/null || exit 2
languages="$(tesseract --list-langs 2>/dev/null | tail -n +2 | grep -vx osd | sed 's/^eng$/0eng/' | sort | sed 's/^0//' | paste -sd+)"
[ -n "$languages" ] || exit 2

# Screen text is small for Tesseract: enlarge it, and make dark pictures light.
# Screenshots carry a see-through layer; it goes first, or making the picture
# light would make it invisible as well.
read_in() {
    if command -v magick >/dev/null; then
        local turn=()
        [ "$(magick "$1" -alpha off -colorspace Gray -format '%[fx:mean<0.5?1:0]' info:)" = 1 ] && turn=(-negate)
        magick "$1" -alpha off -colorspace Gray -resize 300% "${turn[@]}" png:- | tesseract - - -l "$2" 2>/dev/null
    else
        tesseract "$1" - -l "$2" 2>/dev/null
    fi
}
words="$(read_in "$1" "$languages")"
# Other languages sometimes turn English words into their own letters. Unless
# most of what was read is in another script, English alone reads it better.
if [ "$languages" != eng ] && [[ "$languages" == eng* ]]; then
    other="$(printf '%s' "$words" | python3 -c 'import sys; t = [c for c in sys.stdin.read() if c.isalpha()]; print(int(100 * sum(not c.isascii() for c in t) / max(len(t), 1)))')"
    [ "$other" -lt 30 ] && words="$(read_in "$1" eng)"
fi
# Icons come out as stray marks ("- & 4"): drop lines without a word or a
# number of two or more characters, and runs of empty lines.
words="$(printf '%s' "$words" | tr -d '\f' | python3 -c '
import re, sys
lines = [l for l in sys.stdin.read().splitlines() if not l.strip() or re.search(r"[^\W_]{2}", l)]
print(re.sub(r"\n{3,}", "\n\n", "\n".join(lines)).strip())')"
[ -n "${words//[[:space:]]/}" ] || exit 3
printf '%s' "$words" | wl-copy
printf '%s' "$words"
