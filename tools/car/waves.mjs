// Fourier transforms and WAV files, for listen.mjs and voice.mjs. Runs in Node and in the browser.

/** In place. Lengths are powers of two. */
export function fft(re, im, back = false) {
	const n = re.length;
	for (let i = 1, j = 0; i < n; i++) {
		let bit = n >> 1;
		for (; j & bit; bit >>= 1) j ^= bit;
		j ^= bit;
		if (i < j) {
			[re[i], re[j]] = [re[j], re[i]];
			[im[i], im[j]] = [im[j], im[i]];
		}
	}
	for (let size = 2; size <= n; size <<= 1) {
		const angle = ((back ? 2 : -2) * Math.PI) / size;
		const half = size >> 1;
		const cos = new Float64Array(half), sin = new Float64Array(half);
		for (let k = 0; k < half; k++) {
			cos[k] = Math.cos(angle * k);
			sin[k] = Math.sin(angle * k);
		}
		for (let i = 0; i < n; i += size) {
			for (let k = 0; k < half; k++) {
				const a = i + k, b = a + half;
				const x = re[b] * cos[k] - im[b] * sin[k];
				const y = re[b] * sin[k] + im[b] * cos[k];
				re[b] = re[a] - x;
				im[b] = im[a] - y;
				re[a] += x;
				im[a] += y;
			}
		}
	}
	if (back) for (let i = 0; i < n; i++) {
		re[i] /= n;
		im[i] /= n;
	}
}

/** The first channel of a 16-bit WAV file. */
export function readWav(bytes) {
	const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
	let at = 12, rate = 0, channels = 1;
	while (at < view.byteLength - 8) {
		const name = String.fromCharCode(...bytes.subarray(at, at + 4));
		const size = view.getUint32(at + 4, true);
		if (name === "fmt ") {
			channels = view.getUint16(at + 10, true);
			rate = view.getUint32(at + 12, true);
		} else if (name === "data") {
			const count = Math.floor(Math.min(size, view.byteLength - at - 8) / 2 / channels);
			const out = new Float32Array(count);
			for (let i = 0; i < count; i++) out[i] = view.getInt16(at + 8 + i * 2 * channels, true) / 32768;
			return { rate, samples: out };
		}
		at += 8 + size + (size & 1);
	}
	throw new Error("no sound in this file");
}

/** 16 bits, one channel. `loop` marks the whole of it as a loop, which Godot reads. */
export function writeWav(samples, rate, loop = false) {
	const extra = loop ? 68 : 0;
	const bytes = new Uint8Array(44 + samples.length * 2 + extra);
	const view = new DataView(bytes.buffer);
	const word = (at, text) => [...text].forEach((c, i) => view.setUint8(at + i, c.charCodeAt(0)));
	word(0, "RIFF");
	view.setUint32(4, bytes.length - 8, true);
	word(8, "WAVEfmt ");
	view.setUint32(16, 16, true);
	view.setUint16(20, 1, true);
	view.setUint16(22, 1, true);
	view.setUint32(24, rate, true);
	view.setUint32(28, rate * 2, true);
	view.setUint16(32, 2, true);
	view.setUint16(34, 16, true);
	word(36, "data");
	view.setUint32(40, samples.length * 2, true);
	for (let i = 0; i < samples.length; i++) view.setInt16(44 + i * 2, Math.max(-1, Math.min(1, samples[i])) * 32000, true);
	if (loop) {
		const at = 44 + samples.length * 2;
		word(at, "smpl");
		view.setUint32(at + 4, 60, true);
		view.setUint32(at + 16, Math.round(1e9 / rate), true);
		view.setUint32(at + 20, 60, true);
		view.setUint32(at + 36, 1, true);
		view.setUint32(at + 56, samples.length - 1, true);
	}
	return bytes;
}
