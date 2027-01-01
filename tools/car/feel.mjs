// How a car would drive in the game with other numbers, worked out as game/car/car_model.gd does it, for
// a straight line. The wizard shows it beside each choice. car.test.mjs holds it against the game itself.
// Runs in Node and in the browser.

/** The numbers of CarModel as they stand in the script, so that this never lags behind the game. */
export function readModel(script) {
	const found = {};
	for (const [, name, value] of script.matchAll(/^const ([A-Z_]+)(?:: [\w[\]]+)? :?= ([^#\n]+)/gm)) {
		const text = value.trim();
		if (/^-?[\d.]+$/.test(text)) found[name] = Number(text);
		else if (/^\[[\d., ]+\]$/.test(text)) found[name] = JSON.parse(text);
	}
	return found;
}

/** Tyres on each surface: grip, and what a sliding tyre keeps of it. The same as in Surfaces. */
export const GROUND = { asphalt: [1.16, 0.9, 0], packed: [1.0, 1.1, 45], ice: [0.64, 0.96, 0] };

const smooth = (from, to, x) => {
	const t = Math.min(1, Math.max(0, (x - from) / (to - from)));
	return t * t * (3 - 2 * t);
};
const near = (value, low, high) => Math.min(high, Math.max(low, value));
const tyre = (slip, left) => {
	const much = Math.abs(slip);
	return Math.sign(slip) * (much < 0.2 ? Math.sin(1.5 * Math.atan(8.5 * much)) : 1 + (left - 1) * smooth(0.2, 0.9, much));
};
/** Newton metres, flat out. */
export const torque = (car, revs) => car.TORQUE * (0.62 + 0.38 * smooth(200, 3300, revs)) * (1 - 0.82 * smooth(5200, 7000, revs));
/** Horsepower at best, and at which revs. */
export function power(car) {
	let best = [0, 0];
	for (let revs = 1000; revs <= car.LIMIT; revs += 50) {
		const hp = (torque(car, revs) * revs * Math.PI) / 30 / 735.5;
		if (hp > best[0]) best = [hp, revs];
	}
	return best.map(Math.round);
}

/** Flat out from a standstill, and then a full stop from 100 km/h. Seconds, km/h and metres. */
export function drive(car, surface = "asphalt", seconds = 60) {
	const [grip, digs, drags] = GROUND[surface];
	const h = 1 / car.SUBSTEP_HZ, base = car.FRONT_AXLE + car.REAR_AXLE, turns = 9.549 / car.WHEEL_RADIUS;
	const pull = (gear, v) => {
		const ratio = car.GEARS[gear] * car.FINAL_DRIVE, revs = Math.abs(v) * turns * ratio;
		return revs < car.LIMIT ? (torque(car, Math.max(revs, 2500)) * ratio) / car.WHEEL_RADIUS : 0;
	};
	const run = (v, stopping) => {
		const trace = [], reached = {};
		let wheel = v, revs = 900, gear = 0, shift = 0, cut = 0, gas = 0, brake = 0, ax = 0, far = 0;
		for (let i = 0; i * h < seconds; i++) {
			if (i % 4 === 0) { // the game steps 120 times a second, and chooses gears once a step
				gas = near(stopping ? 0 : 1, gas - 7 * h * 4, gas + 5 * h * 4);
				brake = near(stopping ? 1 : 0, brake - 9 * h * 4, brake + 6 * h * 4);
				if (shift <= 0 && !stopping) {
					const here = pull(gear, v);
					const spins = revs > car.SHIFT_UP && v * turns * car.GEARS[gear] * car.FINAL_DRIVE > car.SHIFT_UP * 0.72;
					if (gear < car.GEARS.length - 1 && (spins || pull(gear + 1, v) > here * 1.03)) {
						gear++;
						shift = car.SHIFTING;
					}
				}
			}
			const rolls = Math.max(3, Math.abs(v)), loadRear = (car.MASS * 9.81 * car.FRONT_AXLE) / base + car.MASS * ax * car.WEIGHT_TRANSFER;
			const loadFront = (car.MASS * 9.81 * car.REAR_AXLE) / base - car.MASS * ax * car.WEIGHT_TRANSFER;
			const slip = (wheel - v) / rolls, ratio = car.GEARS[gear] * car.FINAL_DRIVE;
			const turning = Math.abs(wheel) * turns * ratio, traction = near(1 - (slip - 0.3) * 5, 0, 1);
			cut = revs > car.LIMIT ? 0.06 : Math.max(cut - h, 0);
			const push = (hold) => (cut > 0 ? -60 : gas * hold * torque(car, revs) - (1 - gas) * (revs - car.IDLE + 300) * 0.0095);
			let force = 0;
			if (shift > 0) {
				shift -= h;
				revs = near(revs + near(turning - revs, -26000 * h, 26000 * h), car.IDLE, car.LIMIT);
			} else if (Math.abs(revs - turning) < 60 && turning > car.IDLE) {
				revs = turning;
				force = ((push(traction) * ratio) / car.WHEEL_RADIUS) * 0.96;
			} else {
				const apart = revs - turning;
				const bite = Math.sign(apart) * car.BITE * traction * near((Math.max(revs, turning) - car.IDLE) / 2600, 0, 1);
				revs = near(revs + (push(1) - bite) * car.REVS * h, car.IDLE, car.LIMIT + 150);
				if ((revs - turning) * apart < 0) revs = Math.max(turning, car.IDLE);
				force = ((bite * ratio) / car.WHEEL_RADIUS) * 0.96;
			}
			const holds = grip * loadRear * tyre(Math.abs(slip) + 1e-5, digs) * Math.sign(slip);
			wheel += ((force - holds) / car.WHEEL_INERTIA) * h;
			const slow = ((brake * grip * loadRear * car.REAR_BRAKE) / car.WHEEL_INERTIA) * h;
			wheel = Math.abs(wheel) < slow ? 0 : wheel - Math.sign(wheel) * slow;
			const rolling = Math.sign(v) * Math.min(1, Math.abs(v));
			const drag = car.AIR * v * Math.abs(v) + (car.ROLLING + 4 * drags * Math.min(v / 12, 1.5) + brake * grip * loadFront * car.FRONT_BRAKE) * rolling;
			const acc = (holds - drag) / car.MASS;
			v += acc * h;
			ax += (acc - ax) * h * 12;
			far += v * h;
			for (const kmh of [60, 100, 130]) if (!(kmh in reached) && v * 3.6 >= kmh) reached[kmh] = i * h;
			if (i % 48 === 0) trace.push([Number((i * h).toFixed(2)), Number((v * 3.6).toFixed(1)), Math.round(revs), gear + 1]);
			if (stopping && v < 0.3) break;
		}
		return { trace, reached, far, top: v * 3.6 };
	};
	const up = run(0, false), down = run(100 / 3.6, true);
	return { to60: up.reached[60], to100: up.reached[100], to130: up.reached[130], top: up.top, stop100: down.far, trace: up.trace };
}
