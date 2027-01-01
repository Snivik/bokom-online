// How one picture becomes the next, for tools/promo.mjs: each way takes the last pictures of one camera and the first of the next and
// draws the few in between. Light is added up as light and not as pixels, so that lamps leave bright streaks, as on film.
//   node tools/film/joins.mjs <what.json>     {"how", "out", "size", "before", "after", "one": {"file", "at", "lens"}, "two": {...}, ...}
import {spawn, execFileSync} from "node:child_process"
import {readFileSync} from "node:fs"

/** Pictures before and after the cut that each way needs, and how the cameras move in them: `yaw` to the left and `pitch` up in degrees,
 * `lens` how many times as wide. promo.gd turns the camera itself, see `_swings` there; here only the blur is added. */
export const WAYS = {
	hard: {before: 0, after: 0},
	whip: {before: 15, after: 18, yaw: 62, pitch: 42, sound: [0.24, 0.30], air: 0.75},
	zoom: {before: 14, after: 18, lens: [0.42, 1.5], sound: [0.24, 0.34], air: 0.55},
	flash: {before: 9, after: 22, sound: [0.12, 0.35], air: 0},
	sweep: {before: 5, after: 6, sound: [0.12, 0.35], air: 0.65},
	hit: {before: 0, after: 12, sound: [0.01, 0.2], air: 0},
	melt: {before: 14, after: 14, sound: [0.4, 0.5], air: 0}, // for two pictures that are full of snow, as `powder` in promo.gd makes them
}
const TURNS = {left: [1, 0], right: [-1, 0], up: [0, 1], down: [0, -1]}

/** What the camera does at the end of one cut and at the start of the next. */
export function swings([how, way = "right", much = 1]) {
	const {before, after, yaw, pitch, lens} = WAYS[how]
	if (how === "whip") {
		const [aside, up] = TURNS[way]
		const turn = {yaw: aside * yaw * much, pitch: up * pitch * much, lens: 1}
		return [{...turn, for: before / 60}, {...turn, for: after / 60}]
	}
	if (how === "zoom") return [{yaw: 0, pitch: 0, lens: lens[0], for: before / 60}, {yaw: 0, pitch: 0, lens: lens[1], for: after / 60}]
	return [null, null]
}

const clip = (x, a = 0, b = 1) => Math.min(Math.max(x, a), b)
const smooth = (x) => { x = clip(x); return x * x * (3 - 2 * x) }

const LIGHT = Float32Array.from({length: 256}, (_, i) => (i / 255) ** 2.2 + 2.5 * clip((i / 255 - 0.86) / 0.14) ** 2) // a lamp is brighter than white paper
const INK = Uint8Array.from({length: 4097}, (_, i) => Math.round(255 * (i / 4096) ** (1 / 2.2)))

class Joiner {
	constructor(what) {
		this.what = what
		;[this.w, this.h] = what.size
		this.n = this.w * this.h * 3
	}

	/** Pictures `from` to `to` of a file, as light. */
	load({file, at}, from, to) {
		if (to <= from) return []
		const first = at + from
		const raw = execFileSync("ffmpeg", ["-loglevel", "error", "-i", file, "-vf", `trim=start_frame=${first}:end_frame=${at + to},setpts=PTS-STARTPTS`, "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], {maxBuffer: 2 ** 31})
		if (raw.length !== this.n * (to - from)) throw new Error(`${file}: ${raw.length / this.n} pictures from ${first}, not ${to - from}`)
		return Array.from({length: to - from}, (_, k) => raw.subarray(k * this.n, (k + 1) * this.n))
	}

	lit(bytes) {
		const out = new Float32Array(this.n)
		for (let i = 0; i < this.n; i++) out[i] = LIGHT[bytes[i]]
		return out
	}

	/** Mixes a picture with itself moved by (x, y) and made `scale` times as large round its middle. Done again and again with half the way,
	 * that is an even blur. */
	doubled(from, x, y, scale) {
		const {w, h} = this, out = new Float32Array(this.n)
		const back = 1 / scale, cx = w / 2, cy = h / 2
		for (let j = 0; j < h; j++) {
			const v = clip((j - cy - y) * back + cy, 0, h - 1.001), v0 = v | 0, fv = v - v0
			for (let i = 0; i < w; i++) {
				const u = clip((i - cx - x) * back + cx, 0, w - 1.001), u0 = u | 0, fu = u - u0
				const a = (v0 * w + u0) * 3, b = a + w * 3, o = (j * w + i) * 3
				const k00 = (1 - fu) * (1 - fv), k10 = fu * (1 - fv), k01 = (1 - fu) * fv, k11 = fu * fv
				for (let c = 0; c < 3; c++)
					out[o + c] = 0.5 * (from[o + c] + from[a + c] * k00 + from[a + 3 + c] * k10 + from[b + c] * k01 + from[b + 3 + c] * k11)
			}
		}
		return out
	}

	/** Blurred along the way (x, y) in pixels, or towards the middle by `scale`, evenly before and after. */
	streaked(from, x, y, scale = 1) {
		const far = Math.max(Math.hypot(x, y), Math.abs(scale - 1) * this.h / 2)
		if (far < 1.5) return from
		const times = Math.ceil(Math.log2(far / 1.2))
		let out = from
		for (let k = 1; k <= times; k++) {
			const part = 0.5 ** k, side = k % 2 ? 1 : -1
			out = this.doubled(out, x * part * side, y * part * side, scale ** (part * side))
		}
		return out
	}

	/** The glow round everything bright: an eighth of the size, blurred, and large again. */
	glow(from, reach) {
		const s = 8, w = Math.ceil(this.w / s), h = Math.ceil(this.h / s)
		let small = new Float32Array(w * h * 3)
		for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) for (let c = 0; c < 3; c++) {
			let sum = 0
			for (let b = 0; b < 4; b++) for (let a = 0; a < 4; a++) {
				const v = from[(Math.min(j * s + b * 2, this.h - 1) * this.w + Math.min(i * s + a * 2, this.w - 1)) * 3 + c]
				sum += v * v // what is bright counts more
			}
			small[(j * w + i) * 3 + c] = sum / 16
		}
		for (let round = 0; round < 3; round++) for (const [dx, dy] of [[1, 0], [0, 1]]) {
			const next = new Float32Array(small.length), r = Math.max(1, Math.round(reach / s))
			const long = dx ? w : h, rows = dx ? h : w
			for (let row = 0; row < rows; row++) for (let c = 0; c < 3; c++) {
				const at = (k) => ((dx ? row * w + clip(k, 0, long - 1) : clip(k, 0, long - 1) * w + row) * 3 + c)
				let sum = 0
				for (let k = -r; k <= r; k++) sum += small[at(k)]
				for (let k = 0; k < long; k++) {
					next[at(k)] = sum / (2 * r + 1)
					sum += small[at(k + r + 1)] - small[at(k - r)]
				}
			}
			small = next
		}
		return (i, j, c) => {
			const u = clip(i / s - 0.5, 0, w - 1.001), v = clip(j / s - 0.5, 0, h - 1.001), u0 = u | 0, v0 = v | 0, fu = u - u0, fv = v - v0
			const a = (v0 * w + u0) * 3 + c, b = a + w * 3
			return (small[a] * (1 - fu) + small[a + 3] * fu) * (1 - fv) + (small[b] * (1 - fu) + small[b + 3] * fu) * fv
		}
	}

	// Each of these draws picture `k` of the way: below 0 before the cut.

	/** The camera is torn round and comes to rest somewhere else. */
	whip(k) {
		const {before, after} = this.what, [leaves, comes] = this.what.swings
		const old = k < 0, lens = (old ? this.what.one : this.what.two).lens
		const [turn, far] = old ? [leaves, (x) => clip(1 + x / before, 0, 1.25) ** 3] : [comes, (x) => -(clip(1 - x / after, 0, 1.25) ** 3)]
		const goes = far(k + 0.45) - far(k - 0.45)
		const pixels = this.h / 2 / Math.tan(lens * Math.PI / 360) * Math.PI / 180
		const draw = (light) => this.streaked(light, turn.yaw * goes * pixels, turn.pitch * goes * pixels)
		const mine = draw(this.lit(old ? this.one[k + before] : this.two[k]))
		// the last picture of the one and the first of the other lie over each other: both are nothing but streaks
		if (k !== -1 && k !== 0) return mine
		const other = draw(this.lit(old ? this.two[0] : this.one[before - 1]))
		for (let i = 0; i < this.n; i++) mine[i] = mine[i] * 0.67 + other[i] * 0.33
		return mine
	}

	/** Into the middle of the one and out of the middle of the other. */
	zoom(k) {
		const {before, after} = this.what, [leaves, comes] = this.what.swings
		const wide = k < 0 ? (x) => 1 + (leaves.lens - 1) * clip(1 + x / before, 0, 1.25) ** 3 : (x) => 1 + (comes.lens - 1) * clip(1 - x / after, 0, 1.25) ** 3
		const mine = this.streaked(this.lit(k < 0 ? this.one[k + before] : this.two[k]), 0, 0, wide(k - 0.6) / wide(k + 0.6))
		const over = k < 0 ? clip(1 + (k + 1) / 5) ** 2 : clip(1 - k / 7) ** 2 // and it gets brighter on the way
		if (over > 0) {
			const glow = this.glow(mine, 90)
			for (let j = 0, o = 0; j < this.h; j++) for (let i = 0; i < this.w; i++) for (let c = 0; c < 3; c++, o++) mine[o] = mine[o] * (1 + over * 0.8) + glow(i, j, c) * over * 1.6
		}
		return mine
	}

	/** A lamp right into the lens: everything drowns in light, and comes back out of it the way an eye does, first fast and then slowly. */
	flash(k) {
		const {before, after, tint = [1.0, 0.86, 0.62]} = this.what
		const mine = this.lit(k < 0 ? this.one[k + before] : this.two[k])
		const f = k < 0 ? clip(1 + (k + 1) / before) : clip(1 - k / after)
		const much = k < 0 ? f ** 2.5 : f ** 5, glow = this.glow(mine, 60 + 200 * f)
		const rest = k < 0 ? 7 : 4.5 // of the glow, which would lie over a dark cabin like a grey sheet
		const more = 1 + 9 * much, white = 2.6 * (k < 0 ? Math.exp((k + 1) / 1.5) : Math.exp(-k / 2.1))
		const {w, h} = this
		for (let j = 0, o = 0; j < h; j++) for (let i = 0; i < w; i++) {
			const far = Math.hypot(i / w - 0.5, (j / h - 0.45) * 1.4), here = white * Math.exp(-far * far * 2.2) // from the middle, not a grey sheet over all of it
			for (let c = 0; c < 3; c++, o++) {
				const light = mine[o] * more + glow(i, j, c) * rest * much * (k < 0 ? 1 : tint[c]) + here * (c ? tint[c] - (1 - tint[c]) * 0.7 * Math.exp(-here * 2) : 1)
				const soft = light < 0.6 ? light : 0.6 + 0.45 * (1 - Math.exp(-(light - 0.6) / 0.45)) // only what is very bright is held back
				mine[o] = soft
			}
		}
		return mine
	}

	/** On the first beat after a silence: the picture jumps towards us and settles. */
	hit(k) {
		const f = clip(1 - k / this.what.after) ** 3, much = this.what.much ?? 1
		const mine = this.streaked(this.lit(this.two[k]), 0, 0, 1 + 0.10 * f * much)
		const out = f > 0.01 ? this.nearer(mine, 1 + 0.055 * f * much) : mine
		for (let i = 0; i < this.n; i++) out[i] *= 1 + 0.9 * f * much
		return out
	}

	nearer(from, scale) {
		const {w, h} = this, out = new Float32Array(this.n)
		for (let j = 0; j < h; j++) {
			const v = clip((j - h / 2) / scale + h / 2, 0, h - 1.001), v0 = v | 0, fv = v - v0
			for (let i = 0; i < w; i++) {
				const u = clip((i - w / 2) / scale + w / 2, 0, w - 1.001), u0 = u | 0, fu = u - u0, a = (v0 * w + u0) * 3, b = a + w * 3, o = (j * w + i) * 3
				for (let c = 0; c < 3; c++) out[o + c] = (from[a + c] * (1 - fu) + from[a + 3 + c] * fu) * (1 - fv) + (from[b + c] * (1 - fu) + from[b + 3 + c] * fu) * fv
			}
		}
		return out
	}

	melt(k) {
		const {before, after} = this.what, f = smooth((k + before + 0.5) / (before + after))
		const a = this.lit(this.one[k + before]), b = this.lit(this.two[k + before])
		for (let i = 0; i < this.n; i++) a[i] = a[i] * (1 - f) + b[i] * f
		return a
	}

	/** Something large goes past right in front of the lens and takes the old picture with it. */
	sweep(k) {
		const {before, after, way = "right", dark = 0.75} = this.what, side = way === "right" ? 1 : -1
		const f = (k + before + 0.5) / (before + after), soft = this.w * 0.16
		const speed = (this.w + 4 * soft) / (before + after)
		const edge = f * (this.w + 4 * soft) - 2 * soft
		const a = this.streaked(this.lit(this.one[k + before]), side * speed * 0.8 * smooth(f * 2.5), 0), b = this.lit(this.two[k + before])
		for (let j = 0, o = 0; j < this.h; j++) {
			const leans = (j / this.h - 0.5) * this.w * 0.10
			for (let i = 0; i < this.w; i++) {
				const x = (side > 0 ? i : this.w - 1 - i) - edge + leans
				const old = smooth(0.5 + x / soft / 2), shade = 1 - dark * Math.exp(-((x / soft) ** 2) * 0.7)
				for (let c = 0; c < 3; c++, o++) a[o] = (a[o] * old + b[o] * (1 - old)) * shade
			}
		}
		return a
	}

	run() {
		const {how, before, after, out} = this.what
		const both = how === "melt" || how === "sweep"
		const same = this.what.one.file === this.what.two.file // two cameras of one shot have nothing filmed over each other: then it runs back for a moment
		this.one = this.load(this.what.one, -before, both && !same ? after : 0)
		this.two = this.load(this.what.two, both && !same ? -before : 0, after)
		if (both && same) [this.one, this.two] = [[...this.one, ...this.one.slice(-after).reverse()], [...this.two.slice(0, before).reverse(), ...this.two]]
		const [w, h] = this.what.size
		const film = spawn("ffmpeg", ["-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", `${w}x${h}`, "-r", "60", "-i", "-", "-c:v", "libx264", "-preset", "veryfast", "-crf", "8", "-pix_fmt", "yuv420p", out], {stdio: ["pipe", "inherit", "inherit"]})
		const ended = new Promise((done, fail) => film.on("close", (code) => code ? fail(new Error(`ffmpeg: ${code}`)) : done()))
		const send = async () => {
			for (let k = -before; k < after; k++) {
				const light = this[how](k), bytes = Buffer.allocUnsafe(this.n)
				for (let i = 0; i < this.n; i++) bytes[i] = INK[Math.min(light[i] * 4096, 4096) | 0]
				if (!film.stdin.write(bytes)) await new Promise((go) => film.stdin.once("drain", go))
			}
			film.stdin.end()
		}
		return Promise.all([send(), ended])
	}
}

if (process.argv[1]?.endsWith("joins.mjs")) await new Joiner(JSON.parse(readFileSync(process.argv[2], "utf8"))).run()
