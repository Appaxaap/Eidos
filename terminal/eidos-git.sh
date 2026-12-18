#!/usr/bin/env bash
# Git details for the terminal, linked to GitHub (Ctrl+click to open).
#   eidos-git.sh          the pills for the prompt: folder, and git if there is any
#   eidos-git.sh log [n]  the last n commits, each one clickable
git() { command git --no-optional-locks "$@" 2>/dev/null; }
repo="$(git rev-parse --show-toplevel)"

branch="$(git symbolic-ref --short -q HEAD)"
remote="$(git config "branch.$branch.remote")"
# Only accept a GitHub owner/repository path with URL-safe characters. The
# remote is repository-controlled, and its contents go into a terminal OSC.
web="$(git remote get-url "${remote:-origin}" | sed -nE 's#^(https://([^@/]*@)?|ssh://git@|git@)github\.com[:/]([[:alnum:]_.-]+/[[:alnum:]_.-]+)(\.git)?$#https://github.com/\3#p')"
web="${web%.git}"

# Names and messages come from the repository: keep their control codes out.
clean() { printf '%s' "$1" | tr -d '\000-\037\177'; }
encode() { local s="${1//%/%25}"; s="${s//#/%23}"; printf '%s' "${s//\?/%3F}"; }
link() { # url text
    local url
    url="$(clean "$1")"
    # shellcheck disable=SC1003 # \e\\ is the escape sequence terminator, not a quote
    if [ -n "$web" ]; then printf '\e]8;;%s\e\\%s\e]8;;\e\\' "$url" "$2"; else printf '%s' "$2"; fi
}
colour() { printf '\e[%sm%s' "$1" "$2"; }
pill() { printf '\e[38;2;42;43;51m\e[48;2;42;43;51m%s\e[0m\e[38;2;42;43;51m\e[0m' "$1"; }
# "5 minutes ago" is long for a prompt: "5m ago".
short_age() { sed -E 's/ seconds?/s/; s/ minutes?/m/; s/ hours?/h/; s/ days?/d/; s/ weeks?/w/; s/ months?/mo/; s/ years?/y/g' <<<"$1"; }
on_github() { [ -n "$(git branch -r --contains "$1" | head -n1)" ]; }

# The folder: from the repository's name down, or from home; three levels at most.
if [ -n "$repo" ]; then inside="$(git rev-parse --show-prefix)"; folder="${repo##*/}/$inside"
else inside=""; folder="${PWD/#$HOME/\~}"; fi
folder="${folder%/}"
folder="$(clean "$(awk -F/ '{ s = $NF; for (i = NF - 1; i > 0 && i > NF - 3; i--) s = $i "/" s; print (s == "" ? "/" : s) }' <<<"$folder")")"

if [ "${1:-}" = log ]; then
    [ -n "$repo" ] || { echo "Not a git folder."; exit 0; }
    git log -n "${2:-15}" --format='%H%x09%h%x09%cr%x09%s' | while IFS=$'\t' read -r full short when subject; do
        if on_github "$full"; then mark=' '; id="$(link "$web/commit/$full" "$(colour 34 "$short ↗")")"
        else mark='•'; id="$(colour 33 "$short  ")"; fi
        printf '\e[33m%s\e[0m %s\e[0m  %s  \e[90m%s\e[0m\n' "$mark" "$id" "$(clean "$subject")" "$(short_age "$when")"
    done
    [ -n "$web" ] && printf '\n\e[90mCtrl+click a blue id to see its changes. • = not pushed yet.\e[0m\n'
    exit 0
fi

# One pill each: folder, branch, last commit. All open on GitHub with Ctrl+click.
if [ -z "$repo" ]; then printf '%s ' "$(pill "$(colour '1;34' "$folder")")"; exit 0; fi
place="$web"
[ -n "$inside" ] && [ -n "$branch" ] && place="$web/tree/$(encode "$branch")/$(encode "${inside%/}")"
row=("$(pill "$(link "$place" "$(colour '1;34' "$folder")")")")
if [ -n "$branch" ]; then
    row+=("$(pill "$(link "$web/tree/$(encode "$branch")" "$(colour 35 $''" $(clean "$branch")")")")")
else
    row+=("$(pill "$(colour 31 'no branch')")")
fi
read -r full short <<<"$(git log -1 --format='%H %h')"
if [ -n "$full" ]; then
    if on_github "$full"; then last="$(link "$web/commit/$full" "$(colour 39 "$short")")"
    else last="$(colour 33 "$short")"; fi
    row+=("$(pill "$last")")
fi

# What is not committed yet, only when there is something.
read -r files clash <<<"$(git status --porcelain | awk '/^(UU|AA|DD|AU|UA|DU|UD)/ { c++ } END { print NR, c+0 }')"
if [ "${files:-0}" -gt 0 ]; then
    read -r plus minus <<<"$(git diff HEAD --numstat | awk '{ p += $1; m += $2 } END { print p+0, m+0 }')"
    changes="$(colour 33 "$files changed")"
    [ "${clash:-0}" -gt 0 ] && changes="$(colour 31 "$clash conflict")  $changes"
    [ "${plus:-0}" -gt 0 ] && changes+="$(colour 32 " +$plus")"
    [ "${minus:-0}" -gt 0 ] && changes+="$(colour 31 " −$minus")"
    row+=("$(pill "$changes")")
fi

# How far this branch is from GitHub.
if read -r behind ahead <<<"$(git rev-list --left-right --count '@{upstream}...HEAD')" && [ -n "$ahead" ]; then
    [ "$ahead" -gt 0 ] && row+=("$(pill "$(colour 33 "↑$ahead")")")
    [ "$behind" -gt 0 ] && row+=("$(pill "$(link "$web/compare/$(git rev-parse HEAD)...$(encode "$branch")" "$(colour 31 "↓$behind")")")")
fi
# A side branch: all of its changes against the main one.
main="$(git symbolic-ref --short -q "refs/remotes/${remote:-origin}/HEAD")"; main="${main#*/}"
if [ -n "$web" ] && [ -n "$main" ] && [ -n "$branch" ] && [ "$branch" != "$main" ] && on_github HEAD; then
    row+=("$(pill "$(link "$web/compare/$(encode "$main")...$(encode "$branch")" "$(colour 36 "diff")")")")
fi

# Wrap in a narrow window: fish would cut the start off a line that is too long.
columns="$({ stty size </dev/tty | cut -d' ' -f2; } 2>/dev/null)"
used=0
for item in "${row[@]}"; do
    plain="$(sed -E 's/\x1b\]8;;[^\x1b]*\x1b\\//g; s/\x1b\[[0-9;]*m//g' <<<"$item")"
    if [ "$used" -gt 0 ] && [ $((used + ${#plain} + 1)) -ge "${columns:-100}" ]; then printf '\n'; used=0; fi
    printf '%s ' "$item"
    used=$((used + ${#plain} + 1))
done
