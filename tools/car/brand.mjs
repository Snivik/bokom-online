#!/usr/bin/env node
// Draws what our own make of car, Амбар (Barn), is known by: the logo, the badge for the grille and the
// one öre coin.
//
//   node tools/car/brand.mjs            writes docs/brand/*.svg
//
// All of it is drawn here from lines and circles, letters and digits too, so nothing comes from a typeface,
// a maker or a mint. The coin is a map of heights, light is high: tools/car/blender/coin.py strikes it.
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const OUT = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "docs/brand");
const STEEL = "#4d5862";

/** The front of a barn with its roof standing out on both sides, 200 wide. */
const FRONT = "M100 15 L187 80 L178 94 L168 87 V183 H32 V87 L22 94 L13 80 Z";

/**
 * Lada shows a ship in a wide oval: one flat colour, a figure that leans forward and grows into the ring above and
 * below. Ours keeps that manner and shows a barn from its corner: the gable with its door, and the long roof running
 * away as the sail. Nothing is traced: every shape is drawn here. The box is 400 x 160.
 */
const barn = (colour, ground) => `<g transform="translate(200 80) skewX(-8) translate(-200 -80)">
			<path d="M96 86 L104 92 L146 30 L190 96 L200 90 L152 14 H148 Z M158 6 L166 -4 H252 C274 24 292 56 304 92 C272 87 238 86 208 88 Z M112 97 L146 46 L181 99 V160 H114 Z M191 105 L210 99 C240 97 264 98 288 102 L282 160 H191 Z" fill="${colour}"/>
			<path d="M128 104 H166 V147 H128 Z" fill="${ground}"/>
			<path d="M129 104 L165 148 M165 104 L129 148" stroke="${colour}" stroke-width="7" fill="none"/>
		</g>`;

const oval = (colour, ground) => `
	<ellipse cx="200" cy="80" rx="197" ry="79" fill="${colour}"/>
	<ellipse cx="200" cy="80" rx="169" ry="71" fill="${ground}"/>
	<clipPath id="in"><ellipse cx="200" cy="80" rx="190" ry="77"/></clipPath>
	<g clip-path="url(#in)">${barn(colour, ground)}</g>`;

/** Wide capitals as strokes, 60 high: [width, path]. */
const CAPITALS = {
	А: [62, "M-3 73 L31 0 L65 73 M12 41 H50"], М: [62, "M7 73 V7 L31 40 L55 7 V73"], Б: [52, "M46 6.5 H7 V53.5 H30 C48 53.5 48 26 30 26 H7"],
	Р: [52, "M7 73 V6.5 H29 C49 6.5 49 39 29 39 H7"], B: [53, "M28 28 H7 M7 6.5 H28 C44 6.5 44 28 28 28 C49 28 49 53.5 29 53.5 H7 Z"], A: [62, "M-3 73 L31 0 L65 73 M12 41 H50"],
	R: [54, "M7 73 V6.5 H29 C49 6.5 49 36 29 36 H7 M26 34 L52 73"], N: [57, "M7 73 V7 L50 53 V-13"],
};
function word(text, x, y, size, colour) {
	let at = 0;
	const all = [...text].map((one) => { const [wide, path] = CAPITALS[one]; const here = at; at += wide + 10; return `<path transform="translate(${here} 0)" d="${path}"/>`; });
	return `<g transform="translate(${x} ${y}) scale(${size})"><clipPath id="line"><rect x="-9" width="${at + 9}" height="60"/></clipPath><g clip-path="url(#line)" fill="none" stroke="${colour}" stroke-width="13" stroke-linejoin="miter" stroke-miterlimit="6">${all.join("")}</g></g>`;
}

/** Letters and digits as strokes round their middle, 150 high. */
const SIGNS = {
	1: "M-26 -46 L8 -75 V75",
	9: "M34 -32 A33 40 0 1 0 -32 -32 A33 40 0 1 0 34 -32 Q36 40 -14 75",
	7: "M-34 -75 H34 L-8 75",
	4: "M16 75 V-75 L-40 32 H42",
	O: "M0 -75 C54 -75 54 75 0 75 C-54 75 -54 -75 0 -75 Z",
	R: "M-34 75 V-75 H6 C50 -75 50 4 6 4 H-34 M4 4 L38 75",
	E: "M36 -75 H-34 V75 H36 M-34 0 H26",
};
const sign = (which, x, y, size, wide) => `<path transform="translate(${x} ${y}) scale(${size})" d="${SIGNS[which]}" stroke-width="${wide / size}"/>`;

/** One öre, 1974, the year of the first 21011. The barn stands where the king had his crown. */
function coin() {
	const beads = Array.from({ length: 72 }, (_, i) => [500 + 432 * Math.cos((i / 72) * Math.PI * 2), 500 + 432 * Math.sin((i / 72) * Math.PI * 2)]);
	return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 1000">
	<rect width="1000" height="1000" fill="#404040"/>
	<circle cx="500" cy="500" r="478" fill="none" stroke="#e0e0e0" stroke-width="44"/>
	<g fill="#b0b0b0">${beads.map(([x, y]) => `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="10"/>`).join("")}</g>
	<g fill="none" stroke="#d8d8d8" stroke-linecap="round" stroke-linejoin="round">
		${sign(1, 496, 482, 1.8, 58)}
		${sign(1, 236, 486, 0.72, 25)}${sign(9, 312, 486, 0.72, 25)}${sign(7, 684, 486, 0.72, 25)}${sign(4, 762, 486, 0.72, 25)}
		${sign("O", 398, 792, 0.74, 28)}${sign("R", 500, 792, 0.74, 28)}${sign("E", 602, 792, 0.74, 28)}
	</g>
	<circle cx="378" cy="694" r="13" fill="#d8d8d8"/><circle cx="418" cy="694" r="13" fill="#d8d8d8"/>
	<g transform="translate(410 118) scale(0.9)"><path d="${FRONT}" fill="#c0c0c0"/><path d="M62 183 V104 H138 V183 Z" fill="#606060"/><path d="M66 108 L134 179 M134 108 L66 179" stroke="#c0c0c0" stroke-width="11"/></g>
</svg>
`;
}

const svg = (wide, high, inside) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${wide} ${high}">${inside}\n</svg>\n`;

/**
 * The badge in the grille of a 21011, in millimetres: an upright chrome box, red inside, with the same barn drawn tall.
 * tools/car/blender/badge.py reads the path called "raised" and builds the real thing, so it holds only M, L, C, H, V
 * and Z, and its holes are closed lines of their own.
 */
const badge = () => svg(50, 82, `
	<rect width="50" height="82" rx="6" fill="#c9ced1"/>
	<rect x="5" y="5" width="40" height="72" rx="2.5" fill="#8f1511"/>
	<path id="raised" fill="#dfe4e6" fill-rule="evenodd" d="
		M8.4 42.6 L17.6 15.6 H18.8 L28.2 44.2 L26.3 45.6 L18.1 21.4 L10.2 44 Z
		M20.6 16.4 L20 14.4 H34.6 C38.4 23.6 41 34 41.8 45.2 C37.6 43.9 33.8 43.4 30 43.5 Z
		M11.2 46.4 L18.1 27.4 L25 47.6 V67.6 H11.2 Z
		M27.4 48.4 L30.4 46.4 C33.6 46.2 36.6 46.6 39.6 47.6 L38.4 67.6 H27.4 Z
		M15.3 50.4 H20.9 L18.1 55.1 Z M14.2 51.7 L17.3 56.9 L14.2 62.1 Z M22 51.7 L18.9 56.9 L22 62.1 Z M15.3 63.4 H20.9 L18.1 58.7 Z"/>`);

mkdirSync(OUT, { recursive: true });
writeFileSync(join(OUT, "logo.svg"), svg(400, 160, oval(STEEL, "#ffffff")));
writeFileSync(join(OUT, "sign.svg"), svg(820, 160, oval(STEEL, "#ffffff") + word("АМБАР", 440, 46, 1.12, STEEL)));
writeFileSync(join(OUT, "badge.svg"), badge());
writeFileSync(join(OUT, "ore.svg"), coin());
console.log("written to", OUT);
