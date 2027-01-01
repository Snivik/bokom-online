#!/usr/bin/env node
// Makes an engine out of what listen.mjs heard. The wizard plays it and the game gets the same loops.
//
//   node tools/car/voice.mjs bake <car> [folder]     loops of the voice that was picked, for the game
//   node tools/car/voice.mjs try <car> <voice>       one file that idles, revs up and falls back, to listen to
//
// Each time a cylinder fires, the exhaust answers with the same knock. `tone` says which pitches that
// knock holds, `breath` which hiss lies over it. Cylinders that differ a little, and a spark that is
// never quite on time, make it an engine and not an organ. Nothing of the recording itself is used.
import { fft } from "./waves.mjs";

export const RATE = 22050;
/** Revs of the loops. Between two of them the player fades, and bends the pitch by a sixth at most. */
export const REVS = [700, 960, 1300, 1780, 2430, 3300, 4500, 6100];

/** What the wizard's sliders and the presets in car.json change. 1 is as measured, unless it says otherwise. */
export const PLAIN = {
	exhaust: 1, // how loud the knock is beside the hiss
	depth: 1, // below 110 Hz, where telephones hear nothing and one has to guess
	rasp: 0.25, // 0 clean to 1 torn, more on the gas
	valves: 0.35, // the tapping of the valve gear
	uneven: 0.35, // how differently the cylinders fire
	bright: 1, // above 1.2 kHz
};

function random(seed) {
	return () => {
		seed = (seed + 0x6d2b79f5) | 0;
		let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
		t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

const smooth = (from, to, x) => {
	const t = Math.min(1, Math.max(0, (x - from) / (to - from)));
	return t * t * (3 - 2 * t);
};

/** How loud a pitch is: read off the measured bands, with the lows that the recording lacks. */
function level(heard, which, gas, hz, voice, seat) {
	const { pitches } = heard;
	const read = (list) => {
		const x = (Math.log(Math.max(hz, 40) / 40) / Math.log(10000 / 40)) * (pitches.length - 1);
		const i = Math.min(pitches.length - 2, Math.floor(x));
		return x >= pitches.length - 1 ? 0 : list[i] * (1 - x + i) + list[i + 1] * (x - i);
	};
	let v = read(heard.on[which]) * gas + read((heard.off ?? heard.on)[which]) * (1 - gas);
	if (which === "tone") {
		const floor = Math.max(...pitches.map((p, i) => (p > 90 && p < 180 ? heard.on.tone[i] : 0)));
		if (hz < 110) v = Math.max(v, floor * 0.95 * voice.depth * smooth(14, 60, hz));
	}
	v *= 1 + (voice.bright - 1) * smooth(700, 2000, hz);
	if (seat) {
		// Behind a bulkhead and thin glass: the highs stay outside, and the cabin hums along below.
		v /= Math.sqrt(1 + (hz / 420) ** 2.6);
		v *= 1 + 0.9 * Math.exp(-(((hz - 92) / 38) ** 2));
	}
	return v;
}

/** The shortest knock that holds those pitches: all of its strength at the start, as a real one has. */
function knock(size, loud) {
	const re = new Float64Array(size), im = new Float64Array(size);
	for (let i = 0; i <= size / 2; i++) re[i] = re[(size - i) % size] = Math.log(Math.max(loud((i * RATE) / size), 1e-5));
	fft(re, im, true);
	for (let i = 1; i < size / 2; i++) {
		re[i] *= 2;
		re[size - i] = 0;
	}
	im.fill(0);
	fft(re, im);
	for (let i = 0; i < size; i++) {
		const much = Math.exp(re[i]);
		[re[i], im[i]] = [much * Math.cos(im[i]), much * Math.sin(im[i])];
	}
	fft(re, im, true);
	const out = new Float32Array(size / 2);
	for (let i = 0; i < out.length; i++) out[i] = re[i] * (1 - smooth(out.length * 0.6, out.length, i));
	return out;
}

/** A loop without a seam: `revs` a minute, `gas` 0 or 1, heard from the driver's `seat` or from outside. */
export function loop(heard, voice, revs, gas, seat, seconds = 1.5) {
	voice = { ...PLAIN, ...voice };
	const chance = random(Math.round(revs) * 2 + gas);
	const cycle = (120 / revs) * RATE; // samples for two turns, in which every cylinder fires once
	const cycles = Math.max(4, Math.round((seconds * RATE) / cycle));
	const length = Math.round(cycles * cycle);
	const out = new Float32Array(length);
	const many = heard.cylinders;
	const own = Array.from({ length: many }, (_, i) => 1 - voice.uneven * 0.42 * [0, 0.62, 0.2, 1, 0.45, 0.8, 0.1, 0.55][i % 8]);
	const push = knock(4096, (hz) => level(heard, "tone", gas, hz, voice, seat) * voice.exhaust);
	const swell = new Float32Array(length); // the hiss comes in the same gusts as the exhaust
	const limp = voice.uneven * smooth(2600, 700, revs); // it hunts when it idles
	for (let n = 0; n < cycles * many; n++) {
		const late = (chance() - 0.5) * cycle * (0.004 + 0.022 * limp);
		const strong = own[n % many] * (1 + (chance() - 0.5) * (0.10 + 0.5 * limp));
		const from = Math.round((n / many) * cycle + late + length) % length;
		for (let i = 0; i < push.length; i++) out[(from + i) % length] += push[i] * strong;
		const gust = cycle / many;
		for (let i = 0; i < gust * 2; i++) swell[(from + i) % length] += strong * (i / (gust * 0.12)) * Math.exp(1 - i / (gust * 0.12)) * 0.8;
	}
	const hiss = knock(1024, (hz) => level(heard, "breath", gas, hz, voice, seat));
	const grains = Float32Array.from({ length }, () => (chance() + chance() + chance() - 1.5) * 1.15);
	for (let i = 0; i < length; i++) grains[i] *= 0.45 + 0.75 * swell[i];
	// So that hiss and tone stand as they were measured: listen.mjs sees a tone of the knock as strong as it
	// is often, and hiss as strong as its window of 8192 is wide. With the revs the hiss grows more slowly.
	const heardAt = ((heard.on.revs[1] * gas + (heard.off ?? heard.on).revs[1] * (1 - gas)) / 60) * (many / 2);
	let grain = 0;
	for (const v of grains) grain += (v * v) / length;
	const share = (heardAt / (2 * RATE * Math.sqrt(grain) * Math.sqrt(0.375 / 8192) * 0.83)) * Math.sqrt(((revs / 60) * (many / 2)) / heardAt) * 0.7;
	for (let i = 0; i < length; i++) {
		let sum = 0;
		for (let k = 0; k < 420; k++) sum += grains[i - k < 0 ? i - k + length : i - k] * hiss[k];
		out[i] += sum * share;
	}
	// Two valves for each cylinder, opened by rockers with a little play. At idle they are dull, uneven and quiet: eight clean
	// notes in the same order with every turn sounded like a bird, and nothing covered them (the owner, 2026-12-31).
	const taps = many * 2, luck = random(Math.round(revs) + 77);
	const near = seat ? 0.35 : 1, calm = smooth(2000, 900, revs);
	for (let n = 0; n < cycles * taps; n++) {
		const from = Math.round(((n + 0.27 + (chance() - 0.5) * 0.08 + (luck() - 0.5) * 0.30 * calm) / taps) * cycle);
		const pitch = (2300 + 900 * ((n * 7) % taps) / taps) * (1 - calm * (0.40 + 0.25 * luck()));
		const loud = voice.valves * near * 0.011 * (0.5 + chance()) * smooth(300, 3500, revs + 900) * (1 + calm * (0.9 - 1.3 * luck()));
		let soft = 0;
		for (let i = 0; i < 130; i++) {
			soft += (luck() * 2 - 1 - soft) * 0.35;
			out[(from + i) % length] += loud * (Math.sin((2 * Math.PI * pitch * i) / RATE) * (1 - 0.6 * calm) + soft * 1.4 * calm) * Math.exp(-i / (26 - 12 * calm));
		}
	}
	const settle = () => { // nothing below what a loudspeaker can move; twice round, so that the loop closes
		for (let pass = 0, was = 0, low = 0; pass < 2; pass++) for (let i = 0; i < length; i++) {
			low += (out[i] - low) * 0.0085;
			was = out[i] - low;
			if (pass) out[i] = was;
		}
		let power = 0;
		for (const v of out) power += (v * v) / length;
		return power;
	};
	const power = settle();
	const torn = 1 + voice.rasp * (gas ? 5 : 2);
	const even = 0.30 / Math.sqrt(power);
	for (let i = 0; i < length; i++) {
		const v = out[i] * even;
		out[i] = Math.tanh(v * torn + voice.rasp * 0.35) - Math.tanh(voice.rasp * 0.35);
	}
	const last = 0.17 / Math.sqrt(settle());
	for (let i = 0; i < length; i++) out[i] = Math.max(-0.98, Math.min(0.98, out[i] * last));
	return out;
}

/** How loud the engine is, 0 to 1, for the player of the loops. */
export const loudness = (revs, gas) => (0.34 + 0.40 * smooth(700, 5600, revs)) * (0.62 + 0.38 * gas);

/** Which two loops to play at these revs, and how much of each. */
export function between(revs) {
	const x = Math.max(REVS[0], Math.min(REVS.at(-1), revs));
	let i = 0;
	while (i < REVS.length - 2 && x > REVS[i + 1]) i++;
	const t = Math.log(x / REVS[i]) / Math.log(REVS[i + 1] / REVS[i]);
	return [[i, Math.cos((t * Math.PI) / 2)], [i + 1, Math.sin((t * Math.PI) / 2)]];
}

if (typeof process !== "undefined" && process.argv?.[1]?.endsWith("voice.mjs")) {
	const { readFileSync, writeFileSync, mkdirSync, existsSync } = await import("node:fs");
	const { writeWav } = await import("./waves.mjs");
	const [what, car, extra] = process.argv.slice(2);
	const folder = `docs/cars/${car}`;
	if (!["bake", "try"].includes(what) || !existsSync(`${folder}/car.json`)) {
		console.log("node tools/car/voice.mjs bake <car> [folder] | try <car> <voice>   (from the top of the project)");
		process.exit(1);
	}
	const about = JSON.parse(readFileSync(`${folder}/car.json`, "utf8"));
	const heard = JSON.parse(readFileSync(`${folder}/heard.json`, "utf8"));
	if (what === "bake") {
		const picks = JSON.parse(readFileSync(`${folder}/picks.json`, "utf8"));
		const to = extra ?? `game/car/models/${car}/sound`;
		mkdirSync(to, { recursive: true });
		for (const seat of [true, false]) for (const gas of [0, 1]) for (const revs of REVS)
			writeFileSync(`${to}/${seat ? "seat" : "street"}_${gas ? "on" : "off"}_${revs}.wav`, writeWav(loop(heard, picks.sound.voice, revs, gas, seat), RATE, true));
		console.log("wrote", REVS.length * 4, "loops to", to);
	} else {
		const voice = about.voices.find((one) => one.id === extra)?.voice;
		if (!voice) throw new Error("voices: " + about.voices.map((one) => one.id).join(", "));
		const out = new Float32Array(RATE * 9);
		const loops = [0, 1].map((gas) => REVS.map((revs) => loop(heard, voice, revs, gas, false)));
		const heads = [0, 1].map(() => REVS.map(() => 0));
		for (let i = 0; i < out.length; i++) {
			const t = i / RATE, gas = smooth(2, 2.15, t) - smooth(5, 5.15, t);
			const revs = 720 + 5200 * (smooth(2, 5, t) - smooth(5, 8, t));
			for (const g of [0, 1]) for (const [k, share] of between(revs)) {
				const from = loops[g][k], at = heads[g][k], j = Math.floor(at);
				out[i] += (from[j] * (1 - at + j) + from[(j + 1) % from.length] * (at - j)) * share * Math.sqrt(g ? gas : 1 - gas) * loudness(revs, g);
			}
			for (const g of [0, 1]) REVS.forEach((one, k) => (heads[g][k] = (heads[g][k] + revs / one) % loops[g][k].length));
		}
		const to = `reference/cars/${car}/sounds/try_${extra}.wav`;
		writeFileSync(to, writeWav(out, RATE));
		console.log(to);
	}
}
