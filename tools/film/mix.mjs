// The sound of a film, for tools/promo.mjs: every shot with one steady gain, running on under the next picture or starting before its own,
// the air that goes past a camera which is torn round, and the song, put together from its bars.
import {execFileSync} from "node:child_process"
import {writeFileSync} from "node:fs"

const RATE = 48000
const clip = (x, a = 0, b = 1) => Math.min(Math.max(x, a), b)
const smooth = (x) => { x = clip(x); return x * x * (3 - 2 * x) }
const gain = (db) => 10 ** (db / 20)

/** Both channels, one after the other in each moment. */
function read(file, ...how) {
	const raw = execFileSync("ffmpeg", ["-loglevel", "error", "-i", file, ...how, "-vn", "-ac", "2", "-ar", String(RATE), "-f", "f32le", "-"], {maxBuffer: 2 ** 31})
	return new Float32Array(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length - raw.length % 8))
}

function write(file, sound) {
	writeFileSync(file.replace(/wav$/, "f32"), Buffer.from(sound.buffer, sound.byteOffset, sound.byteLength))
	execFileSync("ffmpeg", ["-loglevel", "error", "-y", "-f", "f32le", "-ar", String(RATE), "-ac", "2", "-i", file.replace(/wav$/, "f32"), "-c:a", "pcm_f32le", file])
	execFileSync("rm", [file.replace(/wav$/, "f32")])
}

/** The song as the film plays it: `plays` is [[beat of the film, beat of the song], ...], and each piece runs until the next one begins.
 * Pieces go over into each other within a hundredth of a second, just before the beat. */
export function pieces({file, bpm, first = 0, plays}, lasts) {
	const song = read(file), out = new Float32Array(Math.round(lasts * RATE) * 2), soft = 0.010
	const second = (beats) => beats * 60 / bpm
	plays.forEach(([at, of], k) => {
		const starts = second(at), ends = plays[k + 1] ? second(plays[k + 1][0]) : lasts
		const shift = Math.round((first + second(of) - starts) * RATE)
		for (let i = Math.max(Math.round((starts - soft - 0.004) * RATE), 0); i < Math.min(Math.round((ends - 0.004) * RATE), out.length / 2); i++) {
			const t = i / RATE + 0.004
			const much = Math.min(k ? Math.sin(clip((t - starts + soft) / soft) * Math.PI / 2) : clip((t - starts + soft) / soft), plays[k + 1] ? Math.cos(clip((t - ends + soft) / soft) * Math.PI / 2) : 1)
			for (const c of [0, 1]) out[i * 2 + c] += (song[(i + shift) * 2 + c] ?? 0) * much
		}
	})
	return out
}

/** Air that rushes past: noise in a narrow band that rises and falls, from one ear to the other. */
function air(out, at, much, way) {
	const long = 0.62, peak = 0.52 // it is loudest right at the cut
	const low = [0, 0], band = [0, 0]
	let dice = Math.round(at * 1000) + 1
	const side = way === "left" ? -1 : way === "right" ? 1 : 0
	for (let i = 0; i < long * RATE; i++) {
		const x = i / (long * RATE), o = Math.round((at - long * peak) * RATE + i) * 2
		if (o < 0 || o + 1 >= out.length) continue
		const loud = x < peak ? (x / peak) ** 3 : (1 - (x - peak) / (1 - peak)) ** 2
		const cut = 2 * Math.sin(Math.PI * (260 + 1500 * loud) / RATE)
		for (const c of [0, 1]) {
			dice = (Math.imul(dice, 1664525) + 1013904223) >>> 0
			const high = (dice / 2 ** 31 - 1) - low[c] - 0.9 * band[c]
			band[c] += cut * high
			low[c] += cut * band[c]
			const ear = 1 + side * (c ? 1 : -1) * (1 - 2 * x) * -0.5
			out[o + c] += band[c] * loud * much * ear * 0.5
		}
	}
}

export async function mix({list, there, folder, beat, lasts, loudness, ffmpeg, out}) {
	const all = new Float32Array(Math.round(lasts * RATE) * 2)
	const {music} = list
	there.forEach((shot, k) => {
		// Under music all shots have to be about equally loud, or half of them drown. A steady gain for each: one that follows the sound
		// makes a bump at every cut.
		const file = `${folder}/${shot.name}.wav`
		const steady = shot.word ? 0 : (shot.loud ?? 1) * (music ? gain(clip(-20 - loudness(file, "-ss", String(shot.lead / 60), "-t", String(shot.long / 60)), -14, 16)) : 1)
		const mine = shot.cuts[0], next = there[k + 1]?.cuts[0]
		const early = Math.min(mine.early ?? mine.into.sound?.[0] ?? 0.02, shot.lead / 60), late = Math.min(next?.late ?? next?.into.sound?.[1] ?? 0.05, shot.lead / 60)
		const starts = shot.starts / 60, ends = starts + shot.long / 60
		const sound = read(file), shift = Math.round((shot.lead / 60 - starts) * RATE)
		let own = shot.cuts[0].loud ?? 1 // one camera of a shot can stand too far away
		for (let i = Math.max(Math.round((starts - early) * RATE), 0); i < Math.min(Math.round((ends + late) * RATE), all.length / 2); i++) {
			const t = i / RATE
			let much = steady * own * (k || early > 0.02 ? Math.sin(smooth((t - starts + early) / (early + 0.02)) * Math.PI / 2) : smooth(t / 0.04)) * Math.cos(smooth((t - ends) / late) * Math.PI / 2)
			own += (((shot.cuts.findLast((cut) => t * 60 >= cut.starts) ?? shot.cuts[0]).loud ?? 1) - own) / (0.01 * RATE)
			if (shot.fades) much *= smooth((ends - t) / shot.fades)
			for (const c of [0, 1]) all[i * 2 + c] += (sound[(i + shift) * 2 + c] ?? 0) * much
		}
		for (const cut of shot.cuts) if (cut.into.air) air(all, cut.starts / 60, cut.into.air * (cut.air ?? 1), cut.into.way)
	})
	if (!music) return write(out, all)
	write(`${folder}/heard_shots.wav`, all)
	write(`${folder}/heard_song.wav`, pieces(music, lasts))
	// Where it opens up it is full outside, and comes through the car's own walls whenever we sit in it. Before that it is a stereo.
	const kinds = {full: "anull", walls: "lowpass=f=1500,highpass=f=50,volume=0.9", radio: "highpass=f=180,lowpass=f=3800,volume=1.25"}
	const heard = Object.fromEntries(Object.entries(kinds).map(([kind, how]) => [kind, read(`${folder}/heard_song.wav`, "-af", how)]))
	const drop = music.drop * beat
	const turned = gain((music.level ?? -17) - loudness(`${folder}/heard_song.wav`, "-ss", String(drop), "-t", "16"))
	const seats = there.flatMap((shot) => shot.cuts).filter((cut) => cut.from === "seat").map((cut) => [cut.starts / 60, (cut.starts + cut.long) / 60])
	const played = new Float32Array(all.length) // the song alone, as loud as it is in the film: to measure whether the engines are heard over it
	let sits = 0, follows = 0
	const [quick, slow] = [0.02, 0.35].map((s) => 1 - Math.exp(-1 / (s * RATE)))
	for (let i = 0; i < all.length / 2; i++) {
		const t = i / RATE
		const now = seats.some(([a, b]) => t >= a && t < b) ? 1 : 0
		sits += clip(now - sits, -1 / (0.03 * RATE), 1 / (0.03 * RATE))
		const open = clip((t - drop + 0.012) / 0.010)
		const loud = Math.max(Math.abs(all[i * 2]), Math.abs(all[i * 2 + 1]))
		follows += (loud - follows) * (loud > follows ? quick : slow) // where an engine roars the song steps back a little
		const back = gain(-(music.back ?? 4) * smooth((follows - 0.10) / 0.35))
		const ends = smooth((lasts - t) / 1.6)
		for (const c of [0, 1]) {
			const song = open * (heard.full[i * 2 + c] * (1 - sits) + heard.walls[i * 2 + c] * sits) + (1 - open) * heard.radio[i * 2 + c] * (0.55 + 0.45 * sits)
			played[i * 2 + c] = song * turned * back * ends
			all[i * 2 + c] += played[i * 2 + c]
		}
	}
	write(`${folder}/heard_song.wav`, played)
	write(out, all)
}
