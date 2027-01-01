// Number plates of strangers do not belong in a public repository, and people write them into the titles of their photos.
// Masks them in the lists of photos, docs/cars/<id>/photos.json, and finds those that are left:
//   node tools/car/plates.mjs            says which photos still name a plate
//   node tools/car/plates.mjs mask       masks them
// It knows Russian, Soviet and Dutch plates. Others look too much like names of cars: read the titles yourself as well.
import { existsSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const L = "АВЕКМНОРСТУХавекмнорстухABEKMHOPCTYXabekmhopctyx"; // the letters on Russian plates, in both alphabets
const from = "(?<![\\p{L}\\d-])", to = "(?![\\p{L}\\d-])";
const PLATE = new RegExp([
	`${from}[${L}][ _-]?\\d{3}[ _-]?[${L}]{2}[ _-]?\\d{2,3}${to}`,
	`${from}[${L}]\\d{3}[${L}]{2}${to}`,
	`${from}[А-Яа-я]\\d{2}-?\\d{2}[А-Яа-я]{2}${to}`,
	`${from}[А-Я][ _-]?\\d{2}-?\\d{2}[ _-]?[А-Я]{2}${to}`,
	`${from}[ABEKMHOPCTYX]\\d{4}[ABEKMHOPCTYX]{2}${to}`,
	`${from}\\d{2}-\\d{2}[ _-]?(?![ВЗГУ]АЗ)[А-Я]{3}${to}`,
	`${from}(?=[\\dA-Z-]*\\d)(?=[\\dA-Z-]*[A-Z])(?:\\d{2}|[A-Z]{2})-(?:\\d{2}|[A-Z]{2})-(?:\\d{2}|[A-Z]{2})${to}`,
	`${from}(?:\\d{2}-[A-Z]{3}-\\d|\\d-[A-Z]{3}-\\d{2})${to}`,
].join("|"), "gu");

/** Links write Cyrillic letters as %D0%9A, and spaces as _. */
function open(text) {
	try { text = decodeURIComponent(text); } catch { /* a lone % */ }
	return text.replaceAll("_", " ");
}
export const named = (one) => Object.values(one).some((said) => typeof said === "string" && open(said).search(PLATE) >= 0);

/** The same photo without the plate. Commons knows its pages by number too (`number`), so the link stays good. */
export function masked(one, number) {
	if (!named(one)) return one;
	const clean = { ...one };
	for (const [key, said] of Object.entries(one)) {
		if (typeof said !== "string" || open(said).search(PLATE) < 0) continue;
		if (key !== "page" && key !== "url") clean[key] = open(said).replace(PLATE, "(plate removed)");
		else clean[key] = number ? `https://commons.wikimedia.org/?curid=${number}` : "";
	}
	return clean;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const cars = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "docs", "cars");
	let left = 0;
	for (const car of readdirSync(cars)) {
		const file = join(cars, car, "photos.json");
		if (!existsSync(file)) continue;
		const list = JSON.parse(readFileSync(file, "utf8"));
		const those = list.filter(named);
		if (process.argv[2] === "mask" && those.length) {
			for (const one of those) {
				let number = /[?&]curid=(\d+)/.exec(one.page)?.[1];
				if (!number && /wikimedia/.test(one.page)) {
					const title = decodeURIComponent(one.page.split("/wiki/").at(-1));
					const said = await fetch("https://commons.wikimedia.org/w/api.php?" + new URLSearchParams({ format: "json", action: "query", titles: title }), { headers: { "User-Agent": "car-reference-gatherer/1.0 (generic script)" } }).then((r) => r.json());
					number = Number(Object.keys(said.query.pages)[0]);
					if (!(number > 0)) throw new Error(`Commons does not know the page of ${one.id}`);
				}
				list[list.indexOf(one)] = masked(one, number);
			}
			writeFileSync(file, JSON.stringify(list, null, "\t") + "\n");
		}
		console.log(`${car}: ${those.length} of ${list.length} photos name a plate`, those.map((one) => one.id).join(" "));
		left += list.filter(named).length;
	}
	process.exitCode = left ? 1 : 0;
}
