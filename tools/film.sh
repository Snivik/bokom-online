#!/bin/sh
# Films the game being driven, with its sound: for what a picture cannot show. Writes captures/name.mp4. Needs ffmpeg.
#   tools/film.sh lever 0/0/-14/-34,3/1/-14/-34,9/0.3/0/-4,13/0/0/0
# Each item is second/gas/yaw/pitch, and a fifth part for the handbrake or a key, see game/tests/film.gd. CAR=tvaa and MAP=cats pick others; HEAR=inside leaves only
# that kind of sound, see game/music/volumes.gd.
#   tools/film.sh fight race/ring/60/25      a race of a gathering, see game/tests/film_race.gd
#   MAP=cats tools/film.sh pack pack/900,0/1/15/1,8/2/12/-2      a pack of snow ploughs from a car behind it, see game/tests/film_pack.gd
#   MAP=rublevka tools/film.sh ram motorcade/0/3/10/30    somebody tries to get past a motorcade, see game/tests/film_motorcade.gd
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
[ -n "$2" ] || { sed -n '2,8p' "$0"; exit 1; }
mkdir -p captures
case $2 in race/*) script=film_race ;; pack/*) script=film_pack ;; motorcade/*) script=film_motorcade ;; *) script=film ;; esac
raw="$PWD/captures/$1.avi"
said=$("$GODOT" --path game --windowed --resolution "${SIZE:-1280x720}" --disable-vsync --fixed-fps 60 --write-movie "$raw" -s res://tests/$script.gd -- "$2" "--map=${MAP:-estate}" "--car=${CAR:-ore}" ${HEAR:+"--hear=$HEAR"} 2>&1)
echo "$said" | grep -E 'SCRIPT ERROR|ERROR: [^0-9]|film begins'
from=$(echo "$said" | sed -n 's/film begins at frame //p')
[ -n "$from" ] || exit 1
[ -n "$RAW" ] && exit 0 # leaves the film as it is, for cutting
ffmpeg -loglevel error -y -ss "$(awk "BEGIN { print $from / 60 + 0.1 }")" -i "$raw" -c:v libx264 -crf ${CRF:-21} -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 160k "captures/$1.mp4" && rm "$raw" && ls -l "captures/$1.mp4"
