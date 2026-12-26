#!/usr/bin/env bash
# The equalizer's sound filter: ten bands in a small PipeWire process of its own.
#
#   equalizer.sh start VOLUME GAIN...   start it (VOLUME 0 to 1, ten GAINs in dB)
#   equalizer.sh set VOLUME GAIN...     change it while it runs
#   equalizer.sh stop                   take it out
#
# It is a WirePlumber "smart filter" (0.5 or newer): it goes in between the apps
# and whichever output is in use. The output and its volume stay the system's
# own, and when the filter stops the apps play straight to the output again.
# It runs as a user service, so a reload of Eidos is not heard.
set -euo pipefail
unit=eidos-equalizer
node=eidos_equalizer
bands=(31 62 125 250 500 1000 2000 4000 8000 16000)
conf="${XDG_RUNTIME_DIR:?}/eidos-equalizer.conf"
action="${1:-}"; shift || true

if [ "$action" = stop ]; then
    systemctl --user stop "$unit" 2>/dev/null || true
    rm -f "$conf"
    exit 0
fi

# Numbers only: they go into a configuration file.
[ "$#" -eq 11 ] || { echo "a volume and ten gains are needed" >&2; exit 2; }
for number in "$@"; do
    [[ "$number" =~ ^-?[0-9]+(\.[0-9]+)?$ ]] || { echo "not a number: $number" >&2; exit 2; }
done
volume="$1"; shift

if [ "$action" = set ]; then
    params="\"volume:Mult\" $volume"
    for i in "${!bands[@]}"; do params+=" \"band$i:Gain\" ${*:i+1:1}"; done
    # It answers with a page of text; a stuck one must not pile up.
    exec timeout 3 pw-cli set-param "$node" Props "{ params = [ $params ] }" >/dev/null
fi
[ "$action" = start ] || { echo "start, set or stop" >&2; exit 2; }

nodes="{ type = builtin label = linear name = volume control = { \"Mult\" = $volume \"Add\" = 0.0 } }"
links='{ output = "volume:Out" input = "band0:In" }'
for i in "${!bands[@]}"; do
    nodes+="
            { type = builtin label = bq_peaking name = band$i control = { \"Freq\" = ${bands[i]} \"Q\" = 1.4 \"Gain\" = ${*:i+1:1} } }"
    [ "$i" -eq 0 ] || links+="
            { output = \"band$((i - 1)):Out\" input = \"band$i:In\" }"
done
# EIDOS_EQ_TARGET: put it before this output only, for testing.
target=""
[ -z "${EIDOS_EQ_TARGET:-}" ] || target="filter.smart.target = { node.name = \"$EIDOS_EQ_TARGET\" }"
cat > "$conf" <<CONF
context.properties = { log.level = 2 }
context.spa-libs = {
    audio.convert.* = audioconvert/libspa-audioconvert
    support.* = support/libspa-support
}
context.modules = [
    { name = libpipewire-module-rt flags = [ ifexists nofail ] }
    { name = libpipewire-module-protocol-native }
    { name = libpipewire-module-client-node }
    { name = libpipewire-module-adapter }
    { name = libpipewire-module-filter-chain args = {
        node.description = "Eidos equalizer"
        media.name = "Eidos equalizer"
        filter.graph = {
            nodes = [
            $nodes
            ]
            links = [
            $links
            ]
        }
        audio.channels = 2
        audio.position = [ FL FR ]
        capture.props = {
            node.name = "$node"
            node.virtual = true
            media.class = Audio/Sink
            filter.smart = true
            filter.smart.name = "$node"
            $target
        }
        playback.props = {
            node.name = "$node.output"
            node.passive = true
        }
    } }
]
CONF
systemctl --user stop "$unit" 2>/dev/null || true
systemctl --user reset-failed "$unit" 2>/dev/null || true
# Comes back by itself when the sound system restarts.
exec systemd-run --user --quiet --collect --unit="$unit" --description="Eidos equalizer" \
    --property=Restart=always --property=RestartSec=2 -- pipewire -c "$conf"
