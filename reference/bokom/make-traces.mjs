// Writes sample drives for the Godot port to compare with:
//   node reference/bokom/make-traces.mjs
import { writeFileSync } from "node:fs";
import { createCar, stepCar } from "./car-model.mjs";

const FIELDS = ["x", "z", "yaw", "vx", "vy", "yawRate", "wheelSpeed", "steer", "rpm", "gear", "driftAngle", "rearSlip", "speed"];
const drives = {
  "launch and shift up": () => [0, 1, 0, 0, 0],
  "handbrake turn held on the gas": (t) => [t > 4 ? 1 : 0, 1, 0, t > 4 && t < 4.5, 0],
  "linked drifts": (t) => [t < 3 ? 0 : Math.sign(Math.sin(t * 1.4)), 1, 0, t > 3 && t % 2.2 < 0.25, 0],
  "brake to a stop, then reverse": (t) => [t > 6 ? 0.6 : 0, t < 4 ? 1 : 0, t < 4 ? 0 : 1, 0, t > 9],
};
const out = {};
for (const [name, drive] of Object.entries(drives)) {
  const car = createCar();
  const inputs = [];
  const states = [];
  for (let i = 0; i < 60 * 14; i++) {
    const input = [...drive(i / 60).map(Number), i % 300 < 240 ? 0.82 : 0.67];
    const [steer, throttle, brake, handbrake, reverse, grip] = input;
    stepCar(car, { steer, throttle, brake, handbrake: !!handbrake, reverse: !!reverse }, grip, 1 / 60);
    // Only note the controls when they change, and the car every half second.
    if (!inputs.length || input.some((v, k) => v !== inputs.at(-1)[1][k])) inputs.push([i, input]);
    if (i % 30 === 29) states.push([i, FIELDS.map((f) => car[f])]);
  }
  out[name] = { inputs, states };
}
writeFileSync(new URL("./traces.json", import.meta.url), JSON.stringify({ fields: FIELDS, drives: out }));
