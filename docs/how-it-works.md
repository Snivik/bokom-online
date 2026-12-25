# How the game works

## The town
- `game/town/town_plan.gd` is the whole town as data: 22 roads as lists of points, open ground, junctions, lanes and puddles. To change the map, edit `ROADS`, then run the tests. Nothing in it is random between runs, so every computer builds the same town.
- The plan bakes a picture of 2048 x 2048 m, one pixel per metre, holding the distance to the nearest road edge: negative on the road, positive in the snow. Physics, traffic, rivals and the ground shader all read it. A snowbank is simply a place where that distance passes zero.
- `HALF`, `LANES` and the wear of each kind of road are repeated at the top of `ground.gdshader`. Change both.
- `town.gd` draws the ground as tiles that are finer near the car. `scenery.gd` puts up everything else and keeps things from overlapping. It all builds in about a second.
- `plan.route(stops, closed, shut)` makes one line through junctions by the shortest way. `shut` names roads it must not use. Without that, making a road longer can quietly send a route another way.

## Driving
- `game/car/car_model.gd` is Bokom's model and knows nothing about the game. Its yaw is positive to the right, the opposite of Godot's.
- `town/sim.gd` moves everything 120 times a second whatever the frame rate, and the picture is drawn between two ticks. It needs no window, so a server can run it.
- `town/free_car.gd` is a car with real handling: yours, a rival's, later a friend's. It adds key smoothing, snowbanks and slush. `town/traffic.gd` holds simpler cars that follow lanes, give way at junctions and restart out of sight. `town/bump.gd` handles contact between any two of them.
- `town/rival.gd` drives a FreeCar with the same controls as you. It pulls a line tight through the route, works out how fast each bend can be taken, goes round slower cars, and reverses out of snowbanks. It never cheats with extra grip.
- Any car that hits a puddle throws slush. Slush that reaches your car covers the glass, and some of it freezes on.
- Snowbanks hold cars before lamp posts and parked cars, so those have no collision of their own yet.

## Events
- An event is a script in `game/events/` that extends `TownEvent`. It gets a countdown, called bends, arrow boards, flares and a results table. Give it a line in `events` in `night_drive.gd` and in `EVENTS` in `menu/game_menu.gd`.
- Progress counts only near the route, so cutting across town gains nothing.
- The race stays close on purpose. Rivals far ahead ease off and rivals behind push a little (`pace` in `night_race.gd`).
- The rally times to beat come from `PAR`, the time of a computer driver at the limit. If the route changes, `tests/drive_test.gd` fails and prints the new time.

## Builds
- `tools/build.sh windows|mac` makes the zips; `game/export_presets.cfg` describes both builds. Tests are left out. `night_drive/card.txt` is included on purpose (see `memory/dashboard-note.md`).
- The Mac build is for Apple silicon only and carries every texture in two formats. Godot refuses to export it unless `import_etc2_astc` is on in the project settings, even though the game does not need it.
- The Mac app is signed "ad hoc", without a paid Apple account, so players must allow it once in System Settings.
- A Mac cannot run the Windows build, but it can come close: `--rendering-driver vulkan` uses the graphics path Windows uses, and `--export-pack` makes the same game contents, which `--main-pack` then runs.
- Fonts come from the computer, so each list of names needs one that Windows has (Bahnschrift, Arial, Consolas) and one for Linux (DejaVu).

## Frame rate
- The game draws about 1080 lines and upscales. If it cannot hold about 56 fps it draws fewer, in small steps, and undoes a step that did not help (`_keep_up` in `night_drive.gd`).

## The cabin
- `game/night_drive/cabin.gd` is the VAZ-2105 model with live parts put into it: dials, radio, mirrors, glass, wipers, coins, the card and the tree. The model's own dials, mirror faces and wipers are left out.
- The eye is 1.135 m up, 34 cm left of the middle.
- Live dials must sit in front of the model's panel (z -0.7145). Further back, its switch frames show through them.
- `game/car/glass_weather.gd` decides ice and fog from heater, engine warmth and speed. No heater setting is right for long; the constants at the top of the file set the balance, `PACE` speeds all of it up or down together, and `tests/glass_test.gd` holds the owner's rules. It is only numbers, so it can be tested. `windscreen.gdshader` draws the result.
- All warning lights are on for the first 2.2 seconds, like a real bulb check. Pictures start at 5 seconds for that reason.
- `game/car/wipers.gd` moves the blades and remembers when they last crossed each of 128 angles. The shader compares that with when things landed, so every stroke cleans exactly what it passes. Slush takes two strokes.
- `game/car/thrown_slush.gd` keeps up to 32 pieces of slush per window. Each splash is a random handful of lumps and specks. Pieces melt on warm glass and slide down.
- `game/night_drive/wake.gd` keeps a trail of powder behind every car near you, along the path it took, and says how much of it reaches your windscreen. `Wake.thrown` is the one number behind both the plume you see (`snow_spray.gd`) and the snow you get. `ROLLING`, `TRAFFIC` and `REACH` set how much and how far.
- `game/car/glass_powder.gd` keeps how thick that powder lies at each wiper angle, at the edges and on the side windows. One stroke clears it, unlike slush, and the wind blows it off. `LANDS` sets how fast it builds up. It never touches the ice under the blades. `tests/wake_test.gd` guards that the driver always gets a view back.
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
- Without a window, the engine forgets the places of scattered (MultiMesh) objects and returns zeros. Checks that need them must open a window.
- Headlights graze the ground, so they exaggerate every bump in the snow. A little too much relief looks like cobblestones.
- A mesh joined from parts with and without an index loses the parts without one. Call `index()` on the surface first.
- Godot ends with code 0 when a test script fails to load. `tools/test.sh` checks for that itself.
