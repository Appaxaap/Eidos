#!/bin/bash
# Shows how much memory and processor the running Eidos uses.
#   bash scripts/measure.sh [seconds]    seconds to watch the processor (default 30)
# Memory is PSS: each shared library is counted once, split fairly between the
# programs using it, so it is what Eidos really costs (RSS counts shared parts in full).
secs="${1:-30}"
cg=$(systemctl --user show -p ControlGroup --value eidos.service 2>/dev/null)
main=$(systemctl --user show -p MainPID --value eidos.service 2>/dev/null)
if [ -z "$main" ] || [ "$main" = 0 ]; then echo "Eidos is not running (systemctl --user start eidos.service)."; exit 1; fi

pss() { awk '/^Pss:/{s+=$2} END{printf "%.1f", s/1024}' "/proc/$1/smaps_rollup" 2>/dev/null; }
rss() { awk '/^Rss:/{s+=$2} END{printf "%.0f", s/1024}' "/proc/$1/smaps_rollup" 2>/dev/null; }
cpu() { systemctl --user show -p CPUUsageNSec --value eidos.service; }

echo "Eidos resource check"
echo "--------------------------------------------"
printf "Running for        %s\n" "$(ps -o etime= -p "$main" | xargs)"
total=0
printf "%-18s %8s MB\n" "Shell (qs)" "$(pss "$main")"
total=$(pss "$main")
helpers=0
while read -r p; do
    [ "$p" = "$main" ] && continue
    helpers=$(awk -v a="$helpers" -v b="$(pss "$p")" 'BEGIN{print a+b}')
done < "/sys/fs/cgroup$cg/cgroup.procs"
printf "%-18s %8.1f MB\n" "Helpers" "$helpers"
printf "%-18s %8.1f MB   (PSS)\n" "Total memory" "$(awk -v a="$total" -v b="$helpers" 'BEGIN{print a+b}')"
printf "%-18s %8s MB   (RSS)\n" "Shell, RSS" "$(rss "$main")"
echo "--------------------------------------------"
echo "Watching the processor for ${secs} s, leave the computer alone..."
a=$(cpu); sleep "$secs"; b=$(cpu)
awk -v a="$a" -v b="$b" -v s="$secs" 'BEGIN{printf "%-18s %7.2f %%   of one core\n", "Processor (idle)", (b-a)/1e9/s*100}'
