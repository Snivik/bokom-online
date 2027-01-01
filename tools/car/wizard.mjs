#!/usr/bin/env node
// The car wizard: shows what was found out about a car and writes down what the owner picks.
//
//   node tools/car/wizard.mjs [port]        then open http://localhost:4820/?car=2101
//
// Reads docs/cars/<id>/car.json (what there is to choose), photos.json and heard.json, and the
// pictures in reference/cars/<id>/. Writes docs/cars/<id>/picks.json after every change, and the
// owner's own photos. It answers this computer only.
import { createServer } from "node:http";
import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, statSync, writeFileSync, createReadStream } from "node:fs";
import { dirname, extname, join, normalize, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { readModel } from "./feel.mjs";
import { masked } from "./plates.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, "..", "..");
const TYPES = { ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".mjs": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8", ".svg": "image/svg+xml", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".png": "image/png", ".webp": "image/webp", ".wav": "audio/wav", ".opus": "audio/ogg", ".ogg": "audio/ogg", ".mp3": "audio/mpeg", ".webm": "video/webm" };
const PAGES = { "/": "wizard/index.html", "/app.js": "wizard/app.js", "/parts.js": "wizard/parts.js", "/engine.js": "wizard/engine.js", "/style.css": "wizard/style.css", "/voice.mjs": "voice.mjs", "/waves.mjs": "waves.mjs", "/feel.mjs": "feel.mjs" };
const ID = /^[a-z0-9_-]{1,40}$/;

const readJson = (file, otherwise) => (existsSync(file) ? JSON.parse(readFileSync(file, "utf8")) : otherwise);
function writeJson(file, value) { // whole or not at all
	writeFileSync(file + ".new", JSON.stringify(value, null, "\t") + "\n");
	renameSync(file + ".new", file);
}

/** What a picture really is, whatever its name says. */
function pictureKind(bytes) {
	if (bytes[0] === 0xff && bytes[1] === 0xd8) return ".jpg";
	if (bytes.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return ".png";
	if (bytes.subarray(0, 4).toString() === "RIFF" && bytes.subarray(8, 12).toString() === "WEBP") return ".webp";
	return "";
}

function body(request, most) {
	return new Promise((done, failed) => {
		const parts = [];
		let size = 0;
		request.on("data", (part) => {
			size += part.length;
			if (size > most) {
				failed(Object.assign(new Error("too large"), { status: 413 }));
				request.destroy();
			} else parts.push(part);
		});
		request.on("end", () => done(Buffer.concat(parts)));
		request.on("error", failed);
	});
}

export function wizard({ docs = join(ROOT, "docs/cars"), kept = join(ROOT, "reference/cars"), model = join(ROOT, "game/car/car_model.gd") } = {}) {
	const no = (status, why) => Object.assign(new Error(why), { status });

	function carOf(id) {
		if (!ID.test(id) || !existsSync(join(docs, id, "car.json"))) throw no(404, "no such car");
		return join(docs, id);
	}

	function sendFile(request, answer, file) {
		const size = statSync(file).size;
		const head = { "Content-Type": TYPES[extname(file).toLowerCase()] ?? "application/octet-stream", "Accept-Ranges": "bytes", "Cache-Control": "no-cache", "X-Content-Type-Options": "nosniff" };
		const part = /^bytes=(\d*)-(\d*)$/.exec(request.headers.range ?? "");
		if (part && (part[1] || part[2])) { // players ask for pieces
			const from = part[1] ? Number(part[1]) : Math.max(0, size - Number(part[2]));
			const to = part[1] && part[2] ? Math.min(Number(part[2]), size - 1) : size - 1;
			if (from > to) throw no(416, "no such piece");
			answer.writeHead(206, { ...head, "Content-Length": to - from + 1, "Content-Range": `bytes ${from}-${to}/${size}` });
			return void createReadStream(file, { start: from, end: to }).pipe(answer);
		}
		answer.writeHead(200, { ...head, "Content-Length": size });
		createReadStream(file).pipe(answer);
	}

	async function serve(request, answer) {
		// Only pages of this server may talk to it: no other site, and none that pretends to be this computer.
		const host = request.headers.host ?? "";
		if (!/^(localhost|127\.0\.0\.1)(:\d+)?$/.test(host)) throw no(403, "this wizard answers this computer only");
		if (request.method !== "GET" && request.headers.origin !== `http://${host}`) throw no(403, "not from the wizard's own page");
		const path = decodeURIComponent(new URL(request.url, "http://x").pathname);
		const json = (value) => {
			answer.writeHead(200, { "Content-Type": "application/json", "Cache-Control": "no-store" });
			answer.end(JSON.stringify(value));
		};
		if (request.method === "GET") {
			if (PAGES[path]) return sendFile(request, answer, join(HERE, PAGES[path]));
			if (path === "/api/cars") {
				return json((existsSync(docs) ? readdirSync(docs) : []).filter((id) => ID.test(id) && existsSync(join(docs, id, "car.json"))).map((id) => {
					const about = readJson(join(docs, id, "car.json"), {}), picks = readJson(join(docs, id, "picks.json"), null);
					return { id, name: about.name, line: about.line, cover: about.cover, stage: about.stage, sent: picks?.sent ?? null };
				}));
			}
			const [, area, id, ...rest] = path.split("/");
			if (area === "api" && id === "car" && rest.length === 1) {
				const folder = carOf(rest[0]);
				const photos = readJson(join(folder, "photos.json"), []).filter((one) => one.file && !one.drop && !one.sound && existsSync(join(kept, rest[0], one.file)));
				return json({ car: readJson(join(folder, "car.json")), photos, heard: readJson(join(folder, "heard.json"), null), picks: readJson(join(folder, "picks.json"), null), model: readModel(readFileSync(model, "utf8")) });
			}
			if (area === "files" && ID.test(id)) {
				const top = join(kept, id), file = normalize(join(top, ...rest));
				if (file.startsWith(top + sep) && existsSync(file) && statSync(file).isFile()) return sendFile(request, answer, file);
			}
			throw no(404, "nothing here");
		}
		const said = /^\/api\/car\/([^/]+)\/(picks|photo)$/.exec(path);
		if (request.method !== "POST" || !said) throw no(404, "nothing here");
		const [, id, what] = said, folder = carOf(id);
		if (what === "picks") {
			const picks = JSON.parse((await body(request, 2e6)).toString("utf8"));
			if (!picks || typeof picks !== "object" || Array.isArray(picks)) throw no(400, "not a set of picks");
			writeJson(join(folder, "picks.json"), { ...picks, car: id, saved: new Date().toISOString() });
			return json({ saved: true });
		}
		const bytes = await body(request, 40e6), end = pictureKind(bytes);
		if (!end) throw no(415, "Only JPEG, PNG and WebP pictures work here");
		const list = readJson(join(folder, "photos.json"), []);
		const last = Math.max(0, ...list.filter((one) => one.id[0] === "o").map((one) => Number(one.id.slice(1))));
		const one = masked({ id: "o" + String(last + 1).padStart(3, "0"), title: String(new URL(request.url, "http://x").searchParams.get("name") ?? "").slice(0, 120), page: "", url: "", author: "the owner", licence: "own picture, or one the owner added: for looking only", from: "added in the wizard", view: "yours", shows: "", suggest: true });
		one.file = `photos/${one.id}${end}`;
		mkdirSync(join(kept, id, "photos"), { recursive: true });
		writeFileSync(join(kept, id, one.file), bytes);
		writeJson(join(folder, "photos.json"), [...list, one]);
		return json(one);
	}

	return createServer((request, answer) => {
		serve(request, answer).catch((error) => {
			if (answer.headersSent) return void answer.destroy();
			answer.writeHead(error.status ?? (error instanceof SyntaxError ? 400 : 500), { "Content-Type": "text/plain; charset=utf-8" });
			answer.end(error.status ? error.message : "Something went wrong: " + error.message);
		});
	});
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const port = Number(process.argv[2] ?? process.env.PORT ?? 4820);
	wizard().listen(port, "127.0.0.1", () => console.log(`Car wizard: http://localhost:${port}/`));
}
