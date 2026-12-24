# How the game works

## Driving
- `game/car/car_model.gd` is Bokom's model and knows nothing about the game. Its yaw is positive to the right, the opposite of Godot's.
- `game/night_drive/player_car.gd` adds key smoothing, snowbanks and contact with other cars. It runs 120 times a second whatever the frame rate, and the picture is drawn between two ticks. It needs no window, so a server can run it.
- `game/night_drive/traffic.gd` moves the other cars. They keep their lane and brake for whatever is ahead. A knocked car slides, flashes its lights, then drives on, or restarts out of sight if it faces the wrong way.
- Puddles sit in the wheel tracks (`street.gd`). Any car that hits one throws slush. Slush that reaches your car covers the glass, and some of it freezes on.
- Snowbanks are the walls. They start 4.85 m from the middle and hold the car before lamp posts and parked cars, so those have no collision of their own yet.

## The street
- It repeats every 1,000 m. It is built once in five segments, and whole segments hop to stay around the driver. The car never teleports, so fog and falling snow show no seam.
- Shaders use world position, so every pattern scale must have at most three decimals. Otherwise the seam shows.
- World coordinates keep growing. After very long drives (roughly 100 km) precision will suffer, and the world will need to be moved back to zero.

## The cabin
- `game/night_drive/cabin.gd` is the VAZ-2105 model with live parts put into it: dials, radio, mirrors, glass, wipers, coins, the card and the tree. The model's own dials, mirror faces and wipers are left out.
- The eye is 1.135 m up, 34 cm left of the middle.
- Live dials must sit in front of the model's panel (z -0.7145). Further back, its switch frames show through them.
- `game/car/glass_weather.gd` decides ice and fog from heater, engine warmth and speed. No heater setting is right for long; the constants at the top of the file set the balance, `PACE` speeds all of it up or down together, and `tests/glass_test.gd` holds the owner's rules. It is only numbers, so it can be tested. `windscreen.gdshader` draws the result.
- All warning lights are on for the first 2.2 seconds, like a real bulb check. Pictures start at 5 seconds for that reason.
- `game/car/wipers.gd` moves the blades and remembers when they last crossed each of 128 angles. The shader compares that with when things landed, so every stroke cleans exactly what it passes. Slush takes two strokes.
- `game/car/thrown_slush.gd` keeps up to 32 pieces of slush per window. Each splash is a random handful of lumps and specks. Pieces melt on warm glass and slide down.
- Bars beside the wiper and fan lights show their settings. The knobs on the heater panel move too: warmth above, fan below.
- Door mirrors reuse the picture drawn for the inside mirror. Each shows its own side of it.
- The head turns towards where the car is really going, so slides stay readable.

## Other cars
- Models are prepared once, outside the game: `python3 -I tools/prepare_car.py <name> <unpacked folder>`. It drops hidden parts, sets the real size, turns the car to face -Z and merges it into a few named parts. It needs macOS.
- To add a car, give it rules in `CARS` in that script and an entry in `CarKit.KINDS` (lamp positions, factory paint, plates), then credit it in `CREDITS.md`.
- `game/car/car_kit.gd` loads each kind once and shares it. `Color.BLACK` as paint keeps the model's own colour.
- The downloads also hold engines and suspension, which the script leaves out. They could serve the garage in milestone 3.
- `reference/ladas_by_hand/` holds the cars built in code before the models came. The game does not use them.

## Lights
- Oncoming headlights dazzle: the picture darkens around them quickly and recovers slowly (`dazzle` in `night_drive.gd`).
- Headlights fade more gently with distance than real ones. With real falloff, a snowbank two metres away blinds the driver.

## Traps already met
- Instance uniforms of different shaders on one node share slots. Give each an explicit `instance_index(n)`, or a car's paint ends up in its lamps.
- A font used in `_draw` must be kept in a member, or the text disappears.
- Shake at speed came from sampling road bumps too fast for the frame rate, so their pace is capped. Hiss came from white noise in the road sound. `tests/comfort_test.gd` guards both.
- Snow patterns must mix in height as well as ground position, or they run down car sides as stripes.
- Godot ends with code 0 when a test script fails to load. `tools/test.sh` checks for that itself.
