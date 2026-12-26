#!/bin/sh
# What runs in a tab of the console: the user's own shell, after Eidos's
# welcome screen. Usage: console-shell.sh <welcome|plain>
shell=${SHELL:-/bin/sh}
[ "$1" = welcome ] || exec "$shell"

here=$(dirname "$(realpath "$0")")
python3 "$here/console-welcome.py" 2>/dev/null
# One greeting is enough: fish has its own by a known name, and any other start
# file can look at EIDOS_WELCOME.
export EIDOS_WELCOME=1
case ${shell##*/} in
    fish) exec "$shell" -C 'function fish_greeting; end' ;;
    *) exec "$shell" ;;
esac
