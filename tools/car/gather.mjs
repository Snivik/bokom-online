#!/usr/bin/env node
// Finds and fetches reference photos and recordings for a car, with who made them and under which licence.
//
//   node tools/car/gather.mjs commons 2101 "VAZ-2101" 2 "2103|model cars"   a Wikimedia Commons category, 2 levels
//                                                              down, without those whose name has one of the words
//   node tools/car/gather.mjs openverse 2101 "lada 2101 interior"  freely licensed pictures from Flickr, museums and so on
//   node tools/car/gather.mjs add 2101 <picture> <page> "author" "licence"   one picture from anywhere else
//   node tools/car/gather.mjs drop 2101 "rally|stamp"          rule out by words in title, source or number
//   node tools/car/gather.mjs get 2101                         fetch what is listed and not here yet
//   node tools/car/gather.mjs sheets 2101 [view]               contact sheets with numbers, to look at them all
//
// The list is docs/cars/<id>/photos.json. It belongs in the repository. The pictures go to
// reference/cars/<id>/, which git ignores: they are other people's, and only for looking at.
import { mkdirSync, existsSync, readFileSync, writeFileSync, statSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { dirname, extname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { masked } from "./plates.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const AGENT = "car-reference-gatherer/1.0 (generic script)";
const LARGEST = 40e6; // bytes of one file
const [what, car, ...rest] = process.argv.slice(2);
if (!what || !/^[a-z0-9_-]+$/.test(car ?? "")) {
	console.log(readFileSync(fileURLToPath(import.meta.url), "utf8").split("\n").slice(1, 14).join("\n"));
	process.exit(1);
}
const docs = join(ROOT, "docs/cars", car);
const kept = join(ROOT, "reference/cars", car);
const listFile = join(docs, "photos.json");
mkdirSync(docs, { recursive: true });
mkdirSync(join(kept, "photos"), { recursive: true });
mkdirSync(join(kept, "sounds"), { recursive: true });
const list = existsSync(listFile) ? JSON.parse(readFileSync(listFile, "utf8")) : [];
/** The owner may have added photos in the wizard since this run began: keep them. */
function save() {
	const known = new Set(list.map((one) => one.id));
	if (existsSync(listFile)) list.push(...JSON.parse(readFileSync(listFile, "utf8")).filter((one) => !known.has(one.id)));
	writeFileSync(listFile, JSON.stringify(list, null, "\t") + "\n");
}
const wait = (ms) => new Promise((done) => setTimeout(done, ms));
const plain = (html) => String(html ?? "").replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&quot;/g, '"').replace(/&#0?39;/g, "'").replace(/\s+/g, " ").trim();

const rests = new Map(); // host -> when it wants to be asked again

async function ask(url, tries = 4) {
	const host = new URL(url).host;
	if (rests.get(host) > Date.now()) throw new Error("resting");
	for (let i = 0; ; i++) {
		const answer = await fetch(url, { headers: { "User-Agent": AGENT }, signal: AbortSignal.timeout(60000) });
		if (answer.ok) return answer;
		const pause = Number(answer.headers.get("retry-after"));
		if (answer.status === 429 && pause > 20) {
			rests.set(host, Date.now() + pause * 1000);
			console.log(`${host} wants to be left alone for ${pause} seconds. Run this again after that.`);
			throw new Error("resting");
		}
		if (i + 1 >= tries || ![429, 500, 502, 503, 504].includes(answer.status)) throw new Error(`${answer.status} for ${url}`);
		await wait(1000 * (Number(answer.headers.get("retry-after")) || 2 ** i * 2));
	}
}

/** Take something into the list unless its page is there already. Number plates in titles and links stay out; `number` is that of a page on Commons. */
function note(entry, number) {
	entry = masked(entry, number);
	if (list.some((one) => one.page === entry.page)) return false;
	const kind = entry.sound ? "s" : "p";
	const last = Math.max(0, ...list.filter((one) => one.id[0] === kind).map((one) => Number(one.id.slice(1))));
	list.push({ id: kind + String(last + 1).padStart(3, "0"), ...entry, view: entry.sound ? "sound" : "", shows: "", suggest: false });
	return true;
}

async function commons(category, depth, without) {
	const skip = without ? new RegExp(without, "i") : /^$/;
	const api = (query) => ask("https://commons.wikimedia.org/w/api.php?" + new URLSearchParams({ format: "json", action: "query", ...query })).then((r) => r.json());
	const seen = new Set();
	let row = [category];
	let added = 0;
	for (let level = 0; level <= depth && row.length; level++) {
		const next = [];
		for (const name of row) {
			if (seen.has(name) || skip.test(name)) continue;
			seen.add(name);
			const before = added;
			let more = {};
			do {
				const said = await api({
					generator: "categorymembers", gcmtitle: "Category:" + name, gcmlimit: "50", gcmtype: "file", prop: "imageinfo",
					iiprop: "url|size|mime|extmetadata", iiurlwidth: "1920", iiextmetadatafilter: "Artist|LicenseShortName|LicenseUrl|ImageDescription|DateTimeOriginal", ...more });
				for (const page of Object.values(said.query?.pages ?? {})) {
					const info = page.imageinfo?.[0];
					if (!info) continue;
					const sound = /^(audio|video)|ogg/.test(info.mime);
					if (!sound && !/jpeg|png|webp/.test(info.mime)) continue;
					const about = info.extmetadata ?? {};
					added += note({
						title: page.title.replace(/^File:/, "").replace(/\.\w+$/, ""), page: info.descriptionurl,
						url: sound || info.width <= 1920 ? info.url : info.thumburl, sound: sound || undefined, size: sound ? undefined : [info.width, info.height],
						author: plain(about.Artist?.value) || "unknown", licence: plain(about.LicenseShortName?.value) || "see page", from: "Wikimedia Commons, " + name }, page.pageid);
				}
				more = said.continue ?? null;
			} while (more);
			const under = await api({ list: "categorymembers", cmtitle: "Category:" + name, cmlimit: "200", cmtype: "subcat" });
			if (added > before) console.log(String(added - before).padStart(4), name);
			save();
			next.push(...(under.query?.categorymembers ?? []).map((one) => one.title.replace(/^Category:/, "")));
			await wait(100);
		}
		row = next;
	}
	return added;
}

async function openverse(words) {
	let added = 0;
	for (let page = 1; page <= 3; page++) {
		const said = await ask("https://api.openverse.org/v1/images/?" + new URLSearchParams({ q: words, page_size: "20", page: String(page) })).then((r) => r.json());
		for (const one of said.results ?? []) {
			added += note({
				title: one.title ?? "", page: one.foreign_landing_url, url: one.url, size: one.width ? [one.width, one.height] : undefined,
				author: one.creator ?? "unknown", licence: `CC ${String(one.license).toUpperCase()} ${one.license_version ?? ""}`.replace("CC CC0", "CC0").replace("CC PDM", "Public domain").trim(), from: `Openverse, "${words}"` }, /^https:\/\/commons\.wikimedia\.org\/.*[?&]curid=(\d+)/.exec(one.foreign_landing_url)?.[1]);
		}
		if (page >= (said.page_count ?? 1)) break;
		await wait(1500);
	}
	return added;
}

/** A photo whose link would name a plate is listed by the number of its page: ask where the picture is. */
async function source(url) {
	const number = /^https:\/\/commons\.wikimedia\.org\/\?curid=(\d+)$/.exec(url)?.[1];
	if (!number) return url;
	const said = await ask("https://commons.wikimedia.org/w/api.php?" + new URLSearchParams({ format: "json", action: "query", pageids: number, prop: "imageinfo", iiprop: "url|size", iiurlwidth: "1920" })).then((r) => r.json());
	const info = said.query?.pages?.[number]?.imageinfo?.[0];
	if (!info) throw new Error("is not on Commons any more");
	return info.width <= 1920 ? info.url : info.thumburl;
}

/** Every host has a queue of its own, so that a slow one holds up nobody, and none is asked twice at once. */
async function get() {
	let fresh = 0;
	const queues = new Map();
	for (const one of list) {
		if (one.gone || one.drop || !one.url || (one.file && existsSync(join(kept, one.file)))) continue;
		const host = new URL(one.url).host;
		queues.set(host, [...(queues.get(host) ?? []), one]);
	}
	await Promise.all([...queues].map(async ([host, those]) => {
		for (const one of those) {
			const end = (extname(new URL(one.url).pathname) || ".jpg").toLowerCase();
			const file = join(one.sound ? "sounds" : "photos", one.id + (/^\.\w{2,5}$/.test(end) ? end : ".jpg"));
			try {
				const answer = await ask(await source(one.url));
				const kind = answer.headers.get("content-type") ?? "";
				if (!/^(image\/(jpeg|png|webp)|audio|video|application\/ogg)/.test(kind)) throw new Error("is " + kind);
				if (Number(answer.headers.get("content-length")) > LARGEST) throw new Error("is too large");
				const bytes = Buffer.from(await answer.arrayBuffer());
				if (bytes.length > LARGEST) throw new Error("is too large");
				writeFileSync(join(kept, file), bytes);
				one.file = file;
				fresh++;
			} catch (error) {
				if (error.message === "resting") break;
				one.gone = masked({ why: String(error.message).slice(0, 120) }).why;
				console.log(one.id, one.gone);
			}
			save();
			await wait(/wikimedia/.test(host) ? 1500 : 300);
		}
	}));
	return fresh;
}

/** Sheets of 20 with their numbers, so that somebody can look at all of them quickly. */
function sheets(view) {
	const those = list.filter((one) => one.file && !one.sound && !one.drop && (!view || (view === "new" ? !one.view : one.view === view)));
	mkdirSync(join(kept, "sheets"), { recursive: true });
	const made = [];
	for (let i = 0; i < those.length; i += 20) {
		const out = join(kept, "sheets", `${view ?? "all"}_${String(i / 20 + 1).padStart(2, "0")}.jpg`);
		const args = those.slice(i, i + 20).flatMap((one) => ["-label", one.id, join(kept, one.file) + "[0]"]);
		execFileSync("magick", ["montage", "-define", "jpeg:size=800x600", ...args, "-auto-orient", "-geometry", "380x285+4+4", "-tile", "5x", "-background", "#181818", "-fill", "white", "-pointsize", "22", "-quality", "86", out]);
		made.push(out);
	}
	return made;
}

/** What a glance at the title already rules out is kept in the list, so that it is not found again. */
function drop(words) {
	const those = list.filter((one) => !one.drop && new RegExp(words, "i").test(`${one.id} | ${one.title} | ${one.from}`));
	for (const one of those) one.drop = true;
	return those.length;
}

const count = () => `${list.filter((one) => !one.sound && !one.drop).length} pictures and ${list.filter((one) => one.sound).length} recordings in the list`;
/** A host that wants to rest is no fault: what was found so far is kept, and the same command goes on from there later. */
process.on("unhandledRejection", stopped);
process.on("uncaughtException", stopped);
function stopped(error) {
	if (error?.message !== "resting") {
		console.error(error);
		process.exit(1);
	}
	save();
	console.log("kept what was found so far,", count());
	process.exit(3);
}

if (what === "commons") console.log("added", await commons(rest[0], Number(rest[1] ?? 1), rest[2]) + ",", count());
else if (what === "openverse") console.log("added", await openverse(rest[0]) + ",", count());
else if (what === "add") console.log("added", Number(note({ title: "", url: rest[0], page: rest[1], author: rest[2] ?? "unknown", licence: rest[3] ?? "all rights reserved: for looking only", from: "added by hand" })) + ",", count());
else if (what === "drop") console.log("dropped", drop(rest[0]) + ",", count());
else if (what === "get") console.log("fetched", await get() + ",", count());
else if (what === "sheets") console.log(sheets(rest[0]).join("\n"));
else throw new Error("no such command: " + what);
save();
if (what === "get") console.log("on disk:", Math.round(list.reduce((sum, one) => sum + (one.file && existsSync(join(kept, one.file)) ? statSync(join(kept, one.file)).size : 0), 0) / 1e6), "MB");
