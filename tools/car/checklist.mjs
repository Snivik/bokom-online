#!/usr/bin/env node
// Has everything the owner picked and asked for reached the game? They forget what they wished for, so this remembers.
//
//   node tools/car/checklist.mjs <car> [short]
//
// docs/cars/<id>/checklist.json has one line for each pick in picks.json, each wish in its notes, each later wish of the owner,
// each fault somebody found, and each standard point of .claude/skills/build-car/assets/checklist.json. This program says which line is missing, and tries
// the proofs of those that are called done, so a pick that gets lost on the way fails a test. "short" leaves out what is done.
// Ends with code 1 if something is missing or not true. How to write a line: .claude/skills/build-car/references/checklists.md
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { loop, RATE, REVS } from "./voice.mjs";
import { writeWav } from "./waves.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const STATES = { done: "✓", open: "○", planned: "→", dropped: "×" };
export const STEPS = ["", "Look for it", "Its numbers", "Its sound", "The wizard", "The model", "The check", "Into the game", "To sit in", "For traffic", "Parked", "Dirt, damage and lamps"];

/** What has to have a line, and where it comes from: { "stance=lower": "picked: How it stands, A little lower", ... } */
export function wanted(about, picks, standard) {
	const list = {}, names = {};
	(function walk(one) {
		if (Array.isArray(one)) one.forEach(walk);
		else if (one && typeof one === "object") {
			if (one.id && one.options) names[one.id] = [one.title, Object.fromEntries(one.options.map((o) => [o.id, o.name]))];
			Object.values(one).forEach(walk);
		}
	})(about.steps);
	for (const [group, picked] of Object.entries(picks.groups ?? {})) for (const one of [picked].flat()) if (one) list[`${group}=${one}`] = `picked: ${names[group]?.[0] ?? group}, ${names[group]?.[1][one] ?? one}`;
	if (picks.drive) list[`drive=${picks.drive.set}`] = "picked: how it drives";
	if (picks.sound) list[`sound=${picks.sound.id}`] = "picked: its sound";
	for (const [page, note] of Object.entries(picks.notes ?? {})) if (note.trim()) list[`note:${page}#`] = `written by the owner on the page "${page}": ${note.trim()}`;
	for (const [step, points] of Object.entries(standard)) for (const id of Object.keys(points)) list[`step${step}:${id}`] = `standard: ${points[id]}`;
	return list;
}

/** Things a program can compare: what the owner picked with what lies in the game. Each returns what is wrong, or nothing. */
const SAME = {
	/** The numbers in CarKit are those of the picked set, with its three sliders. */
	drive({ about, picks, root }, kind) {
		const kit = readFileSync(join(root, "game/car/car_kit.gd"), "utf8");
		const entry = kit.match(new RegExp(`\\n\\t"${kind}": \\{[\\s\\S]*?"drive": (\\{[^}]*\\})`))?.[1];
		if (!entry) return "it has no numbers of its own in CarKit.KINDS";
		const now = JSON.parse(entry), set = about.numbers.find((one) => one.id === picks.drive.set).car;
		const meant = { ...set, TORQUE: set.TORQUE * picks.drive.power, MASS: set.MASS * picks.drive.weight, SHIFTING: set.SHIFTING * picks.drive.shift };
		const off = Object.keys(meant).filter((one) => JSON.stringify(now[one]) !== JSON.stringify(meant[one]));
		return off.length ? `${off.join(", ")} differ from the picked numbers` : "";
	},
	/** The loops in the game are those that the picked voice makes. Two of the 32 are enough to notice. */
	voice({ heard, picks, root }, folder) {
		for (const [name, revs, gas, seat] of [["seat_off", REVS[1], 0, true], ["street_on", REVS[5], 1, false]]) {
			const file = join(root, folder, `${name}_${revs}.wav`);
			if (!existsSync(file) || !readFileSync(file).equals(Buffer.from(writeWav(loop(heard, picks.sound.voice, revs, gas, seat), RATE, true)))) return `${name}_${revs}.wav is not the picked voice: bake it again`;
		}
		return "";
	},
};

function tried(proof, all) {
	if (proof.same) return SAME[proof.same](all, proof.of);
	const file = join(all.root, proof.file);
	if (!existsSync(file)) return `${proof.file} is not there`;
	const text = readFileSync(file, "utf8");
	if (proof.has && !new RegExp(proof.has).test(text)) return `${proof.file} has no ${proof.has}`;
	if (proof.lacks && new RegExp(proof.lacks).test(text)) return `${proof.file} has ${proof.lacks}`;
	return proof.has || proof.lacks ? "" : "a proof says neither has nor lacks nor same";
}

/** What is wrong with a car's list. `all`: { about, picks, heard, standard, lines, finished, root } */
export function wrong(all) {
	const list = wanted(all.about, all.picks, all.standard), found = [], seen = new Set();
	for (const line of all.lines) {
		const say = (what) => found.push(`${line.id}: ${what}`);
		if (seen.has(line.id)) say("is there twice");
		seen.add(line.id);
		const from = line.id.replace(/#.*$/, "#");
		if (!list[from] && !/^(wish|found):/.test(line.id)) say("nobody picked or asked for this any more");
		if (!line.what || !STEPS[line.step] || !STATES[line.state]) { say("needs what, step and state"); continue; }
		if (line.id.startsWith("wish:") && !(line.said && line.date)) say("a wish needs the owner's words and the date");
		if (line.id.startsWith("found:") && !line.date) say("needs the date on which it was found");
		if (line.state === "done") {
			if (!line.where) say("is called done, but not where one sees or hears it in the game");
			if (!line.proof?.length && !line.checked) say("is called done without a proof, or a date on which somebody checked it in the game");
			for (const proof of line.proof ?? []) {
				const not = tried(proof, all);
				if (not) say(`is called done, but ${not}`);
			}
		}
		if (line.state === "open" && !line.why) say("is open without a reason");
		if (line.state === "dropped" && !(line.said && line.date)) say("only the owner can drop something: needs their words and the date");
		if (line.state === "planned" && all.finished.includes(line.step)) say(`is still planned for step ${line.step}, which is called finished`);
	}
	for (const [id, from] of Object.entries(list)) if (id.endsWith("#") ? ![...seen].some((one) => one.startsWith(id) && one !== id) : !seen.has(id)) found.push(`${id}: has no line (${from})`);
	return found;
}

export function read(id, root = ROOT) {
	const json = (...path) => JSON.parse(readFileSync(join(root, ...path), "utf8")), of = (name) => json("docs/cars", id, name);
	return { about: of("car.json"), picks: of("picks.json"), heard: of("heard.json"), standard: json(".claude/skills/build-car/assets/checklist.json"), ...of("checklist.json"), root };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const [id, short] = process.argv.slice(2);
	if (!id || !existsSync(join(ROOT, "docs/cars", id, "checklist.json"))) {
		console.log("node tools/car/checklist.mjs <car> [short]   (docs/cars/<car>/checklist.json)");
		process.exit(1);
	}
	const all = read(id), many = (state) => all.lines.filter((one) => one.state === state).length;
	for (let step = 1; step < STEPS.length; step++) {
		const lines = all.lines.filter((one) => one.step === step && !(short && one.state === "done"));
		if (!lines.length) continue;
		console.log(`\n${step}. ${STEPS[step]}${all.finished.includes(step) ? "" : " (not finished)"}`);
		for (const one of lines) console.log(`  ${STATES[one.state]} ${one.what}${one.state === "done" ? `: ${one.where}` : one.why ? `: ${one.why}` : ""}`);
	}
	console.log(`\n${Object.keys(STATES).map((one) => `${STATES[one]} ${one} ${many(one)}`).join("   ")}`);
	const bad = wrong(all);
	for (const one of bad) console.log("FAIL", one);
	process.exit(bad.length ? 1 : 0);
}
