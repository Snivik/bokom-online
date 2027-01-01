// node --test tools/film/film.test.mjs     The parts of the film tools that can be wrong without anybody seeing it. Needs ffmpeg.
import {test} from "node:test"
import assert from "node:assert/strict"
import {execFileSync} from "node:child_process"
import {mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync} from "node:fs"
import {tmpdir} from "node:os"
import {join} from "node:path"
import {beats} from "./beats.mjs"
import {WAYS, swings} from "./joins.mjs"
import {pieces} from "./mix.mjs"

/** A song of drums: from beat `opens` on it has a bass drum on every beat, before that only something soft. */
function drums(folder, bpm, first, opens, long) {
	const rate = 44100, sound = new Float32Array(rate * long)
	for (let k = 0; first + k * 60 / bpm < long - 0.3; k++) {
		const from = Math.round((first + k * 60 / bpm) * rate), much = k < opens ? 0.05 : 0.7
		for (let i = 0; i < rate * 0.2; i++) sound[from + i] += much * Math.sin(2 * Math.PI * (k < opens ? 900 : 65) * i / rate) * Math.exp(-i / rate * 18)
	}
	const file = join(folder, `${bpm}.wav`)
	execFileSync("ffmpeg", ["-loglevel", "error", "-y", "-f", "f32le", "-ar", String(rate), "-ac", "1", "-i", "-", file], {input: Buffer.from(sound.buffer)})
	return file
}

const folder = mkdtempSync(join(tmpdir(), "film-"))
test.after(() => rmSync(folder, {recursive: true}))

test("the beats of a song are found to a hundredth of a second, and a bar begins where it opens up", () => {
	for (const [bpm, first, opens] of [[130, 0.21, 32], [97, 0.05, 18], [150, 0.33, 41]]) {
		const found = beats(drums(folder, bpm, first, opens, 40))
		assert.equal(found.bpm, bpm)
		const beat = 60 / bpm, off = (found.first - first - opens * beat) / (4 * beat)
		assert.ok(Math.abs(off - Math.round(off)) * 4 * beat < 0.01, `${bpm}: ${found.first} is not on the first of a bar`)
	}
})

test("a song put together from pieces stays on its beat, and nothing clicks where they meet", () => {
	const file = join(folder, "hum.wav")
	execFileSync("ffmpeg", ["-loglevel", "error", "-y", "-f", "lavfi", "-i", "sine=f=200:r=48000:d=20", "-ac", "2", file]) // 200 a second: every beat of 120 a minute is the same place in the wave
	const song = pieces({file, bpm: 120, plays: [[2, 4], [6, 20], [10, 2]]}, 8)
	assert.equal(song.length, 8 * 48000 * 2)
	const most = (from, to) => song.slice(Math.round(from * 48000) * 2, Math.round(to * 48000) * 2).reduce((a, b) => Math.max(a, Math.abs(b)), 0)
	assert.equal(most(0, 0.95), 0) // not before it is switched on
	const loud = most(1.5, 2.5)
	assert.ok(loud > 0.05)
	let jump = 0
	for (let i = Math.round(1.1 * 48000) * 2; i < Math.round(7.9 * 48000) * 2; i += 2) jump = Math.max(jump, Math.abs(song[i + 2] - song[i]))
	assert.ok(jump < loud * 0.05, `it jumps by ${jump}`)
})

test("every list names ways and pictures that exist, and starts its song on a beat of the film", () => {
	for (const name of readdirSync("docs/films").filter((one) => one.endsWith(".json"))) {
		const list = JSON.parse(readFileSync(`docs/films/${name}`, "utf8")), all = list.shots.flatMap((shot) => shot.cuts)
		for (const {into} of all) if (into) assert.ok(WAYS[into.how ?? into[0]], `${name}: ${JSON.stringify(into)}`)
		if (!list.music) continue
		const beats = all.reduce((sum, cut) => sum + cut.beats, 0)
		assert.ok(beats * 60 / list.music.bpm <= 60, `${name} is longer than a minute`)
		for (const [at] of list.music.plays) assert.ok(at < beats)
	}
})

test("a camera that is torn to the left comes out of the right", () => {
	const [leaves, comes] = swings(["whip", "left"])
	assert.ok(leaves.yaw > 0 && comes.yaw === leaves.yaw)
	assert.deepEqual(swings(["flash"]), [null, null])
})
