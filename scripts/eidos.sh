#!/usr/bin/env bash
# Usage: eidos.sh <notch function>. Starts the shell first if it isn't running.
root="$(dirname "$(dirname "$(realpath "$0")")")"
qs -p "$root" ipc call notch "$1" >/dev/null 2>&1 && exit 0
qs -p "$root" -d >/dev/null 2>&1
for _ in {1..20}; do
    sleep 0.25
    qs -p "$root" ipc call notch "$1" >/dev/null 2>&1 && exit 0
done
exit 1
