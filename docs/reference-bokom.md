# Bokom reference

The original is `reference/bokom/bokom-offline.html`: one self-contained file using three.js and WebGL 2. Its code is minified.

## Driving model
`reference/bokom/car-model.mjs` is a readable rewrite. Its test drives it beside the original for 14 seconds in four scenarios and requires every value to match within 0.000001.

- 1,420 kg rear-wheel-drive saloon, five gears, stepped 480 times a second.
- One front and one rear tyre. The rear shares one grip budget between power and cornering.
- Road grip 0.76 to 0.82, and 18% less off the road.
- Measured in the test: 154 km/h top speed in a 14-second straight run, drifts of 36 to 38 degrees.

The fun comes from four assists. Keep them when porting:
1. The front wheels counter-steer into a slide by themselves.
2. Traction control allows much more wheelspin once the car is sideways.
3. Past about 35 degrees the car is pushed back, so it rarely spins out.
4. A small free push while drifting on the gas keeps speed up.

The Godot port is `game/car/car_model.gd`. `game/tests/car_model_test.gd` replays `reference/bokom/traces.json` through it, and values agree within 0.000001. After changing the reference, run `node reference/bokom/make-traces.mjs`.

It is a flat 2D model. Hills, jumps, kerbs, rolling over and four separate wheels are not in it and must be added.

## Drift scoring
- Counts above 0.2 radians (about 11 degrees) and 6.2 m/s (22 km/h).
- The multiplier rises every 2.6 seconds, to a maximum of 8. Switching direction adds one more.
- The chain banks 1.25 seconds after the slide ends. A hit above 2.4 m/s loses it.

## Not reusable for free roam
Course layout, walls, the rival, the bus, the inspector and level-of-detail are all tied to distance along one road.
