#!/bin/sh
# How strong each part of one app's sound is, for the music player's bars.
# Usage: spectrum.sh <the stream's PipeWire serial> <how many bars>
# Prints a line of numbers, 0 to 100, thirty times a second. Needs cava.
dir=${XDG_RUNTIME_DIR:?}
command -v cava >/dev/null || exit 3
cat > "$dir/eidos-spectrum.conf" <<E
[general]
framerate=30
bars=$2
lower_cutoff_freq=45
higher_cutoff_freq=14000
[input]
method=pipewire
source=$1
[output]
method=raw
raw_target=/dev/stdout
data_format=ascii
ascii_max_range=100
channels=mono
mono_option=average
E
exec cava -p "$dir/eidos-spectrum.conf"
