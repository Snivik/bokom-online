// Finds the beats of a song, so that a film can be cut to them: how fast it is, where the first beat lies, which beats begin a
// bar, and how loud every bar is. Needs ffmpeg.
//   node tools/film/beats.mjs <song>     what to write into the list of shots, and a table of the bars to choose from
// Tried with two songs of a steady beat. One that somebody plays by hand, a little faster here and slower there, it cannot follow.
import {execFileSync} from "node:child_process"
import {fft} from "../car/waves.mjs"

const RATE = 22050, HOP = 128, WINDOW = 1024
const SLOWEST = 70, FASTEST = 180 // beats a minute. A song outside is told at half or twice its speed, which cuts as well

/** The song in one channel. */
function listen(file) {
	const bytes = execFileSync("ffmpeg", ["-loglevel", "error", "-i", file, "-ac", "1", "-ar", String(RATE), "-f", "f32le", "-"], {maxBuffer: 1 << 30})
	return new Float32Array(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.length - bytes.length % 4))
}

/** How much begins at every moment, in the bass (`low`) and in everything (`all`), and how loud both are. */
function strikes(song) {
	const looks = Math.floor((song.length - WINDOW) / HOP)
	const low = new Float32Array(looks), all = new Float32Array(looks), bass = new Float32Array(looks), loud = new Float32Array(looks)
	const bell = Float64Array.from({length: WINDOW}, (_, i) => 0.5 - 0.5 * Math.cos(2 * Math.PI * i / WINDOW))
	const deep = Math.ceil(150 * WINDOW / RATE)
	let before = new Float64Array(WINDOW / 2)
	for (let k = 0; k < looks; k++) {
		const re = new Float64Array(WINDOW), im = new Float64Array(WINDOW)
		for (let i = 0; i < WINDOW; i++) re[i] = song[k * HOP + i] * bell[i]
		fft(re, im)
		const now = new Float64Array(WINDOW / 2)
		for (let i = 1; i < WINDOW / 2; i++) {
			const power = re[i] ** 2 + im[i] ** 2
			now[i] = Math.log1p(Math.sqrt(power) * 4)
			const more = Math.max(now[i] - before[i], 0)
			all[k] += more
			loud[k] += power
			if (i <= deep) {
				low[k] += more
				bass[k] += power
			}
		}
		before = now
	}
	return {low, all, bass, loud}
}

/** The moment a look at the song stands for: something that begins shows once it reaches the middle of the window. */
const second = (k) => (k * HOP + WINDOW * 0.5) / RATE

/** How well a grid of beats fits, and where its first beat lies: the turning sum of everything that begins. */
function fit(begins, bpm, from = 0, to = begins.length) {
	let best = 0, x = 0, y = 0
	for (const [times, weight] of [[1, 1], [2, 0.5], [4, 0.25]]) {
		let re = 0, im = 0
		for (let k = from; k < to; k++) {
			const turn = 2 * Math.PI * second(k) * bpm / 60 * times
			re += begins[k] * Math.cos(turn)
			im += begins[k] * Math.sin(turn)
		}
		if (times === 1) [x, y] = [re, im]
		best += weight * Math.hypot(re, im)
	}
	const beat = 60 / bpm
	return {how: best, first: ((Math.atan2(y, x) / (2 * Math.PI) * beat) % beat + beat) % beat}
}

const mean = (row, a, b) => {
	let sum = 0
	const from = Math.max(Math.round((a * RATE - WINDOW / 2) / HOP), 0), to = Math.min(Math.round((b * RATE - WINDOW / 2) / HOP), row.length)
	for (let k = from; k < to; k++) sum += row[k]
	return sum / Math.max(to - from, 1)
}
const db = (power) => 10 * Math.log10(power + 1e-9)

/** The looks above are a twentieth of a second long, and a cut a fiftieth of a second late is seen. So once more in the sound itself:
 * how much earlier or later than the grid the beats really strike, all laid over each other. */
function attack(song, first, beat) {
	const step = RATE / 1000, sum = new Float64Array(121) // from 60 thousandths before to 60 after
	for (let k = 0; first + k * beat < song.length / RATE - 1; k++) for (let m = 0; m < sum.length; m++) {
		const from = Math.round((first + k * beat) * RATE + (m - 60) * step)
		for (let i = Math.max(from, 0); i < from + step; i++) sum[m] += Math.abs(song[i])
	}
	let steep = 0, where = 60
	for (let m = 4; m < sum.length - 4; m++) {
		const rises = sum[m] + sum[m + 1] + sum[m + 2] + sum[m + 3] - sum[m - 1] - sum[m - 2] - sum[m - 3] - sum[m - 4]
		if (rises > steep) [steep, where] = [rises, m]
	}
	return (where - 60) / 1000
}

/** Beats a minute, the second of the first beat of a bar, and every bar with how loud it is. */
export function beats(file) {
	const song = listen(file), heard = strikes(song), lasts = song.length / RATE
	const usual = heard.all.reduce((a, b) => a + b, 0) / heard.all.length
	const begins = heard.all.map((more, k) => Math.max(more - usual, 0) + 3 * heard.low[k])
	// First roughly, then finer round the best
	let bpm = 0, best = 0
	const look = (one) => {
		const {how} = fit(begins, one)
		if (how > best) [best, bpm] = [how, one]
	}
	for (let one = SLOWEST; one <= FASTEST; one += 0.25) look(one)
	for (const step of [0.05, 0.01, 0.002]) for (let k = -6, middle = bpm; k <= 6; k++) look(middle + k * step)
	if (Math.abs(bpm - Math.round(bpm)) < 0.02) bpm = Math.round(bpm) // nobody sets a machine to 129.998
	const beat = 60 / bpm
	let {first} = fit(begins, bpm)
	// A bar begins where the song changes most from one beat to the next: a song opens up on the first beat of a bar.
	const loud = []
	for (let k = 0; first + (k + 1) * beat < lasts; k++) loud.push(Math.max(db(mean(heard.loud, first + k * beat, first + (k + 1) * beat)), 0))
	const four = (k) => (loud[k] + loud[k + 1] + loud[k + 2] + loud[k + 3]) / 4
	let opens = 0, most = 0
	for (let k = 4; k + 4 <= loud.length; k++) if (four(k) - four(k - 4) > most) [opens, most] = [k, four(k) - four(k - 4)]
	first += opens % 4 * beat
	first = (first + attack(song, first, beat) + 4 * beat) % (4 * beat)
	const bars = []
	for (let k = 0; first + (k + 1) * 4 * beat < lasts; k++) {
		const at = first + k * 4 * beat
		const bass = [0, 1, 2, 3].map((j) => db(mean(heard.bass, at + j * beat, at + (j + 1) * beat)))
		bars.push({beat: k * 4, at, loud: db(mean(heard.loud, at, at + 4 * beat)), bass: db(mean(heard.bass, at, at + 4 * beat)), hits: bass[0] - Math.max(...bass.slice(1)) > 15})
	}
	return {bpm, first, lasts, bars}
}

if (process.argv[1]?.endsWith("beats.mjs")) {
	const {bpm, first, lasts, bars} = beats(process.argv[2])
	console.log(`"bpm": ${+bpm.toFixed(3)}, "first": ${first.toFixed(3)}        ${lasts.toFixed(1)} s, ${bars.length} bars of ${(240 / bpm).toFixed(3)} s\n`)
	console.log(" beat   second   loud   bass")
	const top = Math.max(...bars.map((bar) => bar.loud)), full = Math.max(...bars.map((bar) => bar.bass))
	bars.forEach((bar, k) => {
		const jump = k ? bar.bass - bars[k - 1].bass : 0
		const what = bar.hits ? "one hit on its first beat, then it rests" : jump > 9 && bar.bass > full - 5 ? "OPENS UP" : jump < -9 && bars[k - 1].bass > full - 14 ? "the bass rests" : ""
		console.log(`${String(bar.beat).padStart(5)} ${bar.at.toFixed(2).padStart(8)} ${(bar.loud - top).toFixed(1).padStart(6)} ${(bar.bass - top).toFixed(1).padStart(6)}  ${"#".repeat(Math.max(Math.round(20 + (bar.bass - top)), 0)).padEnd(21)}${what}`)
	})
}
