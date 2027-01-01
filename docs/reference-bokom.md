# Bokom reference

The original is `reference/bokom/bokom-offline.html`: one self-contained file using three.js and WebGL 2. Its code is minified.

## Driving model
`reference/bokom/car-model.mjs` is a readable rewrite. Its test drives it beside the original for 14 seconds in four scenarios and requires every value to match within 0.000001.

- 1,420 kg rear-wheel-drive saloon, five gears, stepped 480 times a second.
- One front and one rear tyre. The rear shares one grip budget between power and cornering.
- Road grip 0.76 to 0.82, and 18% less off the road.
- Measured in the test: 154 km/h top speed in a 14-second straight run, drifts of 36 to 38 degrees.

The fun comes from four assists. The game still has them:
1. The front wheels counter-steer into a slide by themselves.
2. Traction control allows much more wheelspin once the car is sideways.
3. Past about 35 degrees the car is pushed back, so it rarely spins out.
4. A small free push while drifting on the gas keeps speed up.

## Where the game left it
The game drove exactly like Bokom until 2026-12-26. Then the owner asked for a rally feel instead: less of an ice rink, corners to slide through and not into the wall, a believable top speed, and an engine that lives on the handbrake. `game/car/car_model.gd` still has Bokom's two tyres, its 480 steps a second and its four assists. What is different, and why:

| | Bokom | Now | Why |
|---|---|---|---|
| Engine | 330 Nm, 240 km/h on a very long straight | 215 Nm, 147 km/h | 180 on Leningradsky felt unreal |
| Handbrake | Cuts the engine | Goes with the clutch: free revs, and a kick when it is let go | The engine died in the middle of every slide |
| Handbrake's pull | All of it at once | Grows over 0.6 s while it is held | Only a hydraulic one bites at once; the owner wants an ordinary car's |
| Grip | 0.76 to 0.83 | 0.64 on ice to 1.16 on asphalt | Too icy |
| Brakes | 75 m from 100 km/h on packed snow | 47 m | Most walls were hit because it did not stop |
| A sliding tyre | Loses grip | Digs into snow and holds a little more | A slide goes round the bend instead of straight on |
| Turning on the spot | Damped against the ground | Damped against the bend it drives through | The damping pulled the car out of every slide |
| How far sideways | 35 degrees, always | Set by surface, wheel and gas; more on the handbrake | One slides as far as one asks |
| "Is it sliding?" | In the middle of the car | At the rear axle | Doughnuts died at 24 km/h |

`game/tests/car_model_test.gd` used to replay `reference/bokom/traces.json` and now holds how the game's car should drive. The reference, its recordings and its own test stay as they are.

It is a flat 2D model. Hills, jumps, kerbs, rolling over and four separate wheels are not in it and must be added.

## Drift scoring
- Counts above 0.2 radians (about 11 degrees) and 6.2 m/s (22 km/h).
- The multiplier rises every 2.6 seconds, to a maximum of 8. Switching direction adds one more.
- The chain banks 1.25 seconds after the slide ends. A hit above 2.4 m/s loses it.

## Not reusable for free roam
Course layout, walls, the rival, the bus, the inspector and level-of-detail are all tied to distance along one road.
