#!/usr/bin/env node
// Listens to a recording of an engine and writes down what makes it sound the way it does.
//
//   node tools/car/listen.mjs <recording> <cylinders>                       what is where: revs second by second
//   node tools/car/listen.mjs <recording> <cylinders> on=24-35@1000-2600 off=0-2.5@600-900 out.json
//
// "on" is a stretch in seconds on the gas, "off" one off it or idling, each with the revs that are
// possible there. It follows the revs, then measures at each pitch how loud the engine's own lines
// are (the "tone") and how loud the hiss and roar between them is (the "breath"). voice.mjs makes an
// engine out of those numbers.
//
// Revs are easy to get wrong by a factor of two. The first form also prints the strongest lines:
// their spacing is the firing frequency, and times 60 / (cylinders / 2) that is the revs. Check a
// moment or two by hand. No music, wind or talking may lie over the stretch. Needs ffmpeg.
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fft, readWav } from "./waves.mjs";

const [file, many, ...rest] = process.argv.slice(2);
if (!many) {
	console.log(readFileSync(process.argv[1], "utf8").split("\n").slice(1, 6).join("\n"));
	process.exit(1);
}
const fires = Number(many) / 2; // times in one turn
const RATE = 22050, SIZE = 8192, HOP = 1102, BIN = RATE / SIZE; // 20 looks a second, lines 2.7 Hz apart
const BANDS = 48; // steps on a scale of pitches from 40 Hz to 10 kHz
const pitchOf = (k) => 40 * (10000 / 40) ** (k / (BANDS - 1));
const median = (list) => [...list].sort((a, b) => a - b)[Math.floor(list.length / 2)] ?? 0;
const round = (list) => list.map((v) => Number(v.toPrecision(3)));

const folder = mkdtempSync(join(tmpdir(), "listen-"));
execFileSync("ffmpeg", ["-v", "error", "-y", "-i", file, "-vn", "-ac", "1", "-ar", String(RATE), join(folder, "in.wav")]);
const { samples } = readWav(readFileSync(join(folder, "in.wav")));
rmSync(folder, { recursive: true });

function look(from, size) {
	const re = new Float64Array(size), im = new Float64Array(size);
	for (let i = 0; i < size; i++) re[i] = (samples[from + i] ?? 0) * (0.5 - 0.5 * Math.cos((2 * Math.PI * i) / size));
	fft(re, im);
	return Float64Array.from({ length: size / 2 }, (_, i) => Math.hypot(re[i], im[i]) / size);
}
const at = (loud, hz) => {
	const x = hz / BIN, i = Math.floor(x);
	return i + 1 < loud.length ? loud[i] * (1 - x + i) + loud[i + 1] * (x - i) : 0;
};

/** The revs through a stretch: the smooth path that best explains the lines in every look. */
function follow(from, to, slowest, fastest) {
	const looks = [];
	for (let i = Math.floor(from * RATE); i + SIZE < Math.min(to * RATE, samples.length); i += HOP) looks.push(look(i, SIZE));
	const STEPS = 300;
	const firing = (k) => ((slowest * (fastest / slowest) ** (k / STEPS)) / 60) * fires;
	const scores = looks.map((loud) => Float64Array.from({ length: STEPS + 1 }, (_, k) => {
		const f = firing(k);
		let sum = 0, count = 0;
		for (let n = 1; n * f < 850; n++) {
			if (n * f < 60) continue; // telephones hear nothing down there
			const weight = 1 / Math.sqrt(n); // high lines smear while the revs change
			sum += weight * (Math.log(at(loud, n * f) + 1e-7) - 0.5 * Math.log(at(loud, (n - 0.5) * f) + 1e-7) - 0.5 * Math.log(at(loud, (n + 0.5) * f) + 1e-7));
			count += weight;
		}
		return count ? sum / Math.sqrt(count + 2) : 0;
	}));
	let best = scores[0];
	const came = [];
	for (const score of scores.slice(1)) {
		const back = new Int16Array(STEPS + 1);
		best = Float64Array.from({ length: STEPS + 1 }, (_, k) => {
			let top = -1e9;
			for (let j = Math.max(0, k - 12); j <= Math.min(STEPS, k + 12); j++) {
				if (best[j] - 0.09 * Math.abs(j - k) <= top) continue;
				top = best[j] - 0.09 * Math.abs(j - k);
				back[k] = j;
			}
			return top + score[k];
		});
		came.push(back);
	}
	let k = best.indexOf(Math.max(...best));
	const path = [k];
	for (const back of came.reverse()) path.unshift((k = back[k]));
	return { looks, firing: path.map(firing), revs: path.map((one) => (firing(one) * 60) / fires) };
}

function measure({ looks, firing, revs }) {
	const tone = Array.from({ length: BANDS }, () => []), breath = Array.from({ length: BANDS }, () => []);
	looks.forEach((loud, t) => {
		const f = firing[t], energy = Math.sqrt(loud.reduce((sum, v) => sum + v * v, 0)) || 1;
		for (let b = 0; b < BANDS; b++) {
			const hz = pitchOf(b), n = Math.max(1, Math.round(hz / f));
			const line = Math.max(at(loud, n * f - BIN), at(loud, n * f), at(loud, n * f + BIN));
			if (Math.abs(n * f - hz) < Math.max(f * 0.5, hz * 0.06)) tone[b].push(line / energy);
			breath[b].push(at(loud, (Math.floor(hz / f) + 0.5) * f) / energy);
		}
	});
	return { revs: [Math.round(Math.min(...revs)), Math.round(median(revs)), Math.round(Math.max(...revs))], tone: round(tone.map(median)), breath: round(breath.map(median)) };
}

const said = Object.fromEntries(rest.filter((one) => one.includes("=")).map((one) => one.split("=")));
if (!said.on) {
	const all = follow(0, samples.length / RATE, 600, 7000);
	for (let s = 0; s * 20 < all.revs.length; s++) {
		const loud = look(s * RATE, 16384), lines = [];
		for (let i = 20; i < 700; i++) if (loud[i] === Math.max(...loud.subarray(i - 6, i + 7))) lines.push([(i * RATE) / 16384, loud[i]]);
		const strongest = lines.sort((a, b) => b[1] - a[1]).slice(0, 9).map((one) => Math.round(one[0])).sort((a, b) => a - b);
		console.log(`${String(s).padStart(3)} s  ${String(Math.round(all.revs[s * 20])).padStart(5)} rpm?   lines at ${strongest.join(" ")} Hz`);
	}
} else {
	const found = { from: file.split("/").pop(), cylinders: Number(many), pitches: round(Array.from({ length: BANDS }, (_, k) => pitchOf(k))) };
	for (const name of ["on", "off"]) {
		if (!said[name]) continue;
		const [from, to, slowest, fastest] = said[name].split(/[-@]/).map(Number);
		const path = follow(from, to, slowest, fastest);
		found[name] = measure(path);
		console.log(name, "from", from, "s:", path.revs.filter((_, i) => i % 10 === 0).map(Math.round).join(" "));
	}
	const out = rest.find((one) => one.endsWith(".json"));
	if (out) writeFileSync(out, JSON.stringify(found) + "\n");
	else console.log(JSON.stringify(found));
}
