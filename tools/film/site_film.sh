#!/usr/bin/env bash
# Puts the shots of docs/films/site.json together for the website: no sound, hard cuts, every second picture of the 60 filmed. (Laying two over each
# other doubled every letter and number plate that passes close by.) Writes site/files/film-{big,small}.{webm,mp4} and the stills shown before them, taken at second STILL. Needs ffmpeg with SVT-AV1.
#   tools/promo.sh docs/films/site.json <every shot>   and then   tools/film/site_film.sh
cd "$(dirname "$0")/../.." || exit 1
here=captures/site out=site/files
node -e '
const l = JSON.parse(require("fs").readFileSync("docs/films/site.json")), {execFileSync} = require("child_process")
const ins = [], parts = []
l.shots.forEach((s, i) => { // 48 pictures were filmed before and after each shot
	const long = Math.round(s.cuts.reduce((sum, c) => sum + c.for, 0) * 60)
	ins.push("-i", `captures/site/${s.name}.mp4`)
	parts.push(`[${i}:v]trim=start_frame=48:end_frame=${48 + long},setpts=PTS-STARTPTS,fps=30:round=down[v${i}]`)
})
execFileSync("ffmpeg", ["-v", "error", "-y", ...ins, "-filter_complex", `${parts.join(";")};${parts.map((_, i) => `[v${i}]`).join("")}concat=n=${parts.length}[v]`, "-map", "[v]", "-an", "-c:v", "libx264", "-preset", "veryfast", "-crf", "8", "captures/site/joined.mkv"], {stdio: "inherit"})
' || exit 1
all=$here/joined.mkv
mp4() { # name, filter, kilobits
	for pass in 1 2; do
		if [ $pass = 1 ]; then to="-f null /dev/null"; else to="-movflags +faststart $out/film-$1.mp4"; fi
		ffmpeg -v error -y -i $all -vf "$2" -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -b:v $3k -maxrate $(($3 * 2))k -bufsize $(($3 * 3))k -pass $pass -passlogfile $here/$1 -an $to
	done
}
webm() { SVT_LOG=1 ffmpeg -v error -y -i $all -vf "$2" -c:v libsvtav1 -preset 5 -svtav1-params "lp=4:film-grain=6" -pix_fmt yuv420p -b:v $3k -g 150 -an $out/film-$1.webm; }
mp4 big null ${BIG:-2450} & mp4 small scale=-2:576:flags=lanczos ${SMALL:-920} & wait
webm big null ${BIG_AV1:-2000}; webm small scale=-2:720:flags=lanczos ${SMALL_AV1:-700}
ffmpeg -v error -y -ss ${STILL:-8} -i $all -frames:v 1 -q:v 4 $out/still-big.jpg
ffmpeg -v error -y -ss ${STILL:-8} -i $all -frames:v 1 -vf scale=-2:720 -q:v 5 $out/still-small.jpg
ls -l $out/film-* $out/still-* | awk '{print $5, $9}'
