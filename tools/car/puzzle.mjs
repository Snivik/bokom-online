#!/usr/bin/env node
// Checks that a car is a puzzle of parts somebody could make, and that the parts fit each other.
//
//   node tools/car/puzzle.mjs <model.glb or .gltf> docs/cars/<id>/puzzle.json [more]
//
// puzzle.json names every part and says how it is made, what holds it, and which neighbours it meets
// (see "The car is a puzzle" in .claude/skills/build-car/references/modelling.md). This program
// measures whether the model keeps to that. inspect.mjs checks what is true of any model; this one
// checks the rules of the factory. Ends with code 1 if something is wrong.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { cross, dot, near, pointToTriangle, readCar, Sorted, sub } from "./inspect.mjs";

const MADE = ["sheet", "strip", "rubber", "glass", "cast", "turned", "wire"];
const TOUCH = 0.002; // metres: closer than this counts as fastened
const EVEN = 0.0012; // how much a gap may differ from its width
const STEP = 0.0012; // how far neighbours that should be level may lie above each other
const TURN = 5; // degrees between the faces of two such neighbours
const QUIET = 0.8; // degrees that calm metal may differ from the calm surface round it
const THICK = 0.005; // metres: a face that looks away from the press so close behind one that looks at it is the back of the sheet
const HEM = 0.03; // metres from the edge of a sheet where its folded rim is allowed to look away from the press

const unit = (v) => { const long = Math.hypot(...v) || 1; return v.map((k) => k / long); };
const add = (a, b, t = 1) => [a[0] + b[0] * t, a[1] + b[1] * t, a[2] + b[2] * t];
const angle = (a, b) => (Math.acos(Math.max(-1, Math.min(1, dot(a, b)))) * 180) / Math.PI;
const mm = (v) => (v * 1000).toFixed(1);
const place = (p) => `x ${p[0].toFixed(2)}, along ${(-p[2]).toFixed(2)}, high ${p[1].toFixed(2)}`;
const share = (list, t) => list[Math.min(list.length - 1, Math.max(0, Math.round((list.length - 1) * t)))];

/** The other side's name, or null for a part that has none. */
export function twin(name) {
	const other = name.replace(/_(fr|br|r)(?=_|$)/, (_, side) => ({ r: "_l", fr: "_fl", br: "_bl" })[side]);
	return other === name ? null : other;
}

/** The list with both sides written out. */
export function whole(puzzle) {
	const out = {};
	for (const [name, one] of Object.entries(puzzle)) {
		out[name] = one;
		if (!one.both) continue;
		const other = twin(name), there = (n) => (puzzle[n]?.both ? twin(n) : n), keys = (o) => Object.fromEntries(Object.entries(o ?? {}).map(([k, v]) => [there(k), v]));
		if (!other) throw new Error(`${name} is on both sides, so its name needs _r, _fr or _br in it`);
		out[other] = { ...one, mirrors: name, press: one.press && (Array.isArray(one.press[0]) ? one.press.map(([x, y, z]) => [-x, y, z]) : [-one.press[0], one.press[1], one.press[2]]), held_by: (one.held_by ?? []).map(([n, how]) => [there(n), how]), gaps: keys(one.gaps), level_with: Array.isArray(one.level_with) ? one.level_with.map(there) : keys(one.level_with) };
	}
	return out;
}

/** All triangles of each listed part, with equal places counted once. */
function collect(parts, list) {
	const out = {}, strangers = {};
	for (const part of parts) {
		const names = part.path.map((n) => n.replace(/\.\d{3}$/, "")), name = names.findLast((n) => n in list);
		if (!name) {
			strangers[names.at(-1)] = (strangers[names.at(-1)] ?? 0) + part.index.length / 3;
			continue;
		}
		const one = (out[name] ??= { spots: [], light: [], known: new Map(), tris: [] }), own = [];
		for (let i = 0; i < part.corners.length; i += 3) {
			const at = [...part.corners.subarray(i, i + 3)], key = at.map((v) => Math.round(v * 5e4)).join();
			if (!one.known.has(key)) {
				one.known.set(key, one.spots.push(at) - 1);
				one.light.push([]);
			}
			own.push(one.known.get(key));
			if (part.normals) one.light[own.at(-1)].push(unit([...part.normals.subarray(i, i + 3)]));
		}
		for (let i = 0; i < part.index.length; i += 3) {
			const v = [0, 1, 2].map((k) => own[part.index[i + k]]), [a, b, c] = v.map((k) => one.spots[k]), n = cross(sub(b, a), sub(c, a)), area = Math.hypot(...n) / 2;
			if (area > 1e-12) one.tris.push({ v, n: unit(n), area });
		}
	}
	for (const one of Object.values(out)) {
		one.boxes = new Sorted(0.02, 0.15);
		one.tris.forEach((t, i) => one.boxes.add(i, ...reach(t.v.map((k) => one.spots[k]))));
		const edges = new Map();
		for (const t of one.tris) for (let k = 0; k < 3; k++) {
			const [p, q] = [t.v[k], t.v[(k + 1) % 3]].sort((a, b) => a - b), key = p * 4194304 + q;
			edges.set(key, (edges.get(key) ?? 0) + 1);
		}
		one.rim = new Sorted(0.03);
		for (const [key, many] of edges) if (many === 1) for (const i of [Math.floor(key / 4194304), key % 4194304]) one.rim.add(i, one.spots[i], one.spots[i]);
	}
	return { made: out, strangers };
}

const reach = (corners) => [[0, 1, 2].map((k) => Math.min(...corners.map((c) => c[k]))), [0, 1, 2].map((k) => Math.max(...corners.map((c) => c[k])))];
const around = (p, by) => [p.map((v) => v - by), p.map((v) => v + by)];

/** How far a place is from a part, looking no further than `most`. */
function far(p, one, most) {
	let best = most * most;
	for (const i of one.boxes.find(...around(p, most))) best = Math.min(best, pointToTriangle(p, ...one.tris[i].v.map((k) => one.spots[k])));
	return Math.sqrt(best);
}

/** Which way the metal faces round a place: the way of most of it, so that folded rims do not count. */
function face(p, one, press = null, by = 0.03) {
	const there = [...one.boxes.find(...around(p, by))].map((i) => one.tris[i]).filter((t) => t.v.some((k) => Math.hypot(...sub(one.spots[k], p)) < by));
	let way = press; // a sheet with a lining behind it has two faces, and the press knows which is the outer one
	for (let round = 0; round < 4; round++) {
		const sum = [0, 0, 0];
		for (const t of there) if (!way || dot(t.n, way) > (way === press ? 0.1 : 0.6)) for (let k = 0; k < 3; k++) sum[k] += t.n[k] * t.area;
		way = unit(sum);
	}
	return way;
}

/** Directions in which a set of triangles spreads: eigenvalues of their faces, largest first. */
function spread(tris) {
	const m = [[0, 0, 0], [0, 0, 0], [0, 0, 0]];
	let sum = 0;
	for (const t of tris) {
		sum += t.area;
		for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) m[r][c] += t.n[r] * t.n[c] * t.area;
	}
	for (const row of m) for (let c = 0; c < 3; c++) row[c] /= sum || 1;
	const v = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
	for (let round = 0; round < 24; round++) for (const [p, q] of [[0, 1], [0, 2], [1, 2]]) { // Jacobi
		if (Math.abs(m[p][q]) < 1e-15) continue;
		const theta = (m[q][q] - m[p][p]) / (2 * m[p][q]), t = Math.sign(theta || 1) / (Math.abs(theta) + Math.hypot(theta, 1)), c = 1 / Math.hypot(t, 1), s = t * c;
		for (let k = 0; k < 3; k++) [m[k][p], m[k][q]] = [c * m[k][p] - s * m[k][q], s * m[k][p] + c * m[k][q]];
		for (let k = 0; k < 3; k++) [m[p][k], m[q][k]] = [c * m[p][k] - s * m[q][k], s * m[p][k] + c * m[q][k]];
		for (let k = 0; k < 3; k++) [v[k][p], v[k][q]] = [c * v[k][p] - s * v[k][q], s * v[k][p] + c * v[k][q]];
	}
	return [0, 1, 2].map((k) => ({ much: Math.max(0, m[k][k]), way: v.map((row) => row[k]) })).sort((a, b) => b.much - a.much);
}

function solve(m, b) { // small systems, Gauss
	const n = b.length;
	for (let i = 0; i < n; i++) {
		let top = i;
		for (let r = i + 1; r < n; r++) if (Math.abs(m[r][i]) > Math.abs(m[top][i])) top = r;
		if (Math.abs(m[top][i]) < 1e-14) return null;
		[m[i], m[top], b[i], b[top]] = [m[top], m[i], b[top], b[i]];
		for (let r = i + 1; r < n; r++) {
			const f = m[r][i] / m[i][i];
			for (let c = i; c < n; c++) m[r][c] -= f * m[i][c];
			b[r] -= f * b[i];
		}
	}
	for (let i = n - 1; i >= 0; i--) {
		for (let c = i + 1; c < n; c++) b[i] -= m[i][c] * b[c];
		b[i] /= m[i][i];
	}
	return b;
}

/** Degrees by which the light at a place differs from the calmest surface through what lies round it. Null at an edge. */
function unrest(p, light, one, by = 0.045) {
	const near_ = [];
	for (const i of one.boxes.find(...around(p, by))) for (const k of one.tris[i].v) if (Math.hypot(...sub(one.spots[k], p)) < by && one.light[k].length === 1) near_.push(k);
	const those = [...new Set(near_)];
	if (those.length < 14 || those.some((k) => angle(one.light[k][0], light) > 14)) return null; // a crease or a rim: meant to turn
	const u = unit(cross(light, Math.abs(light[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0])), w = cross(light, u);
	// Slopes of the light, fitted by straight changes: a calm surface turns the light evenly.
	const m = [[0, 0, 0], [0, 0, 0], [0, 0, 0]], bu = [0, 0, 0], bw = [0, 0, 0];
	for (const k of those) {
		const d = sub(one.spots[k], p), n = one.light[k][0], row = [1, dot(d, u) / by, dot(d, w) / by], high = dot(n, light);
		for (let r = 0; r < 3; r++) {
			for (let c = 0; c < 3; c++) m[r][c] += row[r] * row[c];
			bu[r] += (row[r] * dot(n, u)) / high;
			bw[r] += (row[r] * dot(n, w)) / high;
		}
	}
	const a = solve(m.map((r) => [...r]), bu), b = solve(m.map((r) => [...r]), bw);
	return a && b ? (Math.atan(Math.hypot(a[0], b[0])) * 180) / Math.PI : null;
}

export function check({ parts }, puzzle) {
	const findings = [], say = (what, list, good, bad) => findings.push({ what, bad: list.length > 0, words: list.length ? bad : good, list });
	const list = whole(puzzle), { made, strangers } = collect(parts, list), names = Object.keys(list).filter((n) => made[n]);
	const strokes = (press) => (Array.isArray(press[0]) ? press : [press]).map(([x, y, z]) => unit([x, z, -y])); // Blender's axes to those of the file
	const from = (press) => strokes(press)[0];

	// The list itself
	const words = [];
	for (const [name, one] of Object.entries(list)) {
		if (!MADE.includes(one.made)) words.push(`${name}: "${one.made}" is no way of making things (${MADE.join(", ")})`);
		if (one.made === "sheet" && !one.press) words.push(`${name}: a sheet needs the direction of its press`);
		if (!one.held_by?.length && !one.root) words.push(`${name}: nothing holds it`);
		for (const other of [...(one.held_by ?? []).map((h) => h[0]), ...Object.keys(one.gaps ?? {}), ...(Array.isArray(one.level_with) ? one.level_with : Object.keys(one.level_with ?? {}))]) if (!(other in list)) words.push(`${name} speaks of ${other}, which is not in the list`);
	}
	say("list", words, "The list is complete in itself", "The list does not hold together");
	say("missing", Object.keys(list).filter((n) => !made[n]), "Every part of the list is in the model", "Parts of the list are not in the model");
	say("strangers", Object.entries(strangers).sort((a, b) => b[1] - a[1]).map(([n, many]) => `${n}: ${many} triangles`), "Nothing is in the model that is not in the list", "Things in the model that nobody ordered");

	// Held: by what the list says, and in the end by the car
	const loose = [], held = new Set(names.filter((n) => list[n].root));
	const touches = (a, b) => {
		const [small, big] = made[a].tris.length < made[b].tris.length ? [made[a], made[b]] : [made[b], made[a]];
		return small.tris.some((t) => {
			const own = t.v.map((k) => small.spots[k]), [low, high] = reach(own);
			for (const i of big.boxes.find(low.map((v) => v - TOUCH), high.map((v) => v + TOUCH))) {
				const other = big.tris[i].v.map((k) => big.spots[k]), [l, h] = reach(other);
				if (l.some((v, k) => v > high[k] + TOUCH) || h.some((v, k) => v < low[k] - TOUCH)) continue;
				if (near(own, other, TOUCH)) return true;
			}
			return false;
		});
	};
	const hangs = names.map((n) => [n, (list[n].held_by ?? []).filter(([by]) => made[by] && touches(n, by)).map(([by]) => by)]);
	for (const [n, by] of hangs) if (!by.length && !list[n].root) loose.push(`${n} does not touch ${(list[n].held_by ?? []).map(([one, how]) => `${one} (${how})`).join(" or ") || "anything"}`);
	for (let more = true; more;) {
		more = false;
		for (const [n, by] of hangs) if (!held.has(n) && by.some((one) => held.has(one))) more = Boolean(held.add(n));
	}
	const carried = hangs.filter(([n, by]) => by.length && !held.has(n));
	if (loose.length && carried.length) loose.push(`${carried.length} more hang on those`); // mend the first ones, and these are held as well
	else for (const [n, by] of carried) loose.push(`${n} hangs on ${by.join(", ")}, which hangs on nothing`);
	say("held", loose, "Every part is held by the one that should hold it", "Parts that nothing holds");

	// What the press can do
	const under = [], restless = [];
	for (const n of names.filter((one) => list[one].made === "sheet")) {
		const one = made[n], ways = strokes(list[n].press); // some sheets need a second stroke
		let area = 0, worst = null;
		for (const t of one.tris) {
			if (ways.some((way) => dot(t.n, way) > -0.03)) continue;
			const p = one.spots[t.v[0]];
			const fold = list[n].fold ? list[n].fold / 1000 : HEM;
			if ([...one.rim.find(...around(p, fold))].some((i) => Math.hypot(...sub(one.spots[i], p)) < fold)) continue;
			if ([...one.boxes.find(...around(p, THICK))].some((i) => dot(one.tris[i].n, t.n) < -0.7 && pointToTriangle(p, ...one.tris[i].v.map((k) => one.spots[k])) < THICK ** 2)) continue;
			area += t.area;
			worst ??= p;
		}
		if (area > 2e-5) under.push(`${n}: ${(area * 1e4).toFixed(1)} cm² look away from the press, near ${place(worst)}`);
		if (list[n].mirrors) continue;
		// A sample is enough: unrest never comes alone.
		const step = Math.max(1, Math.floor(one.spots.length / 1500)), felt = [];
		let asked = 0;
		for (let i = 0; i < one.spots.length; i += step) {
			if (one.light[i].length !== 1) continue;
			const much = unrest(one.spots[i], one.light[i][0], one);
			if (much === null) continue;
			asked++;
			if (much > QUIET) felt.push([much, one.spots[i]]);
		}
		felt.sort((a, b) => b[0] - a[0]);
		if (asked >= 20 && felt.length > asked * (list[n].stamped ?? 1) / 100) restless.push(`${n}: ${((felt.length / asked) * 100).toFixed(0)} % of it ripples, by up to ${felt[0][0].toFixed(1)}° near ${place(felt[0][1])}`);
	}
	say("press", under, "The press gets out of every sheet", "Sheets that no press could make");
	say("calm", restless, "The metal is calm", "Metal that ripples");

	// Glass: flat, or bent one way
	const glass = [];
	for (const n of names.filter((one) => list[one].made === "glass")) {
		const main = spread(made[n].tris)[0].way, front = made[n].tris.filter((t) => Math.abs(dot(t.n, main)) > 0.7), [, second, third] = spread(front), off = (v) => (Math.asin(Math.sqrt(v.much)) * 180) / Math.PI;
		if (off(third) > 0.6) glass.push(`${n} is bent both ways, by ${off(third).toFixed(1)}° across its bend`);
		else if (!list[n].bent && off(second) > 0.6) glass.push(`${n} should be flat and turns by ${off(second).toFixed(1)}°`);
	}
	say("glass", glass, "All glass is flat or bent one way", "Glass that nobody could make");

	// Gaps and joints
	const gaps = [], steps = [];
	const seam = (a, b, wide) => { // places on the rim of a that face b, one for each stretch of 15 mm
		const cells = new Map(), one = made[a], other = made[b], most = wide + 0.008;
		for (const [i, p] of one.spots.entries()) {
			if (!other.boxes.find(...around(p, most)).length) continue;
			const d = far(p, other, most);
			if (d >= most - 1e-6) continue;
			const key = p.map((v) => Math.floor(v / 0.015)).join();
			if (!(cells.get(key)?.d <= d)) cells.set(key, { d, p, i });
		}
		return [...cells.values()];
	};
	for (const n of names) for (const [other, wide] of Object.entries(list[n].gaps ?? {})) {
		if (!made[other]) continue;
		const found = seam(n, other, wide / 1000);
		if (found.length < 3) {
			gaps.push(`${n} and ${other} should lie ${wide} mm apart and never come near each other`);
			continue;
		}
		// Each cell holds its nearest point. Cells that only graze the seam see it from further away.
		const near_ = found.filter((one) => found.every((o) => o === one || o.d >= one.d - 1e-9 || Math.hypot(...sub(o.p, one.p)) > 0.018)).sort((a, b) => a.d - b.d);
		const low = share(near_, 0.04), high = share(near_, 0.96);
		if (low.d < wide / 1000 - EVEN) gaps.push(`${n} and ${other}: ${mm(low.d)} instead of ${wide} mm near ${place(low.p)}`);
		if (high.d > wide / 1000 + EVEN) gaps.push(`${n} and ${other}: ${mm(high.d)} instead of ${wide} mm near ${place(high.p)}`);
	}
	say("gaps", gaps, "The gaps are even", "Gaps that are not as wide as they should be");
	for (const n of names) {
		const level = list[n].level_with ?? {}, pairs = Array.isArray(level) ? level.map((other) => [other, 0]) : Object.entries(level);
		for (const [other, much] of pairs) {
			const [by, bend] = [much, 0].flat(); // how far the other one lies above on purpose, and the angle they meet at on purpose
			if (!made[other]) continue;
			const wide = (list[n].gaps?.[other] ?? list[other].gaps?.[n] ?? 4) / 1000, found = [];
			for (const { p } of seam(n, other, wide)) {
				const a = face(p, made[n], list[n].press && from(list[n].press));
				// The nearest place of the other part, and the way it faces there
				let best = null, near_ = Infinity;
				for (const i of made[other].boxes.find(...around(p, wide + 0.012))) for (const k of made[other].tris[i].v) {
					const d = Math.hypot(...sub(made[other].spots[k], p));
					if (d < near_) [best, near_] = [made[other].spots[k], d];
				}
				if (!best) continue;
				const b = face(best, made[other], list[other].press && from(list[other].press)), way = unit(add(a, b)), top = (one, q) => { // the outer face next to the seam, not its rolled edge
					let high = -Infinity;
					for (const i of one.boxes.find(...around(q, 0.02))) for (const k of one.tris[i].v) {
						const d = sub(one.spots[k], q), up = dot(d, way);
						if (Math.abs(up) < 0.02 && Math.hypot(...add(d, way, -up)) < 0.008) high = Math.max(high, dot(sub(one.spots[k], p), way));
					}
					return high;
				};
				found.push({ p, turn: angle(a, b), step: top(made[other], best) - top(made[n], p) - by / 1000 });
			}
			if (!found.length) continue;
			const turn = share([...found].sort((a, b) => a.turn - b.turn), 0.92), step = share([...found].sort((a, b) => Math.abs(a.step) - Math.abs(b.step)), 0.92);
			if (Math.abs(step.step) > STEP) steps.push(`${other} lies ${mm(Math.abs(step.step))} mm ${step.step > 0 ? "above" : "below"} ${n}${by ? `, apart from the ${by} mm it should` : ""}, near ${place(step.p)}`);
			if (turn.turn > bend + TURN) steps.push(`${n} and ${other} meet at an angle of ${turn.turn.toFixed(0)}°${bend ? ` instead of ${bend}°` : ""} near ${place(turn.p)}`);
		}
	}
	say("joints", steps, "Neighbours carry on from each other", "Neighbours that do not line up");

	// The other side
	const uneven = [], compare = (a, b, hole) => {
		let worst = [0, null];
		const step = Math.max(1, Math.floor(a.spots.length / 700));
		for (let i = 0; i < a.spots.length; i += step) {
			const p = [-a.spots[i][0], a.spots[i][1], a.spots[i][2]];
			if (hole && (far(p, hole, 0.05) < 0.05 || far(a.spots[i], hole, 0.05) < 0.05)) continue; // a hole that only one side has
			const d = far(p, b, 0.02);
			if (d > worst[0]) worst = [d, p];
		}
		return worst;
	};
	for (const n of names) {
		if (list[n].one_side) continue;
		const other = list[n].mirrors ?? (list[n].both ? null : n);
		if (!other || !made[other]) continue;
		const [d, p] = compare(made[n], made[other], made[list[n].hole]);
		if (d > 0.0005) uneven.push(`${n}${other === n ? " differs between left and right" : ` is not the mirror image of ${other}`}: ${d >= 0.0199 ? "20 mm or more" : `${mm(d)} mm`} near ${place(p)}`);
	}
	say("straight", uneven, "The car is the same on both sides", "Crooked parts");
	return { findings, ok: findings.every((one) => !one.bad), parts: names.length };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const [model, list, more] = process.argv.slice(2);
	if (!model || !list) {
		console.error("node tools/car/puzzle.mjs <model.glb> docs/cars/<id>/puzzle.json [more]");
		process.exit(2);
	}
	const { findings, ok, parts } = check(readCar(model), JSON.parse(readFileSync(list, "utf8")));
	for (const one of findings) {
		console.log(`${one.bad ? "NO " : "ok "} ${one.words}`);
		for (const line of one.list.slice(0, more ? Infinity : 6)) console.log(`      ${line}`);
		if (!more && one.list.length > 6) console.log(`      and ${one.list.length - 6} more`);
	}
	console.log(`${parts} parts. ${ok ? "They make a car." : "They do not make a car yet."}`);
	process.exit(ok ? 0 : 1);
}
