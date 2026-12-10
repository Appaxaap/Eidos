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
turn=()
if command -v magick >/dev/null; then
    [ "$(magick "$1" -alpha off -colorspace Gray -format '%[fx:mean<0.5?1:0]' info:)" = 1 ] && turn=(-negate)
    words="$(magick "$1" -alpha off -colorspace Gray -resize 300% "${turn[@]}" png:- | tesseract - - -l "$languages" 2>/dev/null)"
else
    words="$(tesseract "$1" - -l "$languages" 2>/dev/null)"
fi
words="$(printf '%s' "$words" | tr -d '\f')"
[ -n "${words//[[:space:]]/}" ] || exit 3
printf '%s' "$words" | wl-copy
printf '%s' "$words"
