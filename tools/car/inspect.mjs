#!/usr/bin/env node
// Checks a car model for what an eye misses at first and never forgives later: pieces that float,
// lamps that do not meet the body, surfaces that will flicker, faces turned inside out, wrong size.
//
//   node tools/car/inspect.mjs <model.glb or .gltf> [docs/cars/<id>/car.json] [more]
//
// Reads the file as it is and needs no Blender, so it can also judge downloaded models. With the
// dossier it compares the size too. "more" lists everything instead of the worst few. Ends with
// code 1 if something is wrong. It cannot judge whether the car looks like the car: that takes the
// photos and eyes.
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const TOUCH = 0.002; // metres: closer than this counts as fastened to each other
const FLUSH = 0.003; // the widest gap round a lamp
const SAME = 0.0004; // two surfaces closer than this fight over the same pixels
const ASIDE = 0.00002; // and what lies further than this beside the other one is not on top of it
const LAMP = /lamp|light|lens|reflector|фар/i, NOT_LAMP = /housing|bulb|wire|cluster|stalk/i;

// --- Reading glTF ------------------------------------------------------------------------

const PARTS = { 5120: [Int8Array, 127], 5121: [Uint8Array, 255], 5122: [Int16Array, 32767], 5123: [Uint16Array, 65535], 5125: [Uint32Array, 1], 5126: [Float32Array, 1] };
const WIDTH = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 };

function multiply(a, b) { // column after column, as glTF writes them
	const out = new Array(16).fill(0);
	for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) for (let k = 0; k < 4; k++) out[c * 4 + r] += a[k * 4 + r] * b[c * 4 + k];
	return out;
}

function placeOf(node) {
	if (node.matrix) return node.matrix;
	const [x, y, z, w] = node.rotation ?? [0, 0, 0, 1], [a, b, c] = node.scale ?? [1, 1, 1], [p, q, r] = node.translation ?? [0, 0, 0];
	return [(1 - 2 * (y * y + z * z)) * a, 2 * (x * y + z * w) * a, 2 * (x * z - y * w) * a, 0, 2 * (x * y - z * w) * b, (1 - 2 * (x * x + z * z)) * b, 2 * (y * z + x * w) * b, 0,
		2 * (x * z + y * w) * c, 2 * (y * z - x * w) * c, (1 - 2 * (x * x + y * y)) * c, 0, p, q, r, 1];
}

/** All triangles of a file in one place: corners, normals, and which node and material each belongs to. */
export function readCar(file) {
	const bytes = readFileSync(file);
	let json, first = null;
	if (bytes.readUInt32LE(0) === 0x46546c67) {
		const long = bytes.readUInt32LE(12);
		json = JSON.parse(bytes.subarray(20, 20 + long).toString("utf8"));
		if (bytes.length > 28 + long) first = bytes.subarray(28 + long, 28 + long + bytes.readUInt32LE(20 + long));
	} else json = JSON.parse(bytes.toString("utf8"));
	const needs = (json.extensionsRequired ?? []).filter((one) => !/^KHR_(materials_|mesh_quantization|texture_transform|lights_)/.test(one));
	if (needs.length) throw new Error("cannot read a file with " + needs.join(", "));
	const buffers = (json.buffers ?? []).map((one, i) => (one.uri === undefined && i === 0 ? first : one.uri.startsWith("data:") ? Buffer.from(one.uri.slice(one.uri.indexOf(",") + 1), "base64") : readFileSync(join(dirname(file), decodeURIComponent(one.uri)))));
	const values = (index) => {
		const about = json.accessors[index], [Kind, most] = PARTS[about.componentType], wide = WIDTH[about.type];
		if (about.sparse) throw new Error("cannot read sparse numbers");
		const out = new Float64Array(about.count * wide);
		if (about.bufferView === undefined) return out;
		const view = json.bufferViews[about.bufferView], from = (view.byteOffset ?? 0) + (about.byteOffset ?? 0), size = Kind.BYTES_PER_ELEMENT, step = view.byteStride ?? size * wide;
		const data = new DataView(buffers[view.buffer].buffer, buffers[view.buffer].byteOffset + from);
		const read = { 5120: "getInt8", 5121: "getUint8", 5122: "getInt16", 5123: "getUint16", 5125: "getUint32", 5126: "getFloat32" }[about.componentType];
		for (let i = 0; i < about.count; i++) for (let k = 0; k < wide; k++) out[i * wide + k] = data[read](i * step + k * size, true) / (about.normalized ? most : 1);
		return out;
	};
	const parts = [], pivots = {};
	const walk = (index, above, path) => {
		const node = json.nodes[index], place = multiply(above, placeOf(node)), name = node.name ?? `node ${index}`;
		pivots[name] = place.slice(12, 15);
		if (node.mesh !== undefined) for (const one of json.meshes[node.mesh].primitives) {
			if ((one.mode ?? 4) !== 4) continue;
			const at = values(one.attributes.POSITION), up = one.attributes.NORMAL === undefined ? null : values(one.attributes.NORMAL);
			const corners = new Float64Array(at.length), normals = up && new Float64Array(at.length);
			for (let i = 0; i < at.length; i += 3) for (let r = 0; r < 3; r++) {
				corners[i + r] = place[r] * at[i] + place[4 + r] * at[i + 1] + place[8 + r] * at[i + 2] + place[12 + r];
				if (up) normals[i + r] = place[r] * up[i] + place[4 + r] * up[i + 1] + place[8 + r] * up[i + 2]; // right enough without uneven scales
			}
			const index = one.indices === undefined ? Uint32Array.from({ length: at.length / 3 }, (_, i) => i) : Uint32Array.from(values(one.indices));
			const mirrored = place[0] * (place[5] * place[10] - place[9] * place[6]) - place[4] * (place[1] * place[10] - place[9] * place[2]) + place[8] * (place[1] * place[6] - place[5] * place[2]) < 0;
			if (mirrored) for (let i = 0; i < index.length; i += 3) [index[i + 1], index[i + 2]] = [index[i + 2], index[i + 1]];
			const material = json.materials?.[one.material] ?? {};
			parts.push({ node: name, path: [...path, name], material: material.name ?? "no material", clear: material.alphaMode === "BLEND", both: Boolean(material.doubleSided), corners, normals, index });
		}
		for (const child of node.children ?? []) walk(child, place, [...path, name]);
	};
	for (const root of json.scenes?.[json.scene ?? 0]?.nodes ?? json.nodes.map((_, i) => i).filter((i) => !json.nodes.some((one) => one.children?.includes(i)))) walk(root, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1], []);
	return { parts, pivots };
}

// --- Geometry ------------------------------------------------------------------------------

export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const clamp = (v) => (v < 0 ? 0 : v > 1 ? 1 : v);

export function pointToTriangle(p, a, b, c) { // squared distance (Ericson, Real-Time Collision Detection)
	const ab = sub(b, a), ac = sub(c, a), ap = sub(p, a), d1 = dot(ab, ap), d2 = dot(ac, ap);
	const to = (q) => { const d = sub(p, q); return dot(d, d); }, on = (o, d, t) => to([o[0] + d[0] * t, o[1] + d[1] * t, o[2] + d[2] * t]);
	if (d1 <= 0 && d2 <= 0) return to(a);
	const bp = sub(p, b), d3 = dot(ab, bp), d4 = dot(ac, bp);
	if (d3 >= 0 && d4 <= d3) return to(b);
	const vc = d1 * d4 - d3 * d2;
	if (vc <= 0 && d1 >= 0 && d3 <= 0) return on(a, ab, d1 / (d1 - d3));
	const cp = sub(p, c), d5 = dot(ab, cp), d6 = dot(ac, cp);
	if (d6 >= 0 && d5 <= d6) return to(c);
	const vb = d5 * d2 - d1 * d6;
	if (vb <= 0 && d2 >= 0 && d6 <= 0) return on(a, ac, d2 / (d2 - d6));
	const va = d3 * d6 - d5 * d4;
	if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0) return on(b, sub(c, b), (d4 - d3) / (d4 - d3 + d5 - d6));
	const n = cross(ab, ac), away = dot(ap, n);
	return (away * away) / (dot(n, n) || 1e-30);
}

function edgeToEdge(p, q, r, s) { // squared distance of two stretches
	const d1 = sub(q, p), d2 = sub(s, r), w = sub(p, r), a = dot(d1, d1), e = dot(d2, d2), f = dot(d2, w);
	let t = 0, u = 0;
	if (a > 1e-18 && e > 1e-18) {
		const c = dot(d1, w), b = dot(d1, d2), wide = a * e - b * b;
		t = wide > 1e-18 ? clamp((b * f - c * e) / wide) : 0;
		u = (b * t + f) / e;
		if (u < 0) [u, t] = [0, clamp(-c / a)];
		else if (u > 1) [u, t] = [1, clamp((b - c) / a)];
	} else if (a > 1e-18) t = clamp(-dot(d1, w) / a);
	else if (e > 1e-18) u = clamp(f / e);
	const d = [w[0] + d1[0] * t - d2[0] * u, w[1] + d1[1] * t - d2[1] * u, w[2] + d1[2] * t - d2[2] * u];
	return dot(d, d);
}

function pierces(p, q, a, b, c) { // does the stretch from p to q go through the triangle?
	const d = sub(q, p), ab = sub(b, a), ac = sub(c, a), h = cross(d, ac), k = dot(ab, h);
	if (Math.abs(k) < 1e-18) return false;
	const s = sub(p, a), u = dot(s, h) / k;
	if (u < 0 || u > 1) return false;
	const g = cross(s, ab), v = dot(d, g) / k;
	if (v < 0 || u + v > 1) return false;
	const t = dot(ac, g) / k;
	return t >= 0 && t <= 1;
}

export function near(A, B, limit) { // are two triangles closer than the limit, or through each other?
	const most = limit * limit;
	for (const p of A) if (pointToTriangle(p, ...B) <= most) return true;
	for (const p of B) if (pointToTriangle(p, ...A) <= most) return true;
	for (let i = 0; i < 3; i++) for (let k = 0; k < 3; k++) if (edgeToEdge(A[i], A[(i + 1) % 3], B[k], B[(k + 1) % 3]) <= most) return true;
	for (let i = 0; i < 3; i++) if (pierces(A[i], A[(i + 1) % 3], ...B) || pierces(B[i], B[(i + 1) % 3], ...A)) return true;
	return false;
}

/** Triangles in boxes of a few centimetres, to find neighbours without asking everybody. */
class Boxes {
	constructor(size) {
		this.size = size;
		this.boxes = new Map();
	}
	*around(low, high) {
		const s = this.size;
		for (let x = Math.floor(low[0] / s); x <= Math.floor(high[0] / s); x++) for (let y = Math.floor(low[1] / s); y <= Math.floor(high[1] / s); y++) for (let z = Math.floor(low[2] / s); z <= Math.floor(high[2] / s); z++) yield (x + 512) * 1048576 + (y + 512) * 1024 + (z + 512);
	}
	add(value, low, high) {
		for (const key of this.around(low, high)) {
			const there = this.boxes.get(key);
			if (there) there.push(value);
			else this.boxes.set(key, [value]);
		}
	}
	find(low, high) {
		const out = new Set();
		for (const key of this.around(low, high)) for (const value of this.boxes.get(key) ?? []) out.add(value);
		return out;
	}
}

export class Sorted { // small things in small boxes, or a finely built tyre fills one box with thousands
	constructor(...sizes) { this.levels = sizes.map((size) => new Boxes(size)); }
	add(value, low, high) {
		const wide = Math.max(high[0] - low[0], high[1] - low[1], high[2] - low[2]);
		(this.levels.find((one) => one.size >= wide) ?? this.levels.at(-1)).add(value, low, high);
	}
	find(low, high) { return this.levels.flatMap((one) => [...one.find(low, high)]); }
}

class Groups { // who belongs together
	constructor(many) { this.of = Uint32Array.from({ length: many }, (_, i) => i); }
	top(i) {
		while (this.of[i] !== i) i = this.of[i] = this.of[this.of[i]];
		return i;
	}
	join(a, b) {
		[a, b] = [this.top(a), this.top(b)];
		if (a !== b) this.of[Math.max(a, b)] = Math.min(a, b);
	}
}

// --- The inspection --------------------------------------------------------------------------

export function inspect({ parts, pivots }, size = null) {
	const findings = [], facts = {};
	const say = (what, bad, words, list = []) => findings.push({ what, bad, words, list });
	// One list of points, with equal places counted once whatever their normals and textures.
	const spots = [], known = new Map(), tris = [];
	for (const [p, part] of parts.entries()) {
		const own = new Uint32Array(part.corners.length / 3);
		for (let i = 0; i < own.length; i++) {
			const at = [part.corners[i * 3], part.corners[i * 3 + 1], part.corners[i * 3 + 2]], key = `${Math.round(at[0] * 2e4)},${Math.round(at[1] * 2e4)},${Math.round(at[2] * 2e4)}`;
			if (!known.has(key)) known.set(key, spots.push(at) - 1);
			own[i] = known.get(key);
		}
		for (let i = 0; i < part.index.length; i += 3) tris.push({ part: p, v: [own[part.index[i]], own[part.index[i + 1]], own[part.index[i + 2]]], own: [0, 1, 2].map((k) => part.index[i + k]) });
	}
	const corner = (t) => t.v.map((i) => spots[i]);
	let low = [Infinity, Infinity, Infinity], high = [-Infinity, -Infinity, -Infinity];
	const used = new Set(tris.flatMap((t) => t.v));
	for (const i of used) for (let k = 0; k < 3; k++) {
		low[k] = Math.min(low[k], spots[i][k]);
		high[k] = Math.max(high[k], spots[i][k]);
	}

	// How much there is
	const by = (name) => {
		const out = {};
		for (const t of tris) out[parts[t.part][name]] = (out[parts[t.part][name]] ?? 0) + 1;
		return Object.entries(out).sort((a, b) => b[1] - a[1]);
	};
	Object.assign(facts, { triangles: tris.length, nodes: by("node"), materials: by("material"), size: [high[0] - low[0], high[1] - low[1], high[2] - low[2]] });

	// Size
	const wheels = ["fl", "fr", "bl", "br"].map((one) => pivots["wheel_" + one]);
	if (size) {
		const list = [], check = (name, is, should, share) => {
			const off = is / should - 1;
			if (Math.abs(off) > share) list.push(`${name} is ${(is * 1000).toFixed(0)} mm, not ${(should * 1000).toFixed(0)} (${off > 0 ? "+" : ""}${(off * 100).toFixed(1)} %)`);
		};
		check("length", facts.size[2], size.long, 0.01);
		if (size.high) check("height", facts.size[1], size.high, 0.015);
		if (wheels.every(Boolean)) {
			check("wheelbase", Math.abs(wheels[0][2] - wheels[2][2]), size.wheelbase, 0.01);
			check("front track", Math.abs(wheels[0][0] - wheels[1][0]), size.tracks[0], 0.015);
			check("rear track", Math.abs(wheels[2][0] - wheels[3][0]), size.tracks[1], 0.015);
		} else list.push("wheel_fl, wheel_fr, wheel_bl and wheel_br are not all there, so the wheelbase cannot be measured");
		const wide = widthOf("body");
		if (wide) check("width of the body", wide, size.wide, 0.015);
		say("size", list.length > 0, list.length ? "The size is off" : "The size fits the real car", list);
	}
	function widthOf(name) { // without mirrors, which stand out by themselves
		const xs = tris.filter((t) => parts[t.part].path.some((one) => one === name || one.startsWith(name + "_"))).flatMap((t) => t.v.map((i) => spots[i][0]));
		return xs.length ? xs.reduce((a, b) => Math.max(a, b)) - xs.reduce((a, b) => Math.min(a, b)) : 0;
	}

	// Triangles without an area, faces inside out, edges with three sides
	const edges = new Map();
	let thin = 0, against = 0;
	for (const [i, t] of tris.entries()) {
		// Its own corners: welding makes fine bevels look empty.
		const list = parts[t.part].normals, [a, b, c] = t.own.map((v) => parts[t.part].corners.subarray(v * 3, v * 3 + 3)), n = cross(sub(b, a), sub(c, a)), area = Math.hypot(...n) / 2;
		t.area = area;
		t.n0 = area > 0 ? n.map((v) => v / (2 * area)) : [0, 0, 0];
		if (area < 1e-14) {
			thin++;
			continue;
		}
		if (list) {
			const mean = [0, 1, 2].map((k) => list[t.own[0] * 3 + k] + list[t.own[1] * 3 + k] + list[t.own[2] * 3 + k]);
			if (dot(mean, t.n0) < 0) against++;
		}
		for (let k = 0; k < 3; k++) {
			if (t.v[k] === t.v[(k + 1) % 3]) continue;
			const [p, q] = [t.v[k], t.v[(k + 1) % 3]], key = p < q ? p * 4194304 + q : q * 4194304 + p;
			const there = edges.get(key) ?? edges.set(key, []).get(key);
			there.push(p < q ? i : ~i);
		}
	}
	say("empty triangles", thin > tris.length * 0.001, thin ? `${thin} triangles have no area` : "No empty triangles");
	say("normals", against > 0, against ? `${against} faces are lit from their back side` : "Light falls on the right side of every face");
	let turned = 0, many = 0, open = 0;
	const turnedAt = {};
	for (const there of edges.values()) {
		if (there.length === 1) open++;
		else if (there.length > 2) many++;
		else if (there[0] >= 0 === there[1] >= 0) {
			turned++;
			const name = parts[tris[there[0] < 0 ? ~there[0] : there[0]].part].node;
			turnedAt[name] = (turnedAt[name] ?? 0) + 1;
		}
	}
	say("inside out", turned > 0, turned ? `${turned} edges join faces that look opposite ways` : "Neighbouring faces look the same way", Object.entries(turnedAt).sort((a, b) => b[1] - a[1]).map(([name, n]) => `${name}: ${n}`));
	facts.edges = { open, many };

	// Pieces: what hangs together by shared points, then by touching
	const pieces = new Groups(spots.length);
	for (const t of tris) {
		pieces.join(t.v[0], t.v[1]);
		pieces.join(t.v[1], t.v[2]);
	}
	const clusters = new Groups(spots.length), boxes = new Sorted(0.006, 0.05);
	const reach = tris.map((t) => {
		const c = corner(t);
		return [0, 1].map((end) => [0, 1, 2].map((k) => (end ? Math.max(c[0][k], c[1][k], c[2][k]) : Math.min(c[0][k], c[1][k], c[2][k]))));
	});
	for (const [i, t] of tris.entries()) {
		t.piece = pieces.top(t.v[0]);
		boxes.add(i, ...reach[i]);
	}
	const wider = ([a, b], by) => [a.map((v) => v - by), b.map((v) => v + by)];
	const apart = (a, b, by) => a[0].some((v, k) => v > b[1][k] + by) || a[1].some((v, k) => v < b[0][k] - by);
	for (const [i, t] of tris.entries()) {
		for (const j of boxes.find(...wider(reach[i], TOUCH))) {
			const o = tris[j];
			if (j <= i || o.piece === t.piece || clusters.top(o.piece) === clusters.top(t.piece) || apart(reach[i], reach[j], TOUCH)) continue;
			if (near(corner(t), corner(o), TOUCH)) clusters.join(o.piece, t.piece);
		}
	}
	const islands = new Map();
	for (const [i, t] of tris.entries()) {
		const key = clusters.top(t.piece), one = islands.get(key) ?? islands.set(key, { tris: 0, area: 0, names: new Set(), low: [Infinity, Infinity, Infinity], high: [-Infinity, -Infinity, -Infinity] }).get(key);
		one.tris++;
		one.area += t.area;
		one.names.add(`${parts[t.part].node}, ${parts[t.part].material}`);
		for (let k = 0; k < 3; k++) {
			one.low[k] = Math.min(one.low[k], reach[i][0][k]);
			one.high[k] = Math.max(one.high[k], reach[i][1][k]);
		}
	}
	const all = [...islands.values()].sort((a, b) => b.area - a.area), where = (one) => `x ${((one.low[0] + one.high[0]) / 2).toFixed(2)}, y ${((one.low[1] + one.high[1]) / 2).toFixed(2)}, z ${((one.low[2] + one.high[2]) / 2).toFixed(2)}, ${one.high.map((v, k) => ((v - one.low[k]) * 1000).toFixed(0)).join(" × ")} mm`;
	const loose = all.slice(1).filter((one) => ![...one.names].every((name) => /^wheel/.test(name))); // wheels turn on axles that need not touch them
	say("floating", loose.length > 0, loose.length ? `${loose.length} pieces touch nothing (nothing within ${TOUCH * 1000} mm)` : "Every piece is fastened to the car", loose.map((one) => `${[...one.names].slice(0, 2).join(" and ")}: ${where(one)}, ${one.tris} triangles`));

	// Lamps: walk round the rim of each and look for a gap
	const lampPieces = new Map();
	for (const t of tris) {
		const words = `${parts[t.part].node} ${parts[t.part].material}`;
		if (LAMP.test(words) && !NOT_LAMP.test(words)) (lampPieces.get(t.piece) ?? lampPieces.set(t.piece, []).get(t.piece)).push(t);
	}
	const gaps = [];
	for (const [piece, those] of lampPieces) {
		const points = [...new Set(those.flatMap((t) => t.v))].map((i) => spots[i]);
		const mid = [0, 1, 2].map((k) => points.reduce((sum, p) => sum + p[k], 0) / points.length);
		const span = [0, 1, 2].map((k) => Math.max(...points.map((p) => p[k])) - Math.min(...points.map((p) => p[k])));
		if (Math.max(...span) < 0.03) continue; // the ribs of a lens
		const flat = span.indexOf(Math.min(...span)), [u, v] = [0, 1, 2].filter((k) => k !== flat);
		const rim = Array.from({ length: 24 }, () => []);
		const samples = those.flatMap((t) => { // every few millimetres, or a large flat lens has no points where it meets the body
			const [a, b, c] = corner(t), steps = Math.min(60, Math.max(1, Math.ceil(Math.sqrt(Math.max(dot(sub(b, a), sub(b, a)), dot(sub(c, a), sub(c, a)), dot(sub(c, b), sub(c, b)))) / 0.004))), out = [];
			for (let i = 0; i <= steps; i++) for (let j = 0; i + j <= steps; j++) out.push(a.map((v, k) => v + ((b[k] - v) * i + (c[k] - v) * j) / steps));
			return out;
		});
		for (const p of samples) rim[Math.floor(((Math.atan2(p[v] - mid[v], p[u] - mid[u]) / Math.PI + 1) / 2) * 24) % 24].push(p);
		let worst = 0;
		for (const those of rim) {
			if (!those.length) continue;
			const far = (p) => Math.hypot(p[u] - mid[u], p[v] - mid[v]), edge = Math.max(...those.map(far));
			const outer = those.filter((p) => far(p) > edge * 0.96);
			let best = Infinity;
			for (const reach of [FLUSH, 0.03]) { // close by first: most lamps sit where they should, and then that is the end of it
				for (const p of outer) {
					for (const j of boxes.find(p.map((v) => v - reach), p.map((v) => v + reach))) if (tris[j].piece !== piece) best = Math.min(best, pointToTriangle(p, ...corner(tris[j])));
					if (best <= FLUSH * FLUSH) break;
				}
				if (best <= FLUSH * FLUSH) break;
			}
			const gap = Math.min(0.03, Math.sqrt(best));
			worst = Math.max(worst, gap);
		}
		if (worst > FLUSH) gaps.push({ worst, words: `${parts[those[0].part].node}, ${parts[those[0].part].material}, at x ${mid[0].toFixed(2)}, y ${mid[1].toFixed(2)}, z ${mid[2].toFixed(2)}: ${worst >= 0.03 ? "over 30" : (worst * 1000).toFixed(1)} mm from anything on one side` });
	}
	gaps.sort((a, b) => b.worst - a.worst);
	say("lamps", gaps.length > 0, !lampPieces.size ? "No lamps found by their names" : gaps.length ? `${gaps.length} of ${lampPieces.size} lamp pieces do not meet what is round them` : `All ${lampPieces.size} lamp pieces meet what is round them`, gaps.map((one) => one.words));
	if (!lampPieces.size) findings.at(-1).bad = Boolean(size); // a single part need not have any

	// Two surfaces in the same place flicker
	const fights = new Map();
	for (const [i, t] of tris.entries()) {
		if (t.area < 1e-6) continue;
		const c = corner(t), mid = [0, 1, 2].map((k) => (c[0][k] + c[1][k] + c[2][k]) / 3);
		for (const j of boxes.find(mid.map((v) => v - SAME), mid.map((v) => v + SAME))) {
			const o = tris[j];
			if (j === i || o.area < 1e-6 || Math.abs(dot(t.n0, o.n0)) < 0.999 || o.v.filter((v) => t.v.includes(v)).length === 2) continue;
			// Back to back is the two sides of a thin sheet, unless both sides of either are drawn.
			if (dot(t.n0, o.n0) < 0 && !parts[t.part].both && !parts[o.part].both) continue;
			const there0 = corner(o), away = pointToTriangle(mid, ...there0), above = dot(o.n0, [0, 1, 2].map((k) => mid[k] - there0[0][k]));
			if (away > SAME * SAME || away - above * above > ASIDE * ASIDE) continue; // beside it is no fight, only on top of it
			const name = [t, o].map((one) => `${parts[one.part].node}, ${parts[one.part].material}`).sort().join("  with  ");
			const there = fights.get(name) ?? fights.set(name, { area: 0, at: mid }).get(name);
			there.area += t.area / 2;
			break;
		}
	}
	const fighting = [...fights].filter(([, one]) => one.area > 1e-4).sort((a, b) => b[1].area - a[1].area);
	say("flicker", fighting.length > 0, fighting.length ? "Surfaces lie on top of each other and will flicker" : "No two surfaces lie in the same place", fighting.map(([name, one]) => `${name}: ${(one.area * 1e4).toFixed(0)} cm², near x ${one.at[0].toFixed(2)}, y ${one.at[1].toFixed(2)}, z ${one.at[2].toFixed(2)}`));

	// Left and right
	const grid = new Set(), key = (p, dx = 0, dy = 0, dz = 0) => `${Math.round(p[0] / 0.004) + dx},${Math.round(p[1] / 0.004) + dy},${Math.round(p[2] / 0.004) + dz}`;
	const outside = [...new Set(tris.filter((t) => parts[t.part].path.some((one) => /^body/.test(one))).flatMap((t) => t.v))].map((i) => spots[i]);
	for (const p of outside) grid.add(key(p));
	const middle = wheels.every(Boolean) ? (wheels[0][0] + wheels[1][0]) / 2 : (low[0] + high[0]) / 2;
	let odd = 0;
	for (const p of outside) {
		const m = [2 * middle - p[0], p[1], p[2]];
		let found = false;
		for (let d = 0; d < 27 && !found; d++) found = grid.has(key(m, (d % 3) - 1, (Math.floor(d / 3) % 3) - 1, Math.floor(d / 9) - 1));
		odd += Number(!found);
	}
	if (outside.length) say("symmetry", odd / outside.length > 0.12, `${((1 - odd / outside.length) * 100).toFixed(0)} % of the body has its twin on the other side`);

	// Wheels turn round their own middle and stand on the same ground
	if (wheels.every(Boolean)) {
		const list = [], bottoms = [];
		for (const name of ["fl", "fr", "bl", "br"]) {
			const points = tris.filter((t) => parts[t.part].path.includes("wheel_" + name)).flatMap((t) => t.v).map((i) => spots[i]);
			if (!points.length) continue;
			const ends = [1, 2].map((k) => [points.reduce((a, p) => Math.min(a, p[k]), Infinity), points.reduce((a, p) => Math.max(a, p[k]), -Infinity)]);
			const off = Math.hypot((ends[0][0] + ends[0][1]) / 2 - pivots["wheel_" + name][1], (ends[1][0] + ends[1][1]) / 2 - pivots["wheel_" + name][2]);
			if (off > 0.003) list.push(`wheel_${name} turns ${(off * 1000).toFixed(0)} mm beside its middle, so it will wobble`);
			bottoms.push(ends[0][0]);
		}
		if (bottoms.length === 4 && Math.max(...bottoms) - Math.min(...bottoms) > 0.006) list.push(`the wheels do not stand on one level: ${((Math.max(...bottoms) - Math.min(...bottoms)) * 1000).toFixed(0)} mm apart`);
		if (bottoms.length) say("wheels", list.length > 0, list.length ? "The wheels are not right" : "The wheels turn round their middle and stand level", list);
	}
	return { findings, facts };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const [file, ...rest] = process.argv.slice(2), about = rest.find((one) => one.endsWith(".json")), most = rest.includes("more") ? Infinity : 6;
	if (!file) throw new Error("say which model");
	const { findings, facts } = inspect(readCar(file), about ? JSON.parse(readFileSync(about, "utf8")).size : null);
	const several = (list) => list.slice(0, Math.min(most, 12)).map(([name, n]) => `${name} ${n}`).join(", ") + (list.length > Math.min(most, 12) ? `, and ${list.length - Math.min(most, 12)} more` : "");
	console.log(`${facts.triangles} triangles, ${facts.size.map((v) => v.toFixed(3)).join(" × ")} m (wide, high, long), ${facts.edges.open} open edges, ${facts.edges.many} with more than two sides`);
	console.log("  by part:", several(facts.nodes));
	console.log("  by material:", several(facts.materials));
	for (const one of findings) {
		console.log(`${one.bad ? "FAIL" : "ok  "} ${one.words}`);
		for (const line of one.list.slice(0, most)) console.log("       " + line);
		if (one.list.length > most) console.log(`       and ${one.list.length - most} more`);
	}
	process.exitCode = findings.some((one) => one.bad) ? 1 : 0;
}
