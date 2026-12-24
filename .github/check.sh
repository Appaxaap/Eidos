#!/usr/bin/env bash
# The checks CI runs on every push. Run it locally the same way:
#   bash .github/check.sh
# Needs shellcheck, python3 and qmllint (Qt 6) with Quickshell installed.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
failed=0
step() { printf '\n== %s\n' "$1"; }

step "Shell syntax"
mapfile -t shells < <(git ls-files '*.sh')
for f in "${shells[@]}"; do bash -n "$f" || failed=1; done

step "shellcheck"
shellcheck "${shells[@]}" || failed=1

step "Python syntax"
mapfile -t pythons < <(git ls-files '*.py')
python3 - "${pythons[@]}" <<'PY' || failed=1
import ast, sys
for path in sys.argv[1:]:
    ast.parse(open(path, encoding="utf-8").read(), path)
PY

step "Calendar reader"
python3 -B .github/test-meetings.py || failed=1

step "qmllint"
# The project has known warnings (COD-255). This stops new ones: when warnings
# get fixed, lower the number to the new count, never raise it. It is counted in
# CI's Arch container; another Qt version can give a slightly different count.
max_warnings=293
qmllint=$(command -v qmllint6 || command -v qmllint || echo /usr/lib/qt6/bin/qmllint)
# The KWin script cannot be linted: its org.kde.kwin module only exists inside KWin.
mapfile -t qmls < <(git ls-files '*.qml' ':!:scripts/tiling/main.qml')
log=$(mktemp)
"$qmllint" "${qmls[@]}" > "$log" 2>&1 || { cat "$log"; echo "qmllint stopped with an error"; failed=1; }
count=$(grep -c '^Warning' "$log")
errors=$(grep -c '^Error' "$log")
grep '^Error' "$log"
echo "$count warnings (at most $max_warnings allowed), $errors errors"
if [ "$count" -gt "$max_warnings" ] || [ "$errors" -gt 0 ]; then
    echo "Run qmllint on the files you changed and fix the new warnings."
    failed=1
fi
rm -f "$log"

[ "$failed" -eq 0 ] && printf '\nAll checks passed.\n'
exit "$failed"
