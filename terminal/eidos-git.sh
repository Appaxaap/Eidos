#!/usr/bin/env bash
# Git details for the terminal, linked to GitHub (Ctrl+click to open).
#   eidos-git.sh          the pills for the prompt
#   eidos-git.sh log [n]  the last n commits, each one clickable
git() { command git --no-optional-locks "$@" 2>/dev/null; }
[ "$(git rev-parse --is-inside-work-tree)" = true ] || exit 0

branch="$(git symbolic-ref --short -q HEAD)"
remote="$(git config "branch.$branch.remote")"
web="$(git remote get-url "${remote:-origin}" | sed -nE 's#^(https://([^@/]*@)?|ssh://git@|git@)github\.com[:/]([^/]+/[^/]+)$#https://github.com/\3#p')"
web="${web%.git}"

# Names and messages come from the repository: keep their control codes out.
clean() { printf '%s' "$1" | tr -d '\000-\037\177'; }
encode() { local s="${1//%/%25}"; s="${s//#/%23}"; printf '%s' "${s//\?/%3F}"; }
link() { # url text
    if [ -n "$web" ]; then printf '\e]8;;%s\e\\%s\e]8;;\e\\' "$1" "$2"; else printf '%s' "$2"; fi
}
colour() { printf '\e[%sm%s' "$1" "$2"; }
pill() { printf '\e[38;2;42;43;51m\e[48;2;42;43;51m%s\e[0m\e[38;2;42;43;51m\e[0m' "$1"; }
# "5 minutes ago" is long for a prompt: "5m ago".
short_age() { sed -E 's/ seconds?/s/; s/ minutes?/m/; s/ hours?/h/; s/ days?/d/; s/ weeks?/w/; s/ months?/mo/; s/ years?/y/g' <<<"$1"; }
on_github() { [ -n "$(git branch -r --contains "$1" | head -n1)" ]; }

if [ "${1:-}" = log ]; then
    git log -n "${2:-15}" --format='%H%x09%h%x09%cr%x09%s' | while IFS=$'\t' read -r full short when subject; do
        if on_github "$full"; then mark=' '; id="$(link "$web/commit/$full" "$(colour 34 "$short ↗")")"
        else mark='•'; id="$(colour 33 "$short  ")"; fi
        printf '\e[33m%s\e[0m %s\e[0m  %s  \e[90m%s\e[0m\n' "$mark" "$id" "$(clean "$subject")" "$(short_age "$when")"
    done
    [ -n "$web" ] && printf '\n\e[90mCtrl+click a blue id to see its changes. • = not pushed yet.\e[0m\n'
    exit 0
fi

row=()
[ -n "$web" ] && row+=("$(pill "$(link "$web" "$(colour 36 "$(clean "${web#https://github.com/}") ↗")")")")
if [ -n "$branch" ]; then
    row+=("$(pill "$(link "$web/tree/$(encode "$branch")" "$(colour 35 $''" $(clean "$branch")")")")")
else
    row+=("$(pill "$(colour 31 'no branch')")")
fi

# What is not committed yet.
read -r staged edited new clash <<<"$(git status --porcelain | awk '
    /^\?\?/ { n++; next } /^(UU|AA|DD|AU|UA|DU|UD)/ { c++; next }
    { if (substr($0,1,1) != " ") s++; if (substr($0,2,1) != " ") e++ }
    END { print s+0, e+0, n+0, c+0 }')"
changes=""
[ "${clash:-0}" -gt 0 ] && changes+="$(colour 31 "$clash conflict")  "
[ "${staged:-0}" -gt 0 ] && changes+="$(colour 32 "$staged staged")  "
[ "${edited:-0}" -gt 0 ] && changes+="$(colour 33 "$edited changed")  "
[ "${new:-0}" -gt 0 ] && changes+="$(colour 36 "$new new")  "
read -r plus minus <<<"$(git diff HEAD --numstat | awk '{ p += $1; m += $2 } END { print p+0, m+0 }')"
[ "${plus:-0}" -gt 0 ] && changes+="$(colour 32 "+$plus") "
[ "${minus:-0}" -gt 0 ] && changes+="$(colour 31 "−$minus")"
changes="${changes%"${changes##*[! ]}"}"
[ -n "$changes" ] && row+=("$(pill "$changes")")

# How far this branch is from GitHub.
if read -r behind ahead <<<"$(git rev-list --left-right --count '@{upstream}...HEAD')" && [ -n "$ahead" ]; then
    [ "$ahead" -gt 0 ] && row+=("$(pill "$(colour 33 "↑$ahead to push")")")
    [ "$behind" -gt 0 ] && row+=("$(pill "$(link "$web/compare/$(git rev-parse HEAD)...$(encode "$branch")" "$(colour 31 "↓$behind to pull ↗")")")")
fi
# A side branch: all of its changes against the main one.
main="$(git symbolic-ref --short -q "refs/remotes/${remote:-origin}/HEAD")"; main="${main#*/}"
if [ -n "$web" ] && [ -n "$main" ] && [ -n "$branch" ] && [ "$branch" != "$main" ] && on_github HEAD; then
    row+=("$(pill "$(link "$web/compare/$(encode "$main")...$(encode "$branch")" "$(colour 34 "diff with $(clean "$main") ↗")")")")
fi
printf '%s ' "${row[@]}"

# The last commit.
IFS=$'\t' read -r full short when subject <<<"$(git log -1 --format='%H%x09%h%x09%cr%x09%s')"
if [ -n "$full" ]; then
    subject="$(clean "$subject")"
    [ "${#subject}" -gt 48 ] && subject="${subject:0:47}…"
    if on_github "$full"; then
        last="$(link "$web/commit/$full" "$(colour 34 "$short ↗")$(colour 39 "  $subject")")"
    else
        last="$(colour 33 "$short")$(colour 39 "  $subject")"
    fi
    # No pill behind it: two filled rows would touch each other.
    printf '\n %s\e[0m' "$last$(colour 90 "  $(short_age "$when")")"
fi
