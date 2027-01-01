// Small pieces that the pages of the wizard are put together from.

/** An element. Everything that comes from a file or the web goes in as text, never as HTML. */
export function h(tag, props = {}, ...inside) {
	const node = document.createElement(tag);
	for (const [name, value] of Object.entries(props)) {
		if (value === undefined || value === null || value === false) continue;
		if (name.startsWith("on")) node.addEventListener(name.slice(2), value);
		else if (name === "style") for (const [key, much] of Object.entries(value)) node.style.setProperty(key, much);
		else if (name in node && typeof value !== "string") node[name] = value;
		else node.setAttribute(name, value === true ? "" : value);
	}
	node.append(...inside.flat(4).filter((one) => one !== undefined && one !== null && one !== false));
	return node;
}

export function s(tag, props = {}, ...inside) {
	const node = document.createElementNS("http://www.w3.org/2000/svg", tag);
	for (const [name, value] of Object.entries(props)) node.setAttribute(name, value);
	node.append(...inside.flat(4));
	return node;
}

/** A piece of a reference photo: `crop` is left, top, width and height as shares of the picture. It is
 *  widened until it fits the frame, so that all cards of a question are equally tall. */
export function view(files, photo, crop) {
	if (!photo) return null;
	const node = h("span", { class: "view" });
	node.style.backgroundImage = `url("${files}${photo.file}")`;
	if (crop && photo.size) {
		const shape = 1.6 * (photo.size[1] / photo.size[0]); // of the frame, counted in shares of the picture
		let [x, y, w, tall] = crop;
		const wide = Math.min(1, Math.max(w, tall * shape), 1 * shape), high = wide / shape;
		x = Math.min(1 - wide, Math.max(0, x + (w - wide) / 2));
		y = Math.min(1 - high, Math.max(0, y + (tall - high) / 2));
		node.style.backgroundSize = `${100 / wide}% ${100 / high}%`;
		node.style.backgroundPosition = `${wide < 1 ? (x / (1 - wide)) * 100 : 0}% ${high < 1 ? (y / (1 - high)) * 100 : 0}%`;
	}
	return node;
}

/** One question with its answers as cards. `kind` is one or many. */
export function choice(group, value, files, photos, changed) {
	const many = group.kind === "many";
	const cards = group.options.map((option) => h("label", { class: "card" },
		h("input", { type: many ? "checkbox" : "radio", name: group.id, value: option.id, checked: many ? value.includes(option.id) : value === option.id,
			onchange: (event) => changed(many ? group.options.map((one) => one.id).filter((id) => (id === option.id ? event.target.checked : value.includes(id))) : option.id) }),
		option.paint && h("span", { class: "paint", style: { "--c": option.paint } }),
		view(files, photos.get(option.photo), option.crop),
		h("span", { class: "text" }, h("strong", {}, option.name), option.note && h("small", {}, option.note))));
	return h("fieldset", { class: "group" }, h("legend", {}, group.title), group.note && h("p", {}, group.note), h("div", { class: "cards" }, cards));
}

export function slider({ name, note, low, high, step = 0.05, value, show, changed }) {
	const id = "slider-" + name.toLowerCase().replace(/\W+/g, "-"), out = h("output", { for: id }, show(value));
	return h("div", { class: "slider" }, h("label", { for: id }, name), out,
		h("input", { type: "range", id, min: String(low), max: String(high), step: String(step), value: String(value), oninput: (event) => {
			out.textContent = show(Number(event.target.value));
			changed(Number(event.target.value));
		} }),
		note && h("small", {}, note));
}

export function either(name, answers, value, changed) {
	return h("div", { class: "switch", role: "radiogroup", "aria-label": name }, answers.map(([id, label]) =>
		h("label", {}, h("input", { type: "radio", name, value: id, checked: value === id, onchange: () => changed(id) }), label)));
}

/** The strip dial of the car, with the revs on it. Returns the picture and a way to move its needle. */
export function dial() {
	const across = (revs) => 40 + (Math.min(revs, 7200) / 7000) * 520;
	const needle = s("line", { x1: 300, y1: 98, x2: 60, y2: 44, stroke: "#ff4a2e", "stroke-width": 3, "stroke-linecap": "round" });
	const gear = s("text", { x: 300, y: 104, "text-anchor": "middle", style: "font-size:16px;fill:#ede8de" });
	const marks = Array.from({ length: 8 }, (_, i) => [
		s("text", { x: across(i * 1000), y: 28, "text-anchor": "middle", style: "font-size:20px;fill:#ede8de;font-weight:600" }, String(i)),
		s("line", { x1: across(i * 1000), y1: 38, x2: across(i * 1000) + (300 - across(i * 1000)) * 0.16, y2: 52, stroke: i > 5 ? "#ff4a2e" : "#a49f95", "stroke-width": 2 })]);
	const picture = s("svg", { viewBox: "0 0 600 124", class: "dial", role: "img", "aria-label": "Revs, in thousands a minute" }, marks, needle, s("rect", { x: 262, y: 84, width: 76, height: 28, fill: "#101216" }), gear);
	return { picture, move(revs, words) {
		needle.setAttribute("x2", across(revs));
		gear.textContent = words;
	} };
}

/** Speed over time for several cars. The chosen one is lit, the others stay behind it. */
export function speeds(cars) {
	const wide = 640, tall = 300, left = 38, right = 128, until = 30, top = 160;
	const x = (t) => left + (t / until) * (wide - left - right), y = (kmh) => tall - 26 - (kmh / top) * (tall - 44);
	const parts = [];
	for (let kmh = 0; kmh <= top; kmh += 40) parts.push(s("line", { x1: left, x2: x(until), y1: y(kmh), y2: y(kmh), stroke: "#2d313b" }), s("text", { x: left - 8, y: y(kmh) + 4, "text-anchor": "end" }, String(kmh)));
	for (let t = 0; t <= until; t += 10) parts.push(s("text", { x: x(t), y: tall - 6, "text-anchor": "middle" }, t === until ? `${t} s` : String(t)));
	const ends = cars.map((car) => ({ car, at: y(car.trace.findLast((one) => one[0] <= until)[1]) })).sort((a, b) => a.at - b.at);
	for (let i = 1; i < ends.length; i++) ends[i].at = Math.max(ends[i].at, ends[i - 1].at + 16);
	for (const car of [...cars].sort((a, b) => Number(a.on) - Number(b.on))) {
		const line = car.trace.filter((one) => one[0] <= until).map((one, i) => `${i ? "L" : "M"}${x(one[0]).toFixed(1)} ${y(one[1]).toFixed(1)}`).join("");
		parts.push(s("path", { d: line, fill: "none", stroke: car.on ? "#ffa040" : car.now ? "#8cccff" : "#6d6a64", "stroke-width": car.on ? 3 : 1.75, "stroke-dasharray": car.now ? "5 5" : "none" }));
	}
	for (const { car, at } of ends) parts.push(s("text", { x: x(until) + 8, y: at + 4, style: `fill:${car.on ? "#ffa040" : car.now ? "#8cccff" : "#a49f95"}` }, car.short));
	return s("svg", { viewBox: `0 0 ${wide} ${tall}`, role: "img", "aria-label": "Speed in km/h over the first 30 seconds, flat out" }, parts);
}
