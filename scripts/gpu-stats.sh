#!/bin/bash
# Prints the graphics card's readings, one line every $1 seconds:
#   busy %, temperature, memory used MiB, memory total MiB, watts, fan %, MHz
# A reading the card does not give is left as text or empty. Ends at once when
# there is no card it can read.
every=${1:-2}
if command -v nvidia-smi >/dev/null && nvidia-smi -L >/dev/null 2>&1; then
    exec nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,fan.speed,clocks.gr \
        --format=csv,noheader,nounits -i 0 -lms $((every * 1000))
fi
# AMD keeps the same readings in files.
for card in /sys/class/drm/card[0-9]/device; do
    [ -r "$card/gpu_busy_percent" ] || continue
    heat=$(echo "$card"/hwmon/hwmon*)
    get() { local v; v=$(cat "$1" 2>/dev/null); [ -n "$v" ] && echo $((v / $2)); }
    while :; do
        most=$(get "$heat/pwm1_max" 1); fan=$(get "$heat/pwm1" 1)
        watts=$(get "$heat/power1_average" 1000000)
        echo "$(get "$card/gpu_busy_percent" 1),$(get "$heat/temp1_input" 1000),$(get "$card/mem_info_vram_used" 1048576),$(get "$card/mem_info_vram_total" 1048576),${watts:-$(get "$heat/power1_input" 1000000)},${fan:+$((fan * 100 / ${most:-255}))},$(get "$heat/freq1_input" 1000000)"
        sleep "$every"
    done
done
