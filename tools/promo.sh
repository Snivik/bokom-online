#!/bin/sh
# Makes a film from a list of shots, see docs/films/README.md. Needs ffmpeg.
#   tools/promo.sh docs/films/upright.json                  the whole film
#   tools/promo.sh docs/films/upright.json stills [shot]    one picture from every camera, to look at first
#   tools/promo.sh docs/films/upright.json shot [shot...]   only these shots
#   tools/promo.sh docs/films/upright.json try [shot]       no picture, only where everybody is every half second
#   tools/promo.sh docs/films/upright.json join             puts the shots together again
# Everything lands in captures/<name of the list>/. JOBS=1 films one shot at a time.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
export GODOT
[ -f "$1" ] || { sed -n '2,8p' "$0"; exit 1; }
exec node tools/promo.mjs "$@"
