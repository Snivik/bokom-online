# Steps 7 to 11: the versions for the game

Step 7 and most of step 8 are tried, 9 to 11 are a plan. All come out of the same program as the full model: a list of parts, a target, and what is left out. Read `docs/how-it-works.md` first, above all "The cabin", "Other cars", "What shadows cost" and "Traps already met".

| Version | Triangles | Materials | Seen from |
|---|---|---|---|
| to sit in: cabin | up to 150 000 | up to 12 | 0.3 to 2 m |
| outside, near (own car, somebody beside you) | up to 100 000 | up to 8 | 2 to 12 m |
| traffic 1 | 35 000 | 5 | to 25 m |
| traffic 2 | 12 000 | 3 | to 60 m |
| traffic 3 | 3 000 | 1 | to 150 m |
| traffic 4 | 400, mostly lamps | 1 | beyond |
| parked | 10 000, then 2 000 and 300 | 2 | 3 m and more |

These are first guesses. What counts is the measured frame: an even 60 on the owner's machines with a full street, before and after (`docs/how-it-works.md`, "Frame rate and an even picture"). Draw calls and shadows cost more than triangles here. When you simplify, take away loops that only hold an edge first, keep the outline longest, keep the back of a car better than its front (one drives behind it), and take the normals from the full model.

## 7. Two files and a cabin

```bash
blender -b --factory-startup -P tools/car/models/<id>/car.py -- <folder>
blender -b --factory-startup -P tools/car/into_game.py -- <folder>/car.glb game/car/models/<kind> 24000 car
blender -b --factory-startup -P tools/car/into_game.py -- <folder>/car.glb game/car/models/<kind> 24000 inside
```

The last two can run side by side. `car.gltf` is the car as others see it: few parts, a rough inside behind the glass, and `shade`, which nobody sees and which throws the shadow. `inside.gltf` is for whoever sits in it: everything that moves or glows is an object of its own with its origin where it turns, the rest is one piece, and `cast` throws the shadows. Shadows from the full mesh give stripes on soft things, so `cast` lies a little inside: 14 mm for cushions, 3 mm for hard parts.

In the game a car needs three things: an entry in `CarKit.KINDS` (lamps, paint, plates, age), one in `CarKit.DRIVEN` if it can be driven, which also puts it into the menu and tells friends about it, and a cabin of its own that extends `Cabin` like `OreCabin` in `game/night_drive/cabin_ore.gd`. The cabin says where eye, glass, dials, stereo, phone, toys and cup are, and turns the levers. Everything else (frost, wipers, mirrors, sounds) comes from `Cabin`. Start by copying the places of the nearest car, then measure from the seat. The glass must be told exactly: the wipers, the frost and the mirrored dashboard all follow it.

What trembles or rattles needs a film with sound: `tools/film.sh` (a still hid that the gear lever stood in the dark and that the engine drowned its rattle). Try it with `tools/pictures.sh` and `--car=<kind>`, run `tests/cabin_test.gd`, and compare the frame rate with `--bench=8` against another car on the same map. The Öre draws no slower than the downloaded car, though it has many times the triangles, because it needs fewer draw calls.

### One place for what differs

What makes a car different is in its entry in `CarKit.KINDS`: `drive` (its numbers, by the names in `car_model.gd`, only those that differ), `low` (how far it sits below the model), `lamps`, `age`, and `slower` for the time the rally expects. Without a car `feel.gd` drives with CarModel's own numbers, and they are the measure: after every change `feel.gd -- numbers` and `slides` must print the same for them to the last digit. `car_model_test.gd` and `snowbank_test.gd` run for each car. What went wrong with the first other car:

- Forces that were made for one weight. Snowbanks, tracks and bumps hold a lighter car too hard, so they grow with `weighs`.
- The wizard's forecast knows no changing down. With a long first gear the car changed up and down for ever at 39 km/h on snow. `HOLDS` keeps it in the lower gear for a moment after its wheels have spun.
- The street racers were a match for the first car only. They now take the engine of whoever chases them.

Then everything about a car sits in `game/car/models/<id>/`: model, sounds (`node tools/car/voice.mjs bake <id>`; credit the measured recording in `CREDITS.md`), and one file with numbers, voice, colours and looks. Whatever has an `at_eye` and a `steering` can be driven, a bus as well. No code asks which car it is. The choice goes to the server with the player's name, and others see and hear the right car. A changed set of cars shuts out friends with the old version, so say so.

### A version of a car we have

| It differs in | Where that goes |
|---|---|
| metal, seats, cage, rust | a program beside `car.py` that changes the finished model (`race.py`), and `"like"` in `CarKit.KINDS` |
| something it carries, or other lamps at the back | `"load"`: a small file of its own, the car stays the model it is `like`. Friends with an older game see the car without it |
| a dead lamp | the glass is called `lens_dead`, and `"dead"` in `CarKit.KINDS`. It reaches into four places: the model, `car_look.gd` (halo and beam), the driver's own headlights and the glare of others in `night_drive.gd`. Try each |
| colour | `"repainted"`: the standard one was mixed for red |
| a lamp high on an upright tail | `"haze": 0.0`, or its light makes a blotch in the air before the doors. Look from behind in fog |

- **Plates.** A racing version may have a plate of the owner's own (`own_plate.png`, ignored by git). It is theirs: never take it over into another version, and never into a picture.
- **Names of cars stand by hand** in `tools/test.sh` (three loops), `car_model_test.gd`, `cabin_test.gd` and `net_test.gd`. Search for the last car's name.
- **Deep dents** fold triangles over, which are black spots in the game. `damage.py` prints `FOLDED` with the number and the place; make the blow shallower or less ragged until it is silent. Look along the side, and turn the front wheel fully both ways with its travel: the clearance has to be that of the whole car.
- **15 chases are few.** A limit that fails by one may be luck: run 45 others before you change the car or the limit.
- **Frame rate on a computer that others use**: let the two cars take turns, three rounds each. Once 42 frames were only other programs.

## 8. To sit in

What the owner asked for, in their words where they matter:

- **Dials** "analogue with the lamp light, not digital as we have it right now". Painted faces and real needles that overshoot a little and tremble with the engine. One or two bulbs behind them: brighter near the bulb, dark in the corners, warmer when dimmed. The **odometer "mechanically flips"**: drums, each pulled along by the one before in its last tenth. The kilometres are kept between drives.
- **Stereo and phone** are great as they are. Move them, do not rebuild them.
- **Toys** (done, `game/night_drive/trinkets.gd`): the fir tree swings as it did. Other toys hang from the same string with their own weight and stiffness. Duck, nodding dog and clock stand on the dash. Y changes the toy, V what is in the cup holder. A new thing for any car is one function in `tools/car/things/things.py`, a line in `TOYS` or `DRINKS`, and a look with `tools/car/things/look.py`. Not done: others do not see your toy yet.
- **What a new car has to say about these** (done): where the toy hangs for others (`charm` in `CarKit.KINDS`), where its aerial stands (`whip`, checked by `tests/whip_test.gd`), and where the driver finds the wiper stalk (`_wiper_stalk()` in its cabin).
- **Cup holder** (done) on the driver's right: the change, a can, a paper cup or seeds. The coins keep their physics, in a round dish instead of a tray.
- **Levers move with what they do**: wiper stalk, turn stalk, heater levers, gear lever, handbrake, pedals.
- **Your body**: chest, arms, thighs, hands. Two bones for each arm, the elbow falling down and out. Hands hold the wheel and shuffle beyond half a turn. The right hand leaves for the lever at each gear change, for the handbrake while it is pulled, for heater, stereo and cup, and comes back. The hand must arrive before the thing moves: start early or let the thing wait 0.1 s, and never make the car answer later than it does now.
- **Looking round** ends where a neck ends: "make it so it doesn't look back 180 degrees". About 110° to the left and 130° to the right with the shoulders turning along, slowing down towards the end. Beyond about 95° to the right the driver leans over and lays the right hand on the passenger's headrest. If a gear is needed then, the hand goes there and returns.
- The windscreen, its frost, the wipers and the lamps gliding over the dashboard keep working. The night on the dashboard is what the owner likes most about this game, so compare a recording from before and after, in motion.

## 9. For traffic

"People behind the wheels so we don't have 2000 ghost cars cruising around." About 1 500 triangles each at stage 1, 300 at stage 2, a dark shape at stage 3. A handful of bodies, heads, coats and hats, mixed by the car's number. Heads turn with the steering and towards somebody who honks. All drawn together, not one by one.

Today each car is several nodes. Cars of one kind and stage should be drawn as one batch with their colour, dirt and lamps as numbers per copy, as `Town.scatter` does for things beside the road.

## 10. Parked

Cut from traffic stage 2, without cabin or underside, windows frosted, nothing that moves. Snow as a skin of its own that follows roof, bonnet and boot with a rounded edge and hangs over it, 5 to 25 cm. Cars and vans only: no buses and no snow trucks.

## 11. Dirt, damage and lamps

All from the car's number and a few values, in one shader, with no new textures per car.

- **Dirt**: salt and slush from below, behind the wheels and over the boot, with clean arcs where the wipers go. The player's grows with the distance, faster in slush, and the server tells the others. Traffic has a fixed value by chance.
- **Dents, scrapes and rust**: `tools/car/blender/damage.py`. It bends the finished metal by a list of blows and tells the shader where the paint is gone. `tools/car/models/2101/race.py` is the example. Say in `CarKit.KINDS` what the new version is `like`.
- **Damage of other kinds**: a mask by panel: another colour, primer, scrapes, dents. A few pieces to swap or leave out: bumper on a wire, no cap, a window of plastic sheet.
- **Weak electricity** (done, `game/car/electrics.gd`, for cars with `lamps` in `CarKit.KINDS`), as in the owner's own Lada: the lamps "would change brightness depending on other consumers (louder volume, wiper blades moving, idle engine producing lower power, etc)". One number per car, the voltage: it falls at idle and with everything that is switched on, and headlamps, dash lamps and fan follow it. Smoothly and by little, or the picture flashes: bass from the stereo may make them breathe, never blink. How weak it is belongs to the car.
- **Lamps**: colour, brightness and aim for each side: dim halogen, even halogen, xenon that blinds, one dead. Measure glare as the present lamps are measured, and test that nothing makes the picture flash (`docs/how-it-works.md`, "Lights").

Try the whole street with a hundred numbers in one picture. No two neighbours alike, and nothing that looks like a mistake.
