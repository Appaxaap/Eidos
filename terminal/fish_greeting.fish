function fish_greeting
    set -l art \
        '    _______     __' \
        '   / ____(_)___/ /___  _____' \
        '  / __/ / / __  / __ \/ ___/' \
        ' / /___/ / /_/ / /_/ (__  )' \
        '/_____/_/\__,_/\____/____/'
    if test "$COLUMNS" -ge 36
        set_color blue
        printf '  %s\n' $art
    end

    # Everything is read from files where possible, so a new pane stays quick.
    set -l distro (string replace -rf '^PRETTY_NAME="?([^"]*)"?$' '$1' < /etc/os-release)
    set -l up (math -s0 (string split ' ' < /proc/uptime)[1] / 60)
    set -l plasma /var/lib/pacman/local/plasma-workspace-*
    set plasma (string replace -rf '.*/plasma-workspace-([0-9.]+)-.*' '$1' -- $plasma)
    set -l packages /var/lib/pacman/local/*/
    set -l flatpaks /var/lib/flatpak/app/* ~/.local/share/flatpak/app/*
    set -l cpu (string replace -rf '^model name\s*: ' '' < /proc/cpuinfo)[1]
    set cpu (string replace -ra '\(R\)|\(TM\)|11th Gen |\d+th Gen | CPU| @.*' '' $cpu)
    # The name in square brackets, e.g. "GeForce RTX 2050".
    set -l gpu (lspci 2>/dev/null | string match -r 'VGA|3D.*' --entire | string replace -rf '.*\[(.*)\].*' '$1')
    set -l mem (awk '/MemTotal/ {t=$2} /MemAvailable/ {a=$2} END {printf "%.1f / %.1f GiB", (t-a)/1048576, t/1048576}' /proc/meminfo)
    set -l disk (df -h --output=used,size,avail,pcent / | tail -n1 | string trim | string split -n ' ')
    set -l battery /sys/class/power_supply/BAT*

    set -l rows \
        "system:$distro" \
        "kernel:"(uname -r) \
        "desktop:$XDG_CURRENT_DESKTOP $plasma, $XDG_SESSION_TYPE" \
        "shell:fish $version"
    set -q TERM_PROGRAM; and set -a rows "terminal:$TERM_PROGRAM"
    set -a rows "packages:"(count $packages)" pacman, "(count $flatpaks)" flatpak" "cpu:$cpu"
    for card in $gpu
        set -a rows "gpu:$card"
    end
    set -a rows "memory:$mem" "disk:$disk[1] / $disk[2], $disk[3] free"
    if set -q battery[1]
        set -a rows "battery:"(cat $battery[1]/capacity)"%, "(string lower < $battery[1]/status)
    end
    set -a rows "uptime:"(math -s0 $up / 60)"h "(math $up % 60)"m"

    echo
    for row in $rows
        set -l part (string split -m1 : -- $row)
        set_color brblack
        printf '  %-10s' $part[1]
        # A nearly full disk is worth noticing.
        if test $part[1] = disk; and test (string trim -c % $disk[4]) -ge 90
            set_color red
        else
            set_color normal
        end
        # Keep long values on one line in narrow panes.
        string shorten -m (math "max(10, $COLUMNS - 13)") -- $part[2]
    end

    echo
    printf '  '
    for color in red yellow green cyan blue magenta white brblack
        set_color $color
        printf '● '
    end
    set_color normal
    echo
    echo
end
