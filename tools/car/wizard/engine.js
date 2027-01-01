// Plays the engine in the wizard the way the game will: loops at a few steady revs, faded into each other.
import { between, loop, loudness, RATE, REVS } from "/voice.mjs";

/** The engine that every car in the game has had so far, as game/night_drive/sound.gd makes it. */
function today() {
	const make = (turns) => {
		const out = new Float32Array(RATE), pulses = Math.trunc(turns * 2), strength = [1, 0.86, 0.95, 0.8], tau = Math.PI * 2;
		for (let p = 0; p < pulses; p++) {
			const from = Math.trunc((p * RATE) / pulses);
			for (let i = 0; i < Math.trunc(RATE * 0.11); i++) {
				const t = i / RATE;
				let v = Math.sin(tau * 88 * t) * Math.exp(-t * 34) * 0.9 + Math.sin(tau * 176 * t + 0.5) * Math.exp(-t * 46) * 0.75;
				v += Math.sin(tau * 315 * t) * Math.exp(-t * 60) * 0.85 + Math.sin(tau * 540 * t + 1) * Math.exp(-t * 90) * 0.55;
				out[(from + i) % RATE] += v * strength[p % 4] * Math.min(t * 900, 1);
			}
		}
		const peak = out.reduce((most, v) => Math.max(most, Math.abs(v)), 0);
		return out.map((v) => Math.tanh((v / peak) * 1.8) * 0.62);
	};
	return [{ revs: 1200, samples: make(20) }, { revs: 3360, samples: make(56) }];
}

export class Engine {
	constructor() {
		this.revs = 850;
		this.gas = 0;
		this.voices = [];
		this.job = 0;
	}

	/** Sound may only start when somebody has pressed something. */
	async wake() {
		if (!this.sound) {
			this.sound = new AudioContext();
			this.out = this.sound.createGain();
			this.out.gain.value = 0;
			this.out.connect(this.sound.destination);
		}
		if (this.sound.state !== "running") await this.sound.resume();
	}

	/** Work out the loops of a voice, a few at a time so that the page stays awake. */
	async load(heard, voice, seat) {
		await this.wake();
		const job = ++this.job, made = [];
		if (voice === "today") {
			for (const { revs, samples } of today()) made.push(this.player(samples, revs, null));
		} else {
			for (const gas of [0, 1]) for (const revs of REVS) {
				const samples = loop(heard, voice, revs, gas, seat);
				await new Promise((done) => setTimeout(done));
				if (job !== this.job) return false;
				made.push(this.player(samples, revs, gas));
			}
		}
		for (const old of this.voices) old.source.stop();
		this.voices = made;
		for (const one of made) one.source.start(0, Math.random() * 0.5);
		this.set(this.revs, this.gas);
		return true;
	}

	player(samples, revs, gas) {
		const buffer = this.sound.createBuffer(1, samples.length, RATE);
		buffer.copyToChannel(samples, 0);
		const source = new AudioBufferSourceNode(this.sound, { buffer, loop: true }), gain = new GainNode(this.sound, { gain: 0 });
		source.connect(gain).connect(this.out);
		return { source, gain, revs, gas };
	}

	set(revs, gas) {
		this.revs = revs;
		this.gas = gas;
		if (!this.sound) return;
		const now = this.sound.currentTime, shares = new Map(between(revs).map(([i, share]) => [REVS[i], share]));
		for (const one of this.voices) {
			let level;
			if (one.gas === null) { // the old engine has two loops and no other sound for lifting off
				const x = Math.min(1, Math.max(0, (revs - 1700) / 1300)), high = x * x * (3 - 2 * x);
				level = (0.2 + 0.14 * Math.min(1, revs / 6000) + 0.24 * gas) * Math.sqrt(one.revs > 2000 ? high * 0.64 : 1 - high) * 0.75; // as loud as the others: the louder of two always seems better
			} else level = (shares.get(one.revs) ?? 0) * Math.sqrt(one.gas ? gas : 1 - gas) * loudness(revs, one.gas);
			one.gain.gain.setTargetAtTime(level, now, 0.02);
			one.source.playbackRate.setTargetAtTime(Math.min(4, Math.max(0.2, revs / one.revs)), now, 0.02);
		}
	}

	volume(level) {
		if (this.sound) this.out.gain.setTargetAtTime(level, this.sound.currentTime, 0.08);
	}
}
