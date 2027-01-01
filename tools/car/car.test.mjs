// The workshop that brings real cars into the game: node --test tools/car/car.test.mjs
import assert from "node:assert/strict";
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { execFile, spawnSync } from "node:child_process";
import { request } from "node:http";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { after, before, test, describe } from "node:test";
import { fileURLToPath } from "node:url";
import { drive, power, readModel } from "./feel.mjs";
import { inspect, readCar } from "./inspect.mjs";
import { check, twin } from "./puzzle.mjs";
import { read as readList, wrong as missing } from "./checklist.mjs";
import { loop, PLAIN, REVS } from "./voice.mjs";
import { wizard } from "./wizard.mjs";
import { masked, named } from "./plates.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const CARS = join(ROOT, "docs", "cars"), ids = readdirSync(CARS).filter((id) => existsSync(join(CARS, id, "car.json")));
const read = (...path) => JSON.parse(readFileSync(join(CARS, ...path), "utf8"));
const work = mkdtempSync(join(tmpdir(), "cars-"));
after(() => rmSync(work, { recursive: true, force: true }));

// --- Every dossier ---------------------------------------------------------------------------

for (const id of ids) test(`the dossier of ${id} fits together`, () => {
	const car = read(id, "car.json"), photos = new Map(read(id, "photos.json").map((one) => [one.id, one]));
	const model = readModel(readFileSync(join(ROOT, "game/car/car_model.gd"), "utf8"));
	const usable = (photo) => assert.ok(photos.has(photo) && !photos.get(photo).drop && !photos.get(photo).gone, `photo ${photo} is not in the list`);
	const once = (list, what) => assert.equal(new Set(list).size, list.length, `${what} has something twice`);
	once(car.steps.map((one) => one.id), "steps");
	const groups = car.steps.flatMap((one) => one.groups ?? []);
	once(groups.map((one) => one.id), "questions");
	for (const group of groups) {
		once(group.options.map((one) => one.id), group.id);
		assert.ok(["one", "many"].includes(group.kind), group.id);
		const liked = group.options.filter((one) => one.suggest).length;
		assert.ok(group.kind === "many" || liked === 1, `${group.id} needs one suggestion and has ${liked}`);
		for (const one of group.options) if (one.photo) usable(one.photo);
	}
	for (const list of [car.numbers, car.voices]) assert.equal(list.filter((one) => one.suggest).length, 1);
	for (const set of car.numbers) {
		for (const name of Object.keys(set.car)) assert.ok(name in model, `the game knows no ${name}`);
		const said = Number(/^(\d+) hp/.exec(set.note)[1]), is = power({ ...model, ...set.car })[0];
		assert.ok(Math.abs(said - is) <= 1, `${set.id} says ${said} hp and has ${is}`);
	}
	for (const one of photos.values()) if (!one.sound && one.file && !one.drop && one.view !== "yours") {
		assert.ok(car.views[one.view], `${one.id} has the unknown view "${one.view}"`);
		assert.ok(one.licence && one.author && one.page, `${one.id} does not say whose it is`);
	}
});

// --- Driving and sound -------------------------------------------------------------------------

for (const id of ids.filter((one) => existsSync(join(CARS, one, "checklist.json")))) test(`everything the owner picked for ${id} is in the game or on its list`, () => assert.deepEqual(missing(readList(id)), []));

// The repository is public, and people name their photos after the plate on it. None is quoted in this message on purpose.
for (const id of readdirSync(CARS).filter((id) => existsSync(join(CARS, id, "photos.json")))) test(`the photos of ${id} name no number plate`, () => {
	assert.deepEqual(read(id, "photos.json").filter(named).map((one) => one.id), [], "run: node tools/car/plates.mjs mask");
});

test("number plates in titles and links are found and masked", () => {
	for (const title of ["VAZ А000АА00 Town", "ваз а000аа 000", "A000AA00", "Lada К0000АА 2023", "к00-00АА", "00-00 ААА", "00-AA-00 Lada", "AA-00-AA", "00-AAA-0"]) {
		assert.ok(named({ title }), title);
		assert.ok(!named(masked({ title })), title);
	}
	for (const title of ["VAZ-2102", "Moscow car show 2017-05-20 VAZ-2101 red 01", "1977 Lada 1200 ES (123)", "99-999-9999 Kharkiv SAM 4321", "DF-ST-91-01386", "Lada 1300 S", "ВАЗ-2101 12-07", "ГАЗ-24 Волга"]) assert.ok(!named({ title }), title);
	const link = "https://commons.wikimedia.org/wiki/File:" + encodeURIComponent("VAZ_А000АА00_Town.jpg");
	assert.deepEqual(masked({ title: "VAZ А000АА00 Town", page: link, url: link, author: "Somebody" }, 7), { title: "VAZ (plate removed) Town", page: "https://commons.wikimedia.org/?curid=7", url: "https://commons.wikimedia.org/?curid=7", author: "Somebody" });
});

test("the list notices what got lost", () => {
	const all = readList("2101"), without = (change) => missing({ ...all, ...change }).join("\n");
	const lines = (id, change) => all.lines.flatMap((one) => (one.id === id ? (change ? [{ ...one, ...change }] : []) : [one]));
	const picks = (change) => ({ ...all.picks, ...change });
	assert.match(without({ lines: lines("stance=lower") }), /stance=lower: has no line.*A little lower/);
	assert.match(without({ lines: lines("stance=lower", { proof: [{ file: "game/car/car_kit.gd", has: '"low": 0\\.9' }] }) }), /stance=lower: is called done, but/);
	assert.match(without({ lines: lines("stance=lower", { proof: [], checked: undefined }) }), /without a proof/);
	assert.match(without({ lines: lines("found:toys-online", { state: "open", why: "" }) }), /open without a reason/);
	assert.match(without({ lines: lines("kinds=plain", { state: "dropped" }) }), /only the owner can drop/);
	assert.match(without({ lines: lines("note:driver#watch") }), /note:driver#: has no line/);
	assert.match(without({ picks: picks({ groups: { ...all.picks.groups, wheels: "caps" } }) }), /wheels=bare: nobody picked[\s\S]*wheels=caps: has no line/);
	assert.match(without({ picks: picks({ drive: { ...all.picks.drive, power: 1.1 } }) }), /drive=friends: is called done, but TORQUE differ/);
	assert.match(without({ picks: picks({ sound: { id: "tired", voice: { ...all.picks.sound.voice, exhaust: 2 } } }) }), /sound=tired: is called done, but .*bake it again/);
	assert.match(without({ finished: [...all.finished, 9] }), /still planned for step 9/);
});

test("the forecast drives like the game", () => {
	// Measured in the game with: godot --headless --path game -s res://tests/feel.gd -- numbers
	const car = readModel(readFileSync(join(ROOT, "game/car/car_model.gd"), "utf8"));
	const dry = drive(car, "asphalt", 60), snow = drive(car, "packed", 60);
	assert.ok(Math.abs(dry.to100 - 8.1) < 0.2, `asphalt ${dry.to100}`);
	assert.ok(Math.abs(snow.to100 - 8.8) < 0.2, `packed snow ${snow.to100}`);
	assert.ok(Math.abs(dry.top - 147) < 2, `top speed ${dry.top}`);
});

test("engine loops join without a click and stay in range", () => {
	const heard = read("2101", "heard.json");
	for (const voice of [PLAIN, { ...PLAIN, rasp: 1, uneven: 1.2, exhaust: 2.2, depth: 2, bright: 2 }]) for (const seat of [true, false]) for (const [revs, gas] of [[REVS[0], 0], [2430, 1], [REVS.at(-1), 1]]) {
		const samples = loop(heard, voice, revs, gas, seat);
		let peak = 0, step = 0;
		for (let i = 0; i < samples.length; i++) {
			assert.ok(Number.isFinite(samples[i]));
			peak = Math.max(peak, Math.abs(samples[i]));
			if (i) step = Math.max(step, Math.abs(samples[i] - samples[i - 1]));
		}
		assert.ok(peak > 0.05 && peak <= 1, `peak ${peak} at ${revs}`);
		assert.ok(Math.abs(samples[0] - samples.at(-1)) <= step * 1.05, `a click at ${revs}`);
	}
});

// --- The model checker ---------------------------------------------------------------------------

/** A car of boxes: { node, material, at: middle, size, turned: faces inside out, drop: sides left out } */
function build(name, boxes, pivots = {}) {
	const bytes = [], json = { asset: { version: "2.0" }, scene: 0, scenes: [{ nodes: [] }], nodes: [], meshes: [], materials: [], accessors: [], bufferViews: [], buffers: [] };
	let offset = 0;
	const put = (array, type, componentType) => {
		const data = Buffer.from(array.buffer);
		json.bufferViews.push({ buffer: 0, byteOffset: offset, byteLength: data.length });
		json.accessors.push({ bufferView: json.bufferViews.length - 1, componentType, count: array.length / { VEC3: 3, SCALAR: 1 }[type], type });
		bytes.push(data);
		offset += data.length;
		return json.accessors.length - 1;
	};
	for (const box of boxes) {
		const at = [], up = [], index = [], pivot = pivots[box.node] ?? [0, 0, 0];
		for (let axis = 0; axis < 3; axis++) for (const side of [-1, 1]) {
			const [u, v] = side > 0 ? [(axis + 1) % 3, (axis + 2) % 3] : [(axis + 2) % 3, (axis + 1) % 3], first = at.length / 3;
			for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
				const p = [0, 0, 0], n = [0, 0, 0];
				p[axis] = side; p[u] = a; p[v] = b; n[axis] = side;
				at.push(...p.map((one, k) => box.at[k] + (one * box.size[k]) / 2 - pivot[k]));
				up.push(...n);
			}
			const faces = [first, first + 1, first + 2, first, first + 2, first + 3];
			index.push(...(box.turned && axis === 0 && side > 0 ? faces.reverse() : faces));
		}
		json.materials.push({ name: box.material ?? "paint" });
		json.meshes.push({ primitives: [{ attributes: { POSITION: put(Float32Array.from(at), "VEC3", 5126), NORMAL: put(Float32Array.from(up), "VEC3", 5126) }, indices: put(Uint32Array.from(index), "SCALAR", 5125), material: json.materials.length - 1 }] });
		json.nodes.push({ name: box.node, mesh: json.meshes.length - 1, translation: pivot });
		json.scenes[0].nodes.push(json.nodes.length - 1);
	}
	const all = Buffer.concat(bytes);
	json.buffers.push({ byteLength: all.length, uri: "data:application/octet-stream;base64," + all.toString("base64") });
	const file = join(work, name + ".gltf");
	writeFileSync(file, JSON.stringify(json));
	return file;
}
const SIZE = { long: 4.0, wide: 1.6, wheelbase: 2.4, tracks: [1.4, 1.4] };
const WHEELS = { wheel_fl: [-0.7, 0.3, -1.2], wheel_fr: [0.7, 0.3, -1.2], wheel_bl: [-0.7, 0.3, 1.2], wheel_br: [0.7, 0.3, 1.2] };
const sound = () => [{ node: "body", at: [0, 0.8, 0], size: [1.6, 0.8, 4] }, ...[-0.6, 0.6].map((x, i) => ({ node: "lamp_head_" + "lr"[i], material: "glass", at: [x, 0.8, -1.999], size: [0.2, 0.2, 0.01] })),
	...Object.entries(WHEELS).map(([node, at]) => ({ node, material: "tyre", at, size: [0.18, 0.6, 0.6] }))];
const wrong = (file, size = SIZE) => inspect(readCar(file), size).findings.filter((one) => one.bad).map((one) => one.what);

test("a sound car passes the checker", () => assert.deepEqual(wrong(build("sound", sound(), WHEELS)), []));

test("the checker finds what is wrong", () => {
	const broken = (name, change, pivots = WHEELS) => {
		const boxes = sound();
		change(boxes);
		return wrong(build(name, boxes, pivots));
	};
	assert.deepEqual(broken("floating", (all) => all.push({ node: "handle", at: [0, 1.25, 0], size: [0.1, 0.04, 0.1] })), ["floating"]);
	assert.deepEqual(broken("fine work", (all) => all.push({ node: "body_rivet", at: [0, 1.2, 0], size: [0.00004, 0.00004, 0.00004] })), [], "small is not empty");
	assert.ok(broken("lamp", (all) => (all[1].at[2] = -2.015)).includes("lamps"));
	assert.ok(broken("tilted lamp", (all) => (all[1].at[0] = -0.71)).includes("lamps"), "a lamp that hangs over the corner");
	assert.deepEqual(broken("flicker", (all) => all.push({ node: "sticker", at: [0, 1.15, 0], size: [0.4, 0.1002, 0.4] })), ["flicker"]);
	assert.deepEqual(broken("planks", (all) => [0, 1, 2, 3].forEach((i) => all.push({ node: "body_plank" + i, at: [(i - 1.5) * 0.0006, 1.21, 0], size: [0.0006, 0.04, 0.8] }))), [], "narrow strips side by side do not lie on each other");
	assert.ok(broken("turned", (all) => (all[0].turned = true)).includes("inside out"));
	assert.ok(broken("long", (all) => (all[0].size[2] = 4.2)).includes("size"));
	assert.deepEqual(broken("wobble", () => {}, { ...WHEELS, wheel_fl: [-0.7, 0.32, -1.2] }), ["wheels"]);
	assert.ok(broken("crooked", (all) => (all[0].at[0] = 0.02)).includes("symmetry"));
});

/** A curved sheet over a field of width and height, seen from the right: how far out it lies at each place. */
function plate(name, [from, to], [low, high], out, side = 1) {
	const corners = [], normals = [], index = [], many = 40, h = 1e-4;
	for (let i = 0; i <= many; i++) for (let k = 0; k <= many; k++) {
		const along = from + ((to - from) * i) / many, up = low + ((high - low) * k) / many, n = [1, -(out(along, up + h) - out(along, up - h)) / (2 * h), -(out(along + h, up) - out(along - h, up)) / (2 * h)], long = Math.hypot(...n);
		corners.push(out(along, up) * side, up, along);
		normals.push((n[0] / long) * side, n[1] / long, n[2] / long);
		if (i < many && k < many) {
			const a = i * (many + 1) + k, faces = [a, a + 1, a + many + 1, a + 1, a + many + 2, a + many + 1];
			index.push(...(side > 0 ? faces : faces.reverse()));
		}
	}
	return { path: [name], node: name, corners: Float64Array.from(corners), normals: Float64Array.from(normals), index: Uint32Array.from(index) };
}

test("the puzzle check knows what a factory can make", () => {
	const calm = (along, up) => 0.8 - 0.3 * (up - 0.6) ** 2 - 0.02 * along ** 2, both = (name, ...rest) => [plate(name, ...rest), plate(twin(name), ...rest, -1)];
	const list = { door_fr: { made: "sheet", press: [1, 0, 0], both: true, root: true, gaps: { door_br: 4 }, level_with: ["door_br"] }, door_br: { made: "sheet", press: [1, 0, 0], both: true, root: true } };
	const car = (change = {}) => ({ parts: [...both("door_fr", [-0.6, -0.002], [0.4, 0.8], change.front ?? calm), ...both("door_br", [change.from ?? 0.002, 0.6], [0.4, 0.8], change.back ?? calm)] });
	const wrong_ = (model, puzzle = list) => check(model, puzzle).findings.filter((one) => one.bad).map((one) => one.what);
	assert.equal(twin("door_fr_trim"), "door_fl_trim");
	assert.equal(twin("bonnet"), null);
	assert.deepEqual(wrong_(car()), []);
	assert.deepEqual(wrong_(car({ from: 0.006 })), ["gaps"]);
	assert.ok(wrong_(car({ back: (a, u) => calm(a, u) + 0.003 })).includes("joints"), "a step");
	assert.ok(wrong_(car({ back: (a, u) => calm(a, u) - 0.2 * a })).includes("joints"), "a kink at the joint");
	const meant = { ...list, door_fr: { ...list.door_fr, level_with: { door_br: [0, 12] } } };
	assert.ok(!wrong_(car({ back: (a, u) => calm(a, u) - 0.2 * a }), meant).includes("joints"), "a kink that is meant");
	assert.ok(wrong_(car({ back: (a, u) => calm(a, u) - 0.5 * a }), meant).includes("joints"), "more of a kink than is meant");
	assert.ok(wrong_(car({ front: (a, u) => calm(a, u) + 0.0006 * Math.sin(a * 70) * Math.sin(u * 60) })).includes("calm"), "half a millimetre of waves");
	assert.ok(wrong_(car({ front: (a, u) => calm(a, u) - Math.max(0, u - 0.7) * 1.2 })).every((one) => one !== "press"), "a sharp crease can be pressed");
	const lid = (press, back) => { // a sheet, and behind it, turned round, its back
		const one = plate("lid", [-0.4, 0.4], [0.4, 0.8], calm), other = plate("lid", [-0.4, 0.4], [0.4, 0.8], (a, u) => calm(a, u) - back);
		for (let i = 0; i < other.index.length; i += 3) [other.index[i], other.index[i + 1]] = [other.index[i + 1], other.index[i]];
		return wrong_({ parts: back ? [one, { ...other, normals: other.normals.map((v) => -v) }] : [one] }, { lid: { made: "sheet", press, root: true, one_side: true } });
	};
	assert.deepEqual(lid([1, 0, 0]), []);
	assert.deepEqual(lid([-1, 0, 0]), ["press"], "it looks away from the press");
	assert.deepEqual(lid([[-1, 0, 0], [1, 0, 0]]), [], "a second stroke gets it");
	assert.deepEqual(lid([1, 0, 0], 0.002), [], "2 mm behind it is the back of the same sheet");
	assert.deepEqual(lid([1, 0, 0], 0.05), ["press"], "5 cm behind it is something else");
	const rim = (more) => wrong_({ parts: [plate("lid", [-0.4, 0.4], [0.4, 0.8], (a, u) => calm(a, u) + Math.max(0, u - 0.765) * 1.5)] }, { lid: { made: "sheet", press: [0.5, 0, 1], root: true, one_side: true, ...more } }).includes("press");
	assert.ok(rim({}), "a rim that leans in too far");
	assert.ok(!rim({ fold: 70 }), "unless it is folded in that deep, and the list says so");
	const field = (more) => wrong_({ parts: [plate("lid", [-0.4, 0.4], [0.4, 0.8], (a, u) => calm(a, u) + (a > 0.24 ? 0.0006 * Math.sin(a * 70) * Math.sin(u * 60) : 0))] }, { lid: { made: "sheet", press: [1, 0, 0], root: true, one_side: true, ...more } }).includes("calm");
	assert.ok(field({}), "a fifth of the sheet ripples");
	assert.ok(!field({ stamped: 30 }), "a stamped field may take up to 30 % of this one");
	assert.ok(field({ stamped: 5 }), "but not more than the list allows");
	const crooked = car();
	crooked.parts[1] = plate("door_fl", [-0.6, -0.002], [0.4, 0.8], (a, u) => calm(a, u) + 0.004 * (a + 0.002), -1);
	assert.ok(wrong_(crooked).includes("straight"));
	const glass = (out, bent) => wrong_({ parts: [plate("glass", [-0.4, 0.4], [0.9, 1.3], out)] }, { glass: { made: "glass", root: true, one_side: true, bent } });
	assert.deepEqual(glass((a, u) => 0.7 - 0.4 * (u - 0.9)), []);
	assert.deepEqual(glass((a, u) => 0.7 - 0.4 * (u - 0.9) - 0.2 * a * a), ["glass"]);
	assert.deepEqual(glass((a) => 0.7 - 0.2 * a * a, true), []);
	assert.deepEqual(glass((a, u) => 0.7 - 0.3 * (u - 1.1) ** 2 - 0.2 * a * a, true), ["glass"], "a bubble");
	assert.deepEqual(wrong_(car(), { ...list, mirror: { made: "cast" } }), ["list", "missing"], "nothing holds the mirror, and it is not there");
	const flap = { mud_flap_r: { made: "rubber", both: true, held_by: [["door_br", "screws"]] } };
	assert.deepEqual(wrong_({ parts: [...car().parts, ...both("mud_flap_r", [0.3, 0.5], [0.1, 0.25], () => 0.7)] }, { ...list, ...flap }), ["held"], "a flap that hangs in the air");
	assert.deepEqual(wrong_({ parts: [...car().parts, plate("ghost", [0, 1], [0, 1], calm)] }), ["strangers"]);
});

const BLENDER = process.env.BLENDER ?? "blender", there = /^Blender 5\.2/.test(String(spawnSync(BLENDER, ["--version"]).stdout));
// Side by side, for a whole car takes half a minute.
describe("the models", { concurrency: 3 }, () => {
	const blender = (program) => new Promise((done) => execFile(BLENDER, ["-b", "--factory-startup", "-P", program, "--", work, "quick"], { timeout: 90000 }, (error, out, bad) => done(out + bad)));
	test("the factory makes parts that fit, and nothing that cannot be made", { skip: !there && "Blender 5.2 is not here" }, async () => {
		const said = await blender(join(ROOT, "tools/car/blender/factory_try.py")), file = join(work, "factory_try.glb");
		assert.ok(existsSync(file), said.slice(-1500));
		assert.equal(said.match(/^REFUSED/gm)?.length, 8, said);
		assert.doesNotMatch(said, /^MADE/m);
		const root = true, one_side = true, list = {
			wing_fr: { made: "sheet", press: [0.8, 0, 0.6], both: true, root, gaps: { door_fr: 4, bonnet: 4 }, level_with: ["door_fr", "bonnet"] },
			door_fr: { made: "sheet", press: [1, 0, 0], both: true, root }, bonnet: { made: "sheet", press: [0, 0, 1], root }, glass_side_fr: { made: "glass", root, one_side },
			moulding_fr: { made: "strip", held_by: [["door_fr", "clips"]], one_side }, lamp_turn_r: { made: "cast", held_by: [["wing_fr", "screw"]], one_side }, bolt_r: { made: "turned", held_by: [["lamp_turn_r", "thread"]], one_side },
		};
		assert.deepEqual(check(readCar(file), list).findings.filter((one) => one.bad), []);
		assert.deepEqual(inspect(readCar(file)).findings.filter((one) => one.bad && ["normals", "inside out", "empty triangles"].includes(one.what)), []);
	});
	// Not those of a racing version: they bend the whole car, and that takes minutes to build. cabin_test.gd looks at what came out.
	for (const id of ids) for (const part of existsSync(join(ROOT, "tools/car/models", id)) ? readdirSync(join(ROOT, "tools/car/models", id)).filter((name) => name.endsWith(".py") && !name.startsWith("race") && readFileSync(join(ROOT, "tools/car/models", id, name), "utf8").includes("kit.export(")) : []) {
		test(`${part} of ${id} is built without a fault`, { skip: !there && "Blender 5.2 is not here" }, async () => {
			const said = await blender(join(ROOT, "tools/car/models", id, part));
			const file = join(work, part.replace(/\.py$/, ".glb"));
			assert.ok(existsSync(file), said.slice(-1500));
			assert.deepEqual(wrong(file, null), []);
		});
	}
});

// --- The wizard ------------------------------------------------------------------------------------

let server, port;
const kept = join(work, "kept"), docs = join(work, "docs");
before(async () => {
	cpSync(join(CARS, "2101"), join(docs, "2101"), { recursive: true });
	rmSync(join(docs, "2101", "picks.json"), { force: true });
	mkdirSync(join(kept, "2101", "photos"), { recursive: true });
	writeFileSync(join(kept, "2101", "photos", "p004.jpg"), "a picture");
	mkdirSync(join(kept, "2101", "sounds"));
	writeFileSync(join(kept, "2101", "sounds", "s002.opus"), "a sound");
	writeFileSync(join(work, "secret.txt"), "secret");
	server = wizard({ docs, kept });
	await new Promise((done) => server.listen(0, "127.0.0.1", done));
	port = server.address().port;
});
after(() => server?.close());

function call(path, { method = "GET", headers = {}, body } = {}) { // fetch would not let us lie about the host
	return new Promise((done, failed) => {
		const asked = request({ host: "127.0.0.1", port, path, method, headers: { Host: `localhost:${port}`, ...headers } }, (answer) => {
			const parts = [];
			answer.on("data", (part) => parts.push(part));
			answer.on("end", () => done({ status: answer.statusCode, text: Buffer.concat(parts).toString("utf8"), headers: answer.headers }));
		});
		asked.on("error", failed);
		asked.end(body);
	});
}
const own = () => ({ Origin: `http://localhost:${port}` });

test("the wizard shows a car and keeps the picks", async () => {
	const found = JSON.parse((await call("/api/car/2101")).text);
	assert.equal(found.picks, null);
	assert.deepEqual(found.photos.map((one) => one.id), ["p004"], "only photos that are there, and no recordings");
	assert.equal((await call("/api/car/2101/picks", { method: "POST", headers: own(), body: JSON.stringify({ step: 3 }) })).status, 200);
	assert.equal(JSON.parse((await call("/api/car/2101")).text).picks.step, 3);
	for (const page of ["/", "/app.js", "/parts.js", "/engine.js", "/style.css", "/voice.mjs", "/waves.mjs", "/feel.mjs"]) assert.equal((await call(page)).status, 200, page);
	const piece = await call("/files/2101/photos/p004.jpg", { headers: { Range: "bytes=2-4" } });
	assert.deepEqual([piece.status, piece.text], [206, "pic"]);
});

test("the wizard answers nobody but its own page", async () => {
	const picks = { method: "POST", body: "{}" };
	assert.equal((await call("/api/cars", { headers: { Host: "evil.example" } })).status, 403);
	assert.equal((await call("/api/car/2101/picks", { ...picks, headers: { Origin: "http://evil.example" } })).status, 403);
	assert.equal((await call("/api/car/2101/picks", picks)).status, 403);
	for (const path of ["/files/2101/../../secret.txt", "/files/2101/..%2f..%2fsecret.txt", "/files/2101/%2e%2e/%2e%2e/secret.txt", "/files/../secret.txt", "/api/car/..%2f2101"]) assert.equal((await call(path)).status, 404, path);
	assert.equal((await call("/api/car/2101/picks", { method: "POST", headers: own(), body: "[1]" })).status, 400);
	assert.equal((await call("/api/car/2101/picks", { method: "POST", headers: own(), body: "{" })).status, 400);
});

test("the wizard takes pictures and nothing else", async () => {
	assert.equal((await call("/api/car/2101/photo?name=a.jpg", { method: "POST", headers: own(), body: "#!/bin/sh" })).status, 415);
	const png = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0]);
	const said = await call("/api/car/2101/photo?name=" + encodeURIComponent("../../yard.sh"), { method: "POST", headers: own(), body: png });
	assert.equal(said.status, 200);
	assert.equal(JSON.parse(said.text).file, "photos/o001.png");
	assert.ok(existsSync(join(kept, "2101", "photos", "o001.png")));
	assert.equal(JSON.parse(readFileSync(join(docs, "2101", "photos.json"), "utf8")).at(-1).view, "yours");
});
