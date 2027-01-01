# Step 5: the model

For whoever builds it. Tried on one car so far, whose first body failed in a way worth knowing: see "The car is a puzzle". Drawn from how game studios describe their cars, from two published Blender skills and from those two; the links are in `docs/research/car-models-2026-12.md`.

## The model is a program

Everything is built by Python run in **Blender 5.2 LTS** without a window:

```bash
blender -b --factory-startup -P tools/car/models/<id>/<part>.py -- reference/cars/<id>/renders
node tools/car/inspect.mjs reference/cars/<id>/renders/<part>.glb
```

`tools/car/blender/kit.py` holds what every part needs: turned shapes, pressed corners, cutting, light that runs across the cuts, paints, daylight, renders on the graphics card, export. `tools/car/models/2101/wheel.py` shows how it is used. Put into the kit what a second part needs too. `tools/car/blender/tyres.py` has a rally tyre and an ordinary one for 13 inch rims, `badge.py` the grille badge. `tools/car/blender/brand.py` makes the lettering of our own brand, Амбар (Barn), which goes on every car that was a Lada. Do not change the version of Blender in the middle of a car: most programs written by agents fail because names differ between versions.

If a run fails, read the whole error before changing anything. And always look at a render: the program can end well with the part missing. The program is in git, the `.blend` is not. So a wing can be changed in one line a year later, each change can be read, and all versions come from one source. One file per part of the car, a shared one for numbers, and `parts.md` beside it: for each part the photos it was seen on, its measures, and what is guessed.

A part takes about ten seconds with two renders of 960 dots, so look often and in small steps. Blender 5 has no `use_auto_smooth`; the kit uses `set_sharp_from_angle`.

## The car is a puzzle

The first body was one soft skin, fitted to photos and then cut into doors and lids. From a distance it was the right car. Close up the owner called it slop, and was right: an A-pillar that swelled and shrank, a moulding that snaked, a window line that rose for no reason, a mud flap that hung in the air, an indicator with facets nobody could cast. A photo shows what light does, not what the thing is. So never rebuild a photo. **Take the car apart in your head, as somebody who has to repair it, and build the parts.** The owner's rule, of 2026-12-30: "In the end the car should come out like a puzzle of separate elements and come together into a more or less whole, for the most part symmetrical construction."

**Think of a factory.** Photos come in, and leave as a list of parts. Each part goes to the machine that could make it, is looked at alone, and only then to the assembly line. The machines are in `tools/car/blender/factory.py` and serve every car: a press for sheet metal, rollers for strips, frames mitred round an opening (`framed`), a glass works, a foundry, a lathe, bolts. They cannot make what a real one could not. If a shape does not fit into any of them, look at the photo again before you go round the machine.

**First the list.** `docs/cars/<id>/puzzle.json` names every part before any is built: what it is made of and how, what holds it, what lies next to it with how wide a gap, which way the press moves, on which photos one sees it. If you cannot say how a part was made or what holds it, look at more photos. Do not build it. A blade that is bent round at its ends needs a second stroke, so `press` may be a list of directions. `both` stands for left and right, `one_side` for a part that is no mirror image, `hole` for a neighbour that only one side has (the fuel flap).

**Then ask of each part: could somebody make this?**
- **Pressed sheet** (wings, doors, lids, roof, panels). One sheet of steel under a press that moves one way: so seen along that way, no spot hides behind another. Large calm fields with an even, slight swell, few crisp creases that run from edge to edge and do not peter out, corners with the same radius along their whole length and never under 3 mm. No lumps, no hollows, no field that swells twice. Edges are folded back and hidden.
- **Mouldings, gutters, rubbers, strips.** Rolled or drawn through a die: the same section from end to end. They lie along the edge of a sheet or a window and nowhere else, and end in a cap, in a corner or under another part.
- **Glass.** Side windows are flat, front and rear screens bend one way only. The outline is a triangle or a trapezium with rounded corners. It sits in rubber on all sides.
- **Cast and moulded parts** (lamp glasses, housings, handles, badges). They have to come out of a mould: sides lean a little, walls are even, flat faces are flat. Fine ribs may stand on the inside. The glass of an indicator is a nearly flat cover held by two screws, and no more.
- **Turned and bent** (rims, rings, pipes, wire). Round things are round, pipes keep their thickness in a bend.

**Everything is held by something**, and one can see by what: a weld seam or fold, bolts, clips, a rubber, a hinge. A mud flap is screwed to the lip and the inside of the arch. If two parts touch, they do so over a surface.

**Neighbours share a line.** Edges are not measured twice. The skeleton holds each line of the car once: window line, edge of the wing, crease, gutter, sill, arches, every gap, the outlines of the windows. A door, the wing before it and the moulding on top all take the same line from there. Lines are calm: straight, or one even bend, unless several photos show more.

**Neighbours line up.** Where two parts meet, one carries on the surface of the other, or lies a known step above or below it, the same step all along. Nothing dips, bulges or turns away just before a joint.
- The windscreen lies level with the pillars beside it, and the front edge of the roof carries on its slope. The rear screen likewise, down to the deck under it.
- The flank runs through from the front wing over both doors to the rear wing. Creases and mouldings meet at every gap, at the same height and in the same direction.
- The bonnet lies level with the wings beside it, the boot lid with its wings and the rear panel.
- **Doors are not sunk into the body.** Their skins carry on the flank, and their frames carry on the pillars and the side of the roof: one surface, cut by an even gap. A gutter or a cover strip may stand on it, and stands out by its own thickness only. The frames of both doors lie in one surface too, with the pillar between them behind their gap. Side windows are set back by the same few millimetres everywhere. Flush metal can still look sunk: a gutter strip with an open channel behind it, a rubber that is too wide or glass that lies too deep do that. Cut the model open there and compare the widths with a photo.
- Lamps, grille and bumper follow the line of the front, and are level.

**One side is built and the other is its mirror image**, except what truly differs: aerial, fuel flap, wipers, lock, exhaust, lettering, and inside the dashboard with what belongs to the driver. The car is straight: nothing leans to one side.

`node tools/car/puzzle.mjs <car.glb> docs/cars/<id>/puzzle.json` checks what a program can: undercuts, unquiet metal, uneven gaps, steps at joints, glass that is not flat, strips that leave their edge, parts that nothing holds. Some of it is meant, and the list says so after somebody has looked at it: `"level_with": {"bonnet": [2, 65]}` for a neighbour that lies 2 mm higher and meets the part at 65°, `"fold": 36` for a rim folded in that deep, `"stamped": 40` for a sheet of which 40 % is a raised or sunk field, `"one_side"`, `"hole"`. The eye checks the rest: each part alone in grey, then the whole with `tools/car/blender/corners.py` in clay and in stripes.

**Photo beside model** through the same camera, for any place: `tools/car/blender/beside.py -- <id> <car.glb> <sheet.jpg> <photo,x,y,wide,high ...>`. It takes the cameras from `docs/cars/<id>/outside_cameras.json`.

**What frays the light.** Three causes, all found the hard way:
- Where two surfaces meet in a radius, the bend has to begin exactly where they part. Give `edge` the real angle between them, `measured(...)`, not a guess: a kink of two degrees shows in every reflection.
- A crease needs so many lines along it that the metal turns less than 9° from one to the next, or the press adds points of its own beside them and the gleam gets teeth.
- A pattern that follows an edge (a groove round a window) needs the true distance to that edge, `from_line`, and has to run out where the sheet gets too narrow for it.

## The inside

The same factory. Say what each thing is, list the parts, build and look at each alone, put them together. What is different:

**One photo is not enough for a camera.** From inside one sees too little of the body to say where the camera stood. But the same screw on three photos ties them together, and the edges of windows and pillars tie all of them to the car that is already built. So all cameras are found at once: write the dots you read into `docs/cars/<id>/inside_points.json`, give the lines of the body in `models/<id>/known.py`, and run `tools/car/blender/sight.py`. On the 2101 seven photos came out within 2 mm. Then every other place is measured on two photos or more. Something flat, such as the dials or the strip under them, is measured in its own plane, and every photo has to give the same drawing of it.

**Sort out what does not belong.** Half the photos of an old cabin show a rally car, a tuner's work or another year. Go through each photo and name what is not ours: clocks, covers, seats, radio. Dashboards changed more often than bodies, so look up which year had which (docs/research) and choose one photo of a whole, untouched car to follow in every doubt.

**Single parts are sold.** Shops for old parts and sellers of used ones show a door trim, a dial or a vent from all sides on a white ground. Look at them in the browser when the cabin photos leave a question: how it is held, how thick it is, what its back looks like. Look only: those pictures belong to others and stay out of the repository.

**Cloth is sewn, not cast.** A cushion is a cover drawn over foam. It is held down along its seams and bulges between them, it sags where people sat, and its piping lies on the seam. Build the seams first and the bulge between them. Pleats run out before the seam, and the back of a seat has a back too: the driver looks at it when turning round.

**Look from where the eye will be.** `tools/car/look_inside.py -- <id> <modules or car.glb> <picture.png> [photo ... | x,y,z,x,y,z,lens | clay]` shows it through a photo's camera, from any place, or in clay. It also names every point of the inside that pokes through the skin of the body (POKES), which nobody sees from the seat and everybody sees from the street.

**The dashboard gets most of the work.** It is seen from 60 cm for hours, at night, by the light of two bulbs. Put it into the game early and judge it there under a passing lamp.

## A shape of our own

Where the car is ours and not anybody's (a front, a lamp, a door of our brand), no photo says whether it is good, and the owner has to see it. **Show it rough in 3D before you make it well.** Throw a few plain sheets on the finished body, without gaps, seams or meshes, and make four pictures: front, side, three-quarter from standing height, and one in the game at night. Fins on the front wings were approved on a flat drawing, built in full on two cars and three versions, and dropped when the owner saw the car. Upright lamps on the corners followed them a few hours later. A drawing shows a shape from its best side only.

Keep such a shape easy to take away: in one place of the program, in a commit of its own. When it goes, compare with the model from before it came (`tools/car/same.py`), so that no screw, bulb or widened metal stays behind, and look again at every dent that was shaped around it.

## A sister of a car we have

An estate, a van or a later year shares most of its metal with a car that is finished. Do not copy the program. `tools/car/models/2102/` holds only what differs and puts itself in the place of the saloon's lines, surfaces and sheets before the rest is read. The head of `car.py` and `docs/cars/2102/parts.md` say how. What to hold on to:
- **The same origin** (`MIDDLE`), even if the new car is shorter: then eyes, hands, dials and lamps fit without numbers of their own.
- After a change to the shared half, rebuild both, and every version of both. `python3 tools/car/same.py <old.glb> <new.glb>` says which parts changed, so that you see that nothing else did.
- Write in the older car's `parts.md` that another one hangs on it.

## Order

**Do not build everything for one part.** `PARTS=<folder> blender … car.py -- <out>` keeps the finished parts there. Delete the file of the part you work on and run it again: 16 seconds in place of minutes. A sheet that could not be pressed leaves one line in a long log, so search for `CANNOT` after every run. A thin, blade-like sheet needs `thin`.


Big before small. Each stage is looked at and found right before the next begins, since a wrong roof cannot be saved by a beautiful handle.

1. **Measure.** Take the exact side view. The wheelbase in dots gives the scale, and a second known length (whole length, rim) tells how far the photo can be trusted. **Measure on the photo's own dots, never on a shrunken copy you were shown**: that cost 5 % on the first wheel. Circles are best found by a small program that looks for the strongest edge. A rim that comes out 365 mm wide for a 13 inch wheel proves the scale. Front and rear wheel differ by a few dots, because the camera never stands quite square. Read off the outline every 5 to 10 cm: roof, bonnet, sills, arches, pillars, window line. The same for the front. Write it into `parts.md` as numbers.
2. **Cameras.** Find for five to eight photos from other sides where the camera stood, from points whose place is known by now (wheel middles, lamp middles, corners of the windscreen). Every later look compares with the photo through the same camera.
3. **The list** of parts, and **the skeleton** of lines they share, both sides. Draw the skeleton over the photos through their cameras. It must lie on the edges there before anything is built on it.
4. **The large surfaces.** A car is drawn as a few large, simple surfaces that meet: upper flank, lower flank, bonnet with the tops of the wings, roof, sides of the cabin, nose, tail. Make each from as few numbers as possible, since a surface that has few cannot ripple. Where two meet, there is a crisp line with a small, even radius. A line on a photo may be a reflection; it belongs to the metal only if it lies in the same place on the car in several photos.
5. **The sheets**, cut from these surfaces along the skeleton, each a part of its own: hems folded back, gaps 3 to 5 mm and even, dark metal behind. The light comes from the surface itself and not from the mesh, so that it flows from one sheet to the next. Judge each alone in grey, and the whole in stripes.
6. **What is fixed to it.** Bumpers, lamps with reflector, bulb and ribbed glass, grille, handles, mirrors, wipers, rubber round the glass, rain gutter, sills. Each piece sits in or on another and overlaps it by a millimetre. Nothing hovers and nothing shares a face with its neighbour.
7. **Wheels.** Tyre with a real shoulder and winter tread, rim, cap, valve, brake behind it.
8. **Below.** Floor, sills, arches from inside, axles, springs, dampers, prop shaft, silencer. Coarse, but there: the car jumps and lies on its roof.
9. **Inside.** Floor, tunnel, door trim, seats with seams and a sag, dashboard, dials, levers, pedals, headlining, belts. The dashboard is seen from 60 cm for hours, so it gets as much detail as the whole outside.
10. **Surfaces.** Paint, chrome, glass, rubber, leatherette, painted metal, as few materials as possible. Wear and dirt as a mask, never painted into the colour (step 11 needs them apart). Textures are made by the program, never cut from a photo.

Soft things cannot be turned on a lathe. The first sack of potatoes was a ball with a funnel. Make what is inside (potatoes that push out), what pulls (folds at the string) and the weight (it sags and spreads): `sack` in `tools/car/models/2102/loading.py`.

## Names

The game finds parts by name. Metres, the nose along -Z, Y up in the exported file, the ground at 0, the middle of the car at x = 0. Each moving part has its origin where it turns.

- Outside: `body`, `bonnet`, `boot`, `door_fl` `_fr` `_bl` `_br`, `bumper_front` `bumper_rear`, `glass_front` `glass_rear` `glass_side_*`, `mirror_l` `mirror_r`, `wiper_l` `wiper_r`, `plate_front` `plate_rear`, `wheel_fl` `_fr` `_bl` `_br`
- Lamps: `lamp_head_l` `_r`, `lamp_side_*`, `lamp_park_*`, `lamp_turn_*`, `lamp_tail_*`, `lamp_brake_*`, `lamp_reverse_*`, `reflector_*`, `lamp_plate`
- Moving inside: `steering`, `stalk_turn`, `stalk_wiper`, `lever_heat`, `lever_fan`, `shifter`, `handbrake`, `pedal_gas` `pedal_brake` `pedal_clutch`, `needle_speed`, `needle_fuel`, `needle_water`, `drum_1` to `drum_6`, `warn_<what>`, `mirror_inside`
- Still inside: `cabin`, `dash`, `seat_fl` `seat_fr` `seat_back`
- Empty places for the game: `at_eye`, `at_toy`, `at_dash`, `at_cup`, `at_phone`, `at_stereo`, `at_exhaust`, `at_hand_wheel_l` `_r`, `at_hand_shifter`, `at_hand_brake`, `at_hand_heat`, `at_hand_stereo`, `at_hand_back` (the passenger's headrest), `at_seat_fr` `at_seat_bl` `at_seat_br`

## How much detail

The full model is for renders and as the source of all others, so it may cost what it costs. As a guide: modders' cars for Assetto Corsa have about 190 000 triangles at the nearest stage with the cabin, and racing games of 2021 about 250 000. Expect 300 000 to 600 000 here. Curves within arm's reach show no corners. Do not spend triangles where nobody can look.
