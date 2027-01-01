// Runs the shots of a film side by side and joins them. See tools/promo.sh.
import {spawn, spawnSync, execFileSync} from "node:child_process"
import {existsSync, mkdirSync, readFileSync, rmSync, statSync, writeFileSync} from "node:fs"
import {basename, resolve} from "node:path"
import {WAYS, swings} from "./film/joins.mjs"
import {mix} from "./film/mix.mjs"

const [file, what = "all", ...some] = process.argv.slice(2)
const list = JSON.parse(readFileSync(file, "utf8"))
const smaller = Number(process.env.SMALLER ?? 1) // 2: half as wide and high, to try things out, in a folder of its own
const folder = resolve("captures", basename(file, ".json") + (smaller === 1 ? "" : "_small"))
mkdirSync(folder, {recursive: true})

// Everything is counted in pictures, 60 a second. A film cut to music counts in beats: "beats" in a cut instead of "for". Rounded from
// the beginning of the film, so that no cut drifts away from the song.
const LEAD = 48 // pictures filmed before the first and after the last of every shot, for the way from one into the next
const beat = 60 / (list.music?.bpm ?? 60)
list.lead = LEAD
let gone = 0
for (const shot of list.shots) {
	shot.starts = Math.round(gone * 60)
	for (const cut of shot.cuts) {
		cut.starts = Math.round(gone * 60)
		gone += list.music ? cut.beats * beat : cut.for
		cut.long = Math.round(gone * 60) - cut.starts
		cut.for = cut.long / 60
	}
	shot.long = Math.round(gone * 60) - shot.starts
	shot.lead = shot.word ? 0 : LEAD
}
const cuts = list.shots.flatMap((shot) => shot.cuts.map((cut) => Object.assign(cut, {shot})))
cuts.forEach((cut, k) => { // "into": how the picture before becomes this one, as ["whip", "right"] or {"how": "flash", "before": 3}
	const told = Array.isArray(cut.into) ? {how: cut.into[0], way: cut.into[1], much: cut.into[2]} : cut.into ?? {how: "hard"}
	cut.into = {...WAYS[told.how], ...told}
	const [leaves, comes] = swings([cut.into.how, cut.into.way, cut.into.much])
	if (leaves && k) [cuts[k - 1].leaves, cut.comes] = [leaves, comes]
})
list.size = list.size.map((long) => long / smaller)
const told = `${folder}/counted.json`
writeFileSync(told, JSON.stringify(list, (key, value) => key === "shot" ? undefined : value))
const jobs = Number(process.env.JOBS ?? 3)
const wrong = /SCRIPT ERROR|Parse Error|ERROR: [^0-9]|film begins|^at |^\s+at: .*\.gd/

const ffmpeg = (...args) => execFileSync("ffmpeg", ["-loglevel", "error", "-y", ...args], {stdio: ["ignore", "inherit", "inherit"]})

/** One shot: the picture goes straight to ffmpeg, Godot's own film of an empty little window carries the sound. */
function film(shot, how) {
	const stills = how !== "film"
	const out = `${folder}/${shot.name}`
	if (shot.word) return stills && how !== "stills" ? null : title(shot, out, stills)
	const args = ["--path", "game", "--windowed", "--resolution", "320x180", "--disable-vsync", "--fixed-fps", "60"]
	if (!stills) args.push("--write-movie", `${out}.avi`)
	args.push("-s", "res://tests/promo.gd", "--", told, shot.name, out, how, `--car=${shot.car ?? "ore"}`)
	return new Promise((done) => {
		let said = ""
		const run = spawn(process.env.GODOT ?? "godot", args)
		for (const from of [run.stdout, run.stderr]) from.on("data", (more) => {
			said += more
			if (/SCRIPT ERROR|Failed to load script/.test(said)) setTimeout(() => run.kill(), 1500) // it would wait for ever
		})
		run.on("close", () => {
			console.log(`${shot.name}\n${said.split("\n").filter((line) => wrong.test(line)).map((line) => "   " + line).join("\n")}`)
			const from = said.match(/film begins at frame (\d+)/)?.[1]
			if (!stills && from) {
				// after a change of camera the game draws a few pictures more than the film takes: their sound goes
				const waits = [...said.matchAll(/film waits at frame (\d+)/g)].map((one) => one[1] - from)
				const keep = waits.map((at) => `not(between(t,${(at / 60).toFixed(5)},${((at + 1) / 60 - 0.00001).toFixed(5)}))`).join("*") || "1"
				ffmpeg("-ss", String(from / 60), "-i", `${out}.avi`, "-vn", "-ac", "2", "-ar", "48000", "-af", `asetnsamples=n=80:p=0,aselect='${keep}',asetpts=N/SR/TB,apad,atrim=0:${(shot.long + 2 * LEAD) / 60}`, `${out}.wav`)
				rmSync(`${out}.avi`)
			}
			done()
		})
	})
}

/** The name of the game in chrome. It has no sound of its own. */
function title(shot, out, still) {
	const args = ["-b", "--factory-startup", "--python-exit-code", "1", "-P", "tools/film/title.py", "--", shot.word, out, String(shot.long), ...list.size.map(String), still ? "still" : "film", ...(shot.hit ? [String(shot.hit * beat)] : [])]
	return new Promise((done) => {
		const run = spawn(process.env.BLENDER ?? "blender", args)
		let said = ""
		for (const from of [run.stdout, run.stderr]) from.on("data", (more) => said += more)
		run.on("close", (code) => {
			console.log(shot.name, code ? said.split("\n").slice(-12).join("\n") : "")
			if (!still && !code) {
				ffmpeg("-framerate", "60", "-i", `${out}_%04d.png`, "-c:v", "libx264", "-preset", "veryfast", "-crf", "12", "-pix_fmt", "yuv420p", `${out}.mp4`)
				ffmpeg("-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo", "-t", String(shot.long / 60), `${out}.wav`)
				for (let k = 0; existsSync(`${out}_${String(k).padStart(4, "0")}.png`); k++) rmSync(`${out}_${String(k).padStart(4, "0")}.png`)
			}
			done()
		})
	})
}

async function films(shots, how) {
	const left = [...shots]
	await Promise.all(Array.from({length: Math.min(jobs, left.length)}, async () => {
		while (left.length) await film(left.shift(), how)
	}))
}

/** How loud a recording is, in LUFS. */
function loudness(file, ...from) {
	const told = spawnSync("ffmpeg", ["-hide_banner", "-nostats", ...from, "-i", file, "-map", "a", "-af", "ebur128", "-f", "null", "-"], {encoding: "utf8"}).stderr
	const said = [...told.matchAll(/ I:\s+(-?[\d.]+) LUFS/g)].at(-1)
	return said ? Math.max(Number(said[1]), -50) : -50
}

/** All pictures: the shots as they are, and the ways between them, each drawn by a program of its own. */
async function pictures(there, file) {
	const shown = cuts.filter((cut) => there.includes(cut.shot))
	const ways = shown.map((cut, k) => ({cut, last: shown[k - 1]})).filter(({cut, last}) => last && cut.into.before + cut.into.after)
	const lens = (cut, end) => {
		const told = cut.lens ?? (cut.from === "seat" ? 84 : 40)
		return Array.isArray(told) ? told.at(end)[1] : told
	}
	const side = (cut, at) => ({file: `${folder}/${cut.shot.name}.mp4`, at: cut.shot.lead + at - cut.shot.starts})
	const waiting = ways.map(({cut, last}, k) => {
		const out = `${folder}/way_${k}.mp4`
		cut.way = out
		const {how, before, after} = cut.into
		writeFileSync(`${folder}/way_${k}.json`, JSON.stringify({...cut.into, out, size: list.size, before, after, swings: swings([how, cut.into.way, cut.into.much]),
			one: {...side(last, cut.starts), lens: lens(last, -1)}, two: {...side(cut, cut.starts), lens: lens(cut, 0)}}))
		return k
	})
	await Promise.all(Array.from({length: Math.min(8, waiting.length)}, async () => {
		while (waiting.length) {
			const k = waiting.shift()
			await new Promise((done, fail) => spawn("node", ["tools/film/joins.mjs", `${folder}/way_${k}.json`], {stdio: "inherit"}).on("close", (code) => code ? fail(new Error(`way ${k}`)) : done()))
		}
	}))
	const inputs = [], parts = []
	const put = (from, a, b, more = "") => { // pictures a to b of a file
		parts.push(`[${inputs.length / 2}:v]trim=start_frame=${a}:end_frame=${b},setpts=PTS-STARTPTS${more}[v${parts.length}]`)
		inputs.push("-i", from)
	}
	shown.forEach((cut, k) => {
		const {shot} = cut, next = shown[k + 1]
		if (cut.way) put(cut.way, 0, cut.into.before + cut.into.after)
		const fades = cut === shot.cuts.at(-1) ? Math.round((shot.fades ?? (next ? 0 : list.fades ?? 0)) * 60) : 0
		const from = shot.lead + cut.starts - shot.starts + (cut.way ? cut.into.after : 0), to = shot.lead + cut.starts - shot.starts + cut.long - (next?.way ? next.into.before : 0)
		const comes = cut === shot.cuts[0] && shot.appears ? `,fade=t=in:s=0:n=${Math.round(shot.appears * 60)}` : ""
		put(`${folder}/${shot.name}.mp4`, from, to, comes + (fades ? `,fade=t=out:s=${to - from - fades}:n=${fades}` : ""))
	})
	const all = `${parts.join(";")};${parts.map((_, k) => `[v${k}]`).join("")}concat=n=${parts.length}:v=1:a=0,fps=60[v]`
	ffmpeg(...inputs, "-filter_complex", all, "-map", "[v]", "-an", "-c:v", "libx264", "-preset", "veryfast", "-crf", "10", file)
}

function join() {
	const there = list.shots.filter((shot) => existsSync(`${folder}/${shot.name}.mp4`))
	let from = 0 // if a shot is missing, the others close up, and the song no longer fits
	for (const shot of there) {
		for (const cut of shot.cuts) cut.starts += from - shot.starts
		shot.starts = from
		from += shot.long
	}
	const lasts = from / 60, name = `${folder}/${basename(file, ".json")}`
	return Promise.all([pictures(there, `${name}_seen.mkv`), mix({list, there, folder, beat, lasts, loudness, ffmpeg, out: `${name}_heard.wav`})]).then(() => {
		ffmpeg("-i", `${name}_seen.mkv`, "-i", `${name}_heard.wav`, "-map", "0:v", "-map", "1:a", "-c", "copy", `${name}_all.mkv`)
		const level = list.music ? ["-af", `volume=${(-14.5 - loudness(`${name}_all.mkv`)).toFixed(2)}dB,alimiter=limit=0.8:level=disabled`] : ["-af", "loudnorm=I=-16:TP=-1.5:LRA=11,aresample=48000"]
		const rate = (megabytes, heard) => Math.floor(megabytes * 8000 / lasts) - heard - 12 // the last for the file itself
		const small = (out, filter, much, heard, care) => {
			const sound = ["-c:a", "aac", "-b:a", `${heard}k`, "-movflags", "+faststart"]
			for (const pass of [1, 2]) {
				ffmpeg("-i", `${name}_all.mkv`, "-vf", filter, "-c:v", "libx264", "-preset", care, "-profile:v", "high", "-pix_fmt", "yuv420p", "-b:v", `${much}k`, "-maxrate", `${much * 2}k`, "-bufsize", `${much * 3}k`,
					"-pass", String(pass), "-passlogfile", `${folder}/pass`, ...(pass === 1 ? ["-an", "-f", "null", "/dev/null"] : [...level, ...sound, out]))
			}
			console.log(out, (statSync(out).size / 1e6).toFixed(1), "MB")
		}
		if (smaller === 1) small(`${name}.mp4`, "null", Math.min(rate(list.most?.[0] ?? 49, 256), 16000), 256, "veryslow") // 50 MB is the most that a bot may send in Telegram
		// Two pictures laid over each other, not every second one left out: a snowflake is drawn as long as its way in a sixtieth of
		// a second, so with half of them gone the snow stands about in dots like the noise of an old television.
		small(`${name}_chat.mp4`, `scale=${1080 * 2 / 3}:-2:flags=lanczos,tmix=frames=2:weights='1 1',fps=30:round=down`, Math.min(rate(list.most?.[1] ?? 7.4, 192), 5000), 192, "slow")
		console.log(`${lasts.toFixed(1)} s, ${there.length} of ${list.shots.length} shots`)
	})
}

const chosen = (names) => names.length ? list.shots.filter((shot) => names.includes(shot.name)) : list.shots
if (what === "stills" || what === "try") await films(chosen(some), what)
else if (what === "join") await join()
else if (what === "all") { await films(list.shots, "film"); await join() }
else await films(chosen([what, ...some]), "film")
