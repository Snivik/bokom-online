// Drives the original minified model and the readable one side by side.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createCar, stepCar } from "./car-model.mjs";

const html = readFileSync(new URL("./bokom-offline.html", import.meta.url), "utf8");
const from = html.indexOf("var Nc=[3.6,");
const to = html.indexOf("function wM(", from);
assert.ok(from > 0 && to > from, "driving code not found in bokom-offline.html");
const original = new Function(
  `var yi=(i,A,t)=>i<A?A:i>t?t:i;${html.slice(from, to)};return{create:Rh,step:dh}`,
)();

const FIELDS = {
  x: "x", z: "z", yaw: "yaw", vx: "vx", vy: "vy", r: "yawRate", w: "wheelSpeed",
  steer: "steer", rpm: "rpm", gear: "gear", beta: "driftAngle", slip: "rearSlip", speed: "speed",
};

const drives = {
  "launch and shift up": () => ({ steer: 0, throttle: 1, brake: 0 }),
  "handbrake turn held on the gas": (t) => ({
    steer: t > 4 ? 1 : 0, throttle: 1, brake: 0, handbrake: t > 4 && t < 4.5,
  }),
  "linked drifts": (t) => ({
    steer: t < 3 ? 0 : Math.sign(Math.sin(t * 1.4)), throttle: 1, brake: 0, handbrake: t > 3 && t % 2.2 < 0.25,
  }),
  "brake to a stop, then reverse": (t) => ({
    steer: t > 6 ? 0.6 : 0, throttle: t < 4 ? 1 : 0, brake: t < 4 ? 0 : 1, reverse: t > 9,
  }),
};

for (const [name, drive] of Object.entries(drives)) {
  test(name, () => {
    const a = original.create();
    const b = createCar();
    let maxDrift = 0;
    let maxSpeed = 0;
    for (let i = 0; i < 60 * 14; i++) {
      const input = { handbrake: false, reverse: false, ...drive(i / 60) };
      const grip = i % 300 < 240 ? 0.82 : 0.67;
      original.step(a, { steer: input.steer, thr: input.throttle, brk: input.brake, hb: input.handbrake, rev: input.reverse }, grip, 1 / 60);
      stepCar(b, input, grip, 1 / 60);
      for (const [old, now] of Object.entries(FIELDS))
        assert.ok(Math.abs(a[old] - b[now]) < 1e-6, `${now} differs at frame ${i}: ${a[old]} vs ${b[now]}`);
      maxDrift = Math.max(maxDrift, Math.abs(b.driftAngle));
      maxSpeed = Math.max(maxSpeed, b.speed);
    }
    console.log(`${name}: top ${(maxSpeed * 3.6).toFixed(0)} km/h, widest drift ${((maxDrift * 180) / Math.PI).toFixed(0)} deg`);
  });
}
