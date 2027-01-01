// The car wizard. What there is to choose comes from docs/cars/<id>/car.json; what is chosen goes
// back to the server after every change, so closing the page loses nothing.
import { drive, power } from "/feel.mjs";
import { PLAIN } from "/voice.mjs";
import { Engine } from "/engine.js";
import { choice, dial, either, h, slider, speeds, view } from "/parts.js";

const app = document.getElementById("app");
const id = new URLSearchParams(location.search).get("car");
const engine = new Engine();
let about, photos, byId, heard, model, picks, files, timer, status, leave = () => {};
const clone = (value) => JSON.parse(JSON.stringify(value));

// --- Saving -----------------------------------------------------------------------------

function say(words, bad = false) {
	status.textContent = words;
	status.classList.toggle("bad", bad);
}

async function save() {
	clearTimeout(timer);
	timer = undefined;
	try {
		const answer = await fetch(`/api/car/${id}/picks`, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(picks) });
		if (!answer.ok) throw new Error(await answer.text());
		say("Saved");
		return true;
	} catch (error) {
		say(error instanceof TypeError ? "Not saved: the wizard has stopped. Ask Claude to start it again, and keep this page open." : `Not saved: ${error.message}`, true);
		return false;
	}
}

function changed() {
	picks.sent = null; // whatever was sent before is no longer what is on the page
	say("Saving…");
	clearTimeout(timer);
	timer = setTimeout(save, 350);
}
addEventListener("pagehide", () => {
	if (timer) fetch(`/api/car/${id}/picks`, { method: "POST", keepalive: true, headers: { "Content-Type": "application/json" }, body: JSON.stringify(picks) });
});

/** What is ticked before anybody has chosen: whatever the dossier suggests. */
function begin(old) {
	const fresh = { step: 0, groups: {}, photos: { chosen: photos.filter((one) => one.suggest).map((one) => one.id), best: {}, known: [] }, drive: null, sound: null, notes: {}, sent: null };
	for (const one of photos) if (one.best) fresh.photos.best[one.view] = one.id;
	for (const step of about.steps) for (const group of step.groups ?? []) {
		const liked = group.options.filter((one) => one.suggest).map((one) => one.id);
		fresh.groups[group.id] = group.kind === "many" ? liked : (liked[0] ?? group.options[0].id);
	}
	const set = about.numbers.find((one) => one.suggest) ?? about.numbers[0], voice = about.voices.find((one) => one.suggest) ?? about.voices[0];
	fresh.drive = { set: set.id, power: 1, weight: 1, shift: 1 };
	fresh.sound = { id: voice.id, voice: voice.voice === "today" ? "today" : { ...PLAIN, ...voice.voice } };
	if (!old) return { ...fresh, photos: { ...fresh.photos, known: photos.map((one) => one.id) } };
	const kept = { ...fresh, ...old, groups: { ...fresh.groups, ...old.groups }, photos: { ...fresh.photos, ...old.photos } };
	for (const step of about.steps) for (const group of step.groups ?? []) { // answers that are no longer on offer
		const there = new Set(group.options.map((one) => one.id)), value = kept.groups[group.id];
		if (group.kind === "many") kept.groups[group.id] = Array.isArray(value) ? value.filter((one) => there.has(one)) : fresh.groups[group.id];
		else if (!there.has(value)) kept.groups[group.id] = fresh.groups[group.id];
	}
	for (const one of photos) if (one.suggest && !kept.photos.known.includes(one.id)) kept.photos.chosen.push(one.id); // found since
	kept.photos.known = photos.map((one) => one.id);
	return kept;
}

// --- Pages ------------------------------------------------------------------------------

function questions(step) {
	return (step.groups ?? []).map((group) => {
		const place = h("div");
		const draw = (first) => {
			const at = document.activeElement?.value;
			place.replaceChildren(choice(group, picks.groups[group.id], files, byId, (value) => {
				picks.groups[group.id] = value;
				changed();
				draw(false);
			}));
			if (!first) [...place.querySelectorAll("input")].find((one) => one.value === at)?.focus();
		};
		draw(true);
		return place;
	});
}

/** Addresses in a text become links that show only where they lead. */
const sources = (text) => text.split(/(https?:\/\/\S+)/).map((one) => (/^https?:/.test(one) ? h("a", { href: one, target: "_blank", rel: "noreferrer" }, new URL(one).host.replace(/^www\./, "")) : one));

function carPage(step) {
	return [questions(step), h("section", { class: "group" }, h("h2", {}, "What was found out"),
		h("ul", { class: "facts" }, about.facts.map((one) => h("li", {}, h("strong", {}, one.what), " ", one.value, " ", h("small", {}, sources(one.from)))))) ];
}

const box = h("dialog", { "aria-label": "Photo", onclick: (event) => event.target === box && box.close() });
function look(photo) {
	const links = photo.page ? h("a", { href: photo.page, target: "_blank", rel: "noreferrer" }, "Where it is from") : null;
	box.replaceChildren(h("img", { src: files + photo.file, alt: photo.shows || photo.title }),
		h("div", {}, h("p", {}, photo.shows || photo.title, h("br"), h("span", { class: "quiet small" }, `${photo.author}, ${photo.licence} `), links), h("button", { class: "button", onclick: () => box.close() }, "Close")));
	box.showModal();
}

function photoPage() {
	const root = h("div");
	const count = h("p", { class: "quiet", role: "status" });
	const tell = () => (count.textContent = `${picks.photos.chosen.length} of ${photos.length} photos will be used.`);
	const names = about.views, order = ["yours", ...Object.keys(names)];
	const draw = () => {
		tell();
		root.replaceChildren(count, dropper(), ...order.map((name) => {
			const those = photos.filter((one) => one.view === name).sort((a, b) => Number(b.suggest) - Number(a.suggest));
			if (!those.length) return null;
			const all = (on) => {
				picks.photos.chosen = picks.photos.chosen.filter((one) => !those.some((photo) => photo.id === one)).concat(on ? those.map((one) => one.id) : []);
				changed();
				draw();
			};
			return h("section", { class: "group" },
				h("div", { class: "headline" }, h("h2", {}, name === "yours" ? "Your own" : names[name].name), h("button", { class: "tool", onclick: () => all(true) }, "Use all"), h("button", { class: "tool", onclick: () => all(false) }, "Use none")),
				names[name]?.note && h("p", {}, names[name].note),
				h("div", { class: "photos" }, those.map((photo) => photoCard(photo, name))));
		}).filter(Boolean));
	};
	const photoCard = (photo, name) => {
		const main = h("button", { class: "tool", "aria-pressed": String(picks.photos.best[name] === photo.id), title: "The one to go by for this side", onclick: () => {
			picks.photos.best[name] = picks.photos.best[name] === photo.id ? undefined : photo.id;
			if (picks.photos.best[name] && !picks.photos.chosen.includes(photo.id)) picks.photos.chosen.push(photo.id);
			changed();
			draw();
		} }, picks.photos.best[name] === photo.id ? "★ Go by this" : "☆ Go by this");
		return h("div", { class: "photo" },
			h("label", {}, h("input", { type: "checkbox", checked: picks.photos.chosen.includes(photo.id), "aria-label": `Use ${photo.shows || photo.title || photo.id}`, onchange: (event) => {
				picks.photos.chosen = event.target.checked ? [...picks.photos.chosen, photo.id] : picks.photos.chosen.filter((one) => one !== photo.id);
				tell();
				changed();
			} }), h("img", { src: files + photo.file, alt: photo.shows || photo.title, loading: "lazy" })),
			h("footer", {}, h("button", { class: "tool", onclick: () => look(photo) }, "Enlarge"), main));
	};
	const add = async (list) => {
		for (const file of list) {
			say(`Adding ${file.name}…`);
			const answer = await fetch(`/api/car/${id}/photo?name=${encodeURIComponent(file.name)}`, { method: "POST", body: file }).catch(() => null);
			if (!answer?.ok) {
				say(`${file.name} was not added: ${answer ? await answer.text() : "the wizard has stopped"}.`, true);
				return draw();
			}
			const photo = await answer.json();
			photos.push(photo);
			byId.set(photo.id, photo);
			picks.photos.chosen.push(photo.id);
			picks.photos.known.push(photo.id);
			changed();
		}
		draw();
	};
	const dropper = () => {
		const input = h("input", { type: "file", accept: "image/jpeg,image/png,image/webp", multiple: true, onchange: (event) => add([...event.target.files]) });
		const place = h("div", { class: "drop", ondragover: (event) => {
			event.preventDefault();
			place.classList.add("over");
		}, ondragleave: () => place.classList.remove("over"), ondrop: (event) => {
			event.preventDefault();
			place.classList.remove("over");
			add([...event.dataTransfer.files]);
		} }, h("label", {}, "Drop your own photos here, or choose files: ", input));
		return place;
	};
	draw();
	return root;
}

/** The numbers of a set, with the sliders worked in, as the game would get them. */
function numbersOf(set, tweak = { power: 1, weight: 1, shift: 1 }) {
	const car = { ...model, ...set.car };
	return { ...car, TORQUE: car.TORQUE * tweak.power, MASS: car.MASS * tweak.weight, SHIFTING: car.SHIFTING * tweak.shift };
}
const chosenNumbers = () => numbersOf(about.numbers.find((one) => one.id === picks.drive.set) ?? about.numbers[0], picks.drive);

function drivePage() {
	let ground = "packed";
	const chart = h("div"), table = h("div", { class: "scroll" }), root = h("div");
	const seconds = (value) => (value === undefined ? "never" : `${value.toFixed(1)} s`);
	const measure = () => {
		const list = about.numbers.map((set) => ({ name: set.name, short: set.short, on: set.id === picks.drive.set, car: set.id === picks.drive.set ? chosenNumbers() : numbersOf(set) }));
		list.push({ name: "The car you drive in the game today", short: "today", now: true, car: model });
		for (const one of list) Object.assign(one, drive(one.car, ground, 120));
		chart.replaceChildren(speeds(list));
		table.replaceChildren(h("table", {}, h("thead", {}, h("tr", {}, ["", "Power", "Torque", "Weight", "Gears", "0 to 60", "0 to 100", "Top speed", "100 to 0"].map((one) => h("th", { scope: "col" }, one)))),
			h("tbody", {}, list.map((one) => h("tr", { class: one.on ? "on" : "" }, [one.name, `${power(one.car)[0]} hp`, `${Math.round(one.car.TORQUE)} Nm`, `${Math.round(one.car.MASS)} kg`, String(one.car.GEARS.length), seconds(one.to60), seconds(one.to100), `${Math.round(one.top)} km/h`, `${Math.round(one.stop100)} m`].map((cell) => h("td", {}, cell)))))));
	};
	const draw = () => {
		const cards = choice({ id: "drive", kind: "one", title: "How strong it is", options: about.numbers }, picks.drive.set, files, byId, (value) => {
			picks.drive.set = value;
			changed();
			draw();
			root.querySelector(`input[value="${value}"]`)?.focus();
		});
		const tune = (name, key, low, high, note) => slider({ name, note, low, high, value: picks.drive[key], show: (v) => `${v < 1 ? "−" : "+"}${Math.abs(Math.round((v - 1) * 100))} %`, changed: (v) => {
			picks.drive[key] = v;
			changed();
			measure();
		} });
		root.replaceChildren(cards, h("div", { class: "two" },
			h("section", { class: "box" }, h("div", { class: "headline" }, h("h2", {}, "Flat out from a standstill"), either("ground", [["packed", "Packed snow"], ["asphalt", "Asphalt"]], ground, (value) => {
				ground = value;
				measure();
			})), h("p", { class: "quiet small" }, "Worked out with the game's own driving model, km/h over seconds."), chart),
			h("section", { class: "box" }, h("h2", {}, "Fine tuning"), tune("Power", "power", 0.7, 1.6), tune("Weight", "weight", 0.85, 1.3), tune("Time for a gear change", "shift", 0.4, 2, "Longer feels more like a hand on a lever."))),
		table);
		measure();
	};
	draw();
	return root;
}

function soundPage() {
	const root = h("div"), gauge = dial(), words = h("p", { class: "quiet small", role: "status" }, "Press the pedal to start the engine.");
	let seat = "seat", pressed = false, run = null, running = true, last = performance.now(), loaded = "", loading = null;
	const wanted = () => JSON.stringify([picks.sound.voice, seat]);
	const load = async () => {
		if (loading) return;
		while (loaded !== wanted()) {
			const now = wanted();
			words.textContent = "Building the engine…";
			loading = engine.load(heard, picks.sound.voice, seat === "seat");
			if (await loading) loaded = now;
		}
		loading = null;
		words.textContent = "Hold the pedal, or the G key. Let go and it falls back to idle.";
	};
	const press = (on) => {
		if (on === pressed) return;
		pressed = on;
		if (on) run = null;
		pedal.classList.toggle("down", on);
		if (on) load();
	};
	const pedal = h("button", { class: "button pedal", onpointerdown: (event) => {
		pedal.setPointerCapture(event.pointerId);
		press(true);
	}, onpointerup: () => press(false), onpointercancel: () => press(false), onkeydown: (event) => event.key === " " && (event.preventDefault(), press(true)), onkeyup: (event) => event.key === " " && press(false), onblur: () => press(false) }, "Gas");
	const keys = (event) => {
		if (event.code !== "KeyG" || event.target.matches("textarea, input:not([type=radio],[type=range],[type=checkbox])") || event.metaKey || event.ctrlKey) return;
		press(event.type === "keydown");
	};
	addEventListener("keydown", keys);
	addEventListener("keyup", keys);
	const pull = h("button", { class: "button", onclick: async () => {
		await load();
		run = { at: 0, trace: drive(chosenNumbers(), "packed", 24).trace };
	} }, "Pull away through the gears");
	const car = chosenNumbers();
	const tick = (now) => {
		if (!running) return;
		const dt = Math.min(0.05, (now - last) / 1000);
		last = now;
		if (loaded) {
			let revs = engine.revs, gas = engine.gas, label = "";
			if (run) {
				run.at += dt;
				const i = run.trace.findIndex((one) => one[0] >= run.at);
				if (i < 0) run = null;
				else {
					const [b, a] = [run.trace[i], run.trace[Math.max(0, i - 1)]], t = b[0] > a[0] ? (run.at - a[0]) / (b[0] - a[0]) : 1;
					revs = Math.max(car.IDLE, a[2] + (b[2] - a[2]) * t);
					gas += ((b[3] === a[3] ? 1 : 0) - gas) * Math.min(1, dt * 14);
					label = `${b[3]} · ${Math.round(b[1])}`;
				}
			}
			if (!run) {
				gas += (Number(pressed) - gas) * Math.min(1, dt * 12);
				revs += dt * (gas * 5600 * (1 - revs / 9000) - (1 - gas) * (revs - car.IDLE) * 1.5);
				if (revs > car.LIMIT) revs -= 330;
				revs = Math.max(car.IDLE, revs) + (gas < 0.1 ? Math.sin(now / 170) * 4 : 0);
			}
			engine.set(revs, gas);
			engine.volume(1.5);
			gauge.move(revs, label || String(Math.round(revs / 10) * 10));
		}
		requestAnimationFrame(tick);
	};
	requestAnimationFrame(tick);
	leave = () => {
		running = false;
		engine.volume(0);
		removeEventListener("keydown", keys);
		removeEventListener("keyup", keys);
	};
	const again = () => {
		changed();
		if (loaded) load();
	};
	const SLIDERS = [["Exhaust", "exhaust", 0.4, 2.2, "Against the hiss of the engine bay."], ["Depth", "depth", 0, 2, "The rumble below. The recording has none, so this is a guess."], ["Rasp", "rasp", 0, 1, "A torn edge when you press the gas."], ["Valves", "valves", 0, 1.5, "The tapping every Kopeyka owner knows."], ["Uneven idle", "uneven", 0, 1.2], ["Brightness", "bright", 0.3, 2]];
	const draw = () => {
		const cards = choice({ id: "voice", kind: "one", title: "Which engine", options: about.voices }, picks.sound.id, files, byId, (value) => {
			const voice = about.voices.find((one) => one.id === value).voice;
			picks.sound = { id: value, voice: voice === "today" ? "today" : { ...PLAIN, ...voice } };
			again();
			draw();
			root.querySelector(`input[value="${value}"]`)?.focus();
		});
		root.replaceChildren(cards, h("div", { class: "two" },
			h("section", { class: "box" }, h("div", { class: "headline" }, h("h2", {}, "Try it"), either("seat", [["seat", "Driver's seat"], ["street", "From the street"]], seat, (value) => {
				seat = value;
				if (loaded) load();
			})), h("div", { style: { "margin-top": "12px" } }, gauge.picture), pedal, h("div", { class: "headline", style: { "margin-top": "12px" } }, pull, words)),
			h("section", { class: "box" }, h("h2", {}, "Fine tuning"), picks.sound.voice === "today" ? h("p", { class: "quiet small" }, "Today's engine has nothing to turn.") : SLIDERS.map(([name, key, low, high, note]) =>
				slider({ name, note, low, high, value: picks.sound.voice[key], show: (v) => v.toFixed(2), changed: (v) => {
					picks.sound.voice[key] = v;
					again();
				} })))),
		h("section", { class: "group", style: { "margin-top": "28px" } }, h("h2", {}, "The real ones, to compare"), about.recordings.map((one) => h("div", { style: { "margin-top": "14px" } }, h("p", { class: "small" }, one.name, " ", h("span", { class: "quiet" }, one.note, " "), h("a", { href: one.page, target: "_blank", rel: "noreferrer" }, one.credit)), one.file && h("audio", { controls: true, preload: "metadata", src: files + one.file })))));
	};
	draw();
	return root;
}

function sendPage() {
	const lines = [["Photos", `${picks.photos.chosen.length} chosen, ${Object.values(picks.photos.best).filter(Boolean).length} to go by`]];
	const set = about.numbers.find((one) => one.id === picks.drive.set), run = drive(chosenNumbers(), "packed", 120);
	for (const step of about.steps) for (const group of step.groups ?? []) {
		const value = picks.groups[group.id], names = group.options.filter((one) => (Array.isArray(value) ? value.includes(one.id) : value === one.id)).map((one) => one.name);
		lines.push([group.title, names.join(", ") || "none"]);
	}
	lines.splice(1, 0, ["How it drives", `${set.name}: ${power(chosenNumbers())[0]} hp, ${run.to100 ? run.to100.toFixed(1) + " s to 100 km/h on packed snow" : "does not reach 100 km/h within two minutes"}, ${Math.round(run.top)} km/h`], ["Sound", about.voices.find((one) => one.id === picks.sound.id).name]);
	const done = h("p", { role: "status", style: { "margin-top": "14px" } }, picks.sent ? "Sent. Tell Claude in the chat that your picks are in." : "");
	return h("div", {}, h("div", { class: "scroll" }, h("table", {}, h("tbody", {}, lines.map(([a, b]) => h("tr", {}, h("td", { class: "quiet" }, a), h("td", { style: { "text-align": "left" } }, b)))))),
		h("section", { class: "group", style: { "margin-top": "28px" } }, h("h2", {}, h("label", { for: "wish" }, "Anything else about this car?")), h("textarea", { id: "wish", placeholder: "How yours smelled, what always broke, what must not be missing…", oninput: (event) => {
			picks.notes.wish = event.target.value;
			changed();
		} }, picks.notes.wish ?? "")),
		h("button", { class: "button main", onclick: async () => {
			picks.sent = new Date().toISOString();
			if (await save()) done.textContent = "Sent. Tell Claude in the chat that your picks are in.";
			else picks.sent = null;
		} }, "Send picks to Claude"), done);
}

const PAGES = { car: carPage, photos: photoPage, drive: drivePage, sound: soundPage, send: sendPage };

function show(step, first = false) {
	leave();
	leave = () => {};
	picks.step = Math.max(0, Math.min(about.steps.length - 1, step));
	const page = about.steps[picks.step];
	const nav = h("nav", { class: "strip", "aria-label": "Steps", style: { "--many": String(about.steps.length), "--at": String(picks.step) } }, h("ol", {}, about.steps.map((one, i) =>
		h("li", {}, h("button", { "aria-current": i === picks.step ? "step" : undefined, onclick: () => show(i) }, h("span", {}, one.name), h("b", {}, String(i * 20))))), h("i", { class: "needle", "aria-hidden": "true" })));
	const heading = h("h1", { tabindex: "-1" }, page.title);
	const note = page.kind === "send" ? null : h("section", { class: "group" }, h("h2", {}, h("label", { for: "note" }, "Something to add?")), h("textarea", { id: "note", oninput: (event) => {
		picks.notes[page.id] = event.target.value;
		changed();
	} }, picks.notes[page.id] ?? ""));
	const main = h("main", { class: "wide" }, heading, h("p", { class: "lead" }, page.lead), (PAGES[page.kind] ?? questions)(page), note);
	const at = picks.step;
	const old = app.querySelector(".strip .needle");
	status ??= h("span", { role: "status" });
	app.replaceChildren(nav, main, h("div", { class: "bar" }, h("div", { class: "wide" }, h("button", { class: "button", disabled: at === 0, onclick: () => show(at - 1) }, "Back"), status, at < about.steps.length - 1 && h("button", { class: "button main", onclick: () => show(at + 1) }, `Next: ${about.steps[at + 1].name}`))), box);
	if (old && !first) { // let the needle swing over from where it was
		const needle = nav.querySelector(".needle"), to = `calc(${(at + 0.5) / about.steps.length} * 100%)`;
		needle.style.left = old.style.left || `calc(${(show.was + 0.5) / about.steps.length} * 100%)`;
		requestAnimationFrame(() => requestAnimationFrame(() => (needle.style.left = to)));
	}
	show.was = at;
	document.title = `${page.name} · ${about.name}`;
	if (!first) {
		scrollTo(0, 0);
		heading.focus({ preventScroll: true });
	}
}

async function garage() {
	const cars = await (await fetch("/api/cars")).json();
	app.replaceChildren(h("main", { class: "wide" }, h("h1", {}, "The garage"), h("p", { class: "lead" }, "Every car that is being built for the game. To start another one, tell Claude which car you want."),
		cars.length ? h("div", { class: "garage" }, cars.map((one) => h("a", { href: `/?car=${one.id}` }, view(`/files/${one.id}/`, one.cover && { file: one.cover }), h("div", {}, h("h2", {}, one.name), h("p", { class: "quiet small" }, one.line), h("p", { class: "small" }, one.sent ? "Your picks are in" : "Waiting for your picks"))))) : h("p", {}, "No car yet.")));
}

if (!id) await garage();
else {
	const answer = await fetch(`/api/car/${encodeURIComponent(id)}`);
	if (!answer.ok) app.replaceChildren(h("p", { class: "pad" }, "There is no such car here. ", h("a", { href: "/" }, "Back to the garage")));
	else {
		const found = await answer.json();
		({ car: about, photos, heard, model } = found);
		files = `/files/${id}/`;
		byId = new Map(photos.map((one) => [one.id, one]));
		status = h("span", { role: "status" });
		picks = begin(found.picks && clone(found.picks));
		show(found.picks?.step ?? 0, true);
	}
}
