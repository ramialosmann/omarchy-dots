#!/usr/bin/env bash
# from-zedge.sh <sound id> <out.wav>: fetch a sound from its Zedge page, then trim it and level its loudness.
# These have no open licence, so they are not in this repo.
set -euo pipefail
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
url=$(curl -fsSL --max-time 20 -A 'Mozilla/5.0' "https://www.zedge.net/notification-sounds/$1" | grep -oE 'https://[^"\\ ]+\.mp3[^"\\ ]*' | head -1 | sed 's/&amp;/\&/g')
curl -fsSL --max-time 20 -A 'Mozilla/5.0' "$url" -o "$t/in"

peak() { ffmpeg -hide_banner -i "$1" -ac 1 -af "${2:-}volumedetect" -f null - 2>&1 | sed -nE 's/.*max_volume: (-?[0-9.]+) dB/\1/p'; }
trim='silenceremove=start_periods=1:start_threshold=-45dB:detection=peak'
# Mono, no silence at either end, at most 0.95 s.
ffmpeg -v error -y -i "$t/in" -ac 1 -ar 48000 -af "highpass=f=50,volume=$(peak "$t/in" highpass=f=50, | awk '{print -$1-1}')dB,$trim,areverse,$trim,areverse,atrim=end=0.95" -c:a pcm_f32le "$t/a.wav"
# -30 LUFS at its loudest moment, peak at most -6 dB, short fade out.
loud=$(ffmpeg -hide_banner -i "$t/a.wav" -af "adelay=500,apad=pad_dur=0.5,ebur128=peak=sample" -f null - 2>&1 | grep -oE ' M: *-?[0-9.]+' | awk '{v=$2; if(v=="")next; if(m==""||v>m)m=v}END{print m}')
gain=$(awk -v m="$loud" -v p="$(peak "$t/a.wav")" 'BEGIN{g=-30-m; if(p+g>-6)g=-6-p; print g}')
length=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$t/a.wav")
fade=$(awk "BEGIN{x=$length*0.25; if(x>0.12)x=0.12; print x}")
ffmpeg -v error -y -i "$t/a.wav" -af "volume=${gain}dB,afade=t=out:st=$(awk "BEGIN{print $length-$fade}"):d=$fade" -c:a pcm_s16le -fflags +bitexact "$2"
