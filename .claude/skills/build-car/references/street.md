# Street cars: the lighter way

For cars nobody sits in: driven by the computer, or parked. One takes an hour or two and no photos, because it copies no real car. A car somebody drives takes the eleven steps in SKILL.md.

**The measure:** you can tell at a glance what type it is (a saloon, a minivan), and nobody can tell the make. Wheels round, standing deep in their arches, nothing floating. It passes at two metres, at night and in daylight.

## Our own, not a mix of others

- No real car is the pattern. Lengths and heights usual for the type are fine; the face, lamps and window line are ours.
- No badges, no letters, no names. Our mark is **two planks**: two level boards of light one over the other in every lamp, slats like boards in the openings.
- Plates come from the game, which invents the number and the region.
- Ask of every finished car: "which make is this?" If one comes to mind, change what made you think so.

## The parts

| What | Where |
|---|---|
| The kit: surfaces, sheets, wheels, wells, lamps, mirrors, seats, people, plates, snow | `tools/car/blender/street.py` |
| How a passenger car is put together from its lines | `tools/car/street/car.py` |
| The lines of one car | `tools/car/street/<name>.py` |
| What comes out | `game/car/street/<name>/car.gltf`, and `game/car/street/stuff.json`, the table of materials |

    blender -b --factory-startup -P tools/car/street/saloon.py -- game/car/street/saloon            # build, 15 s
    blender -b --factory-startup -P tools/car/street/saloon.py -- x draft look=front,back,lamp     # only pictures, in captures/street/

Add `rough` for plain clay. Several cars can be built at the same time.

## A new car

1. Copy the file of the nearest car and change its lines: `nose`, `tail`, `half` (half the width), `axles`, `r` (wheel), then `bonnet`, `roof`, `screen`, `rear_screen`, `cabin`. Each is a list of points that a calm curve runs through. Few points: every extra one is a dent in the reflections.
2. **Look at it rough before drawing any detail**: side, front, back. Nearly everything that makes a blob is wrong here: wheels too small, too short between the axles, glass too high.
3. Then the lines where sheets meet (`door_front`, `gate`, `belt`, `band`, `panes`), then lamps and openings.
4. Full build with `look=front,back,side,wheel,lamp,tail_lamp,corner,cowl,inside`, and look at each.
5. Put its name into `STREET` in `game/town/kit/street_cars.gd`. Then see it in the game, parked and driving, at night and by day.

A new folder needs its name in `tools/own_cars.sh`, or tests and builds refuse it.

In the game: `town.fleet(kind)` gives the kit, `.parked(kind, place, options)` stands one somewhere, `town.look_of(...)` gives one that drives, `Town.about_car(kind)` its size. `tools/pictures.sh kits street_cars` shows all of them. A bus or a truck made this way needs the same names in its file, and then only its line in `STREET`; what flashes or shines around it is `flash` in its facts, see CarLook.

`extras` is a list of functions `(car, bag, fine)` that add what only this car has, such as a sign on the roof. `blind` lists the windows that are metal. For something that isn't a passenger car (bus, truck), use the kit without `car.py`: `st.Bag()`, `st.wheel(...)`, `st.sheet(...)`, `st.block(...)`, and `st.write(...)` at the end.

**A truck** is `tools/car/street/truck.py`: one cab and chassis, five bodies (`-- truck`, `skip_lorry`, `tipper`, `flatbed` or `mixer`; `BODIES` says what makes each). Its materials are numbers 48 to 63, in `OWN` there and in `trucks.json` for the game, so that they don't get in the way of new ones in STUFF. Parts that move are meshes of their own with the place of their axis in the facts (`blade_at`). White words on dark sheets cannot be read at night: letters that matter are of the film that throws light back (`letters`). Letters lie on what is behind them: give `text` the `folds` of the surface, as `on_gate` and `on_cloth` do, or they float and throw a shadow.

## What one file holds

`body` (everything one cannot see through), `body_glass`, `wheel`, `wheel_b`, `wheel_c` (three kinds of rim; `wheel_fl` to `wheel_br` say where they go), `driver`, `riders`, `stand` and `stand_glass` (the parked car in one piece, with its wheels and its snow, made by the same lines with wider triangles: `with st.eased():`), `far` (the whole car in one, about 2,500 triangles, which also casts all shadows). Each is one draw. Beside it lies `facts.json`: size, lamps, axles. A corner says with its u what it is made of: `(number + 0.5) / 64` in the table STUFF. Lamps are materials too (`led_brake`, `led_turn`), so the game lights them by number. **Picks** make a street of many faces at no cost: in `with st.picked("grille", 1):` everything built is the second of three grilles. All three are in the mesh, and the shader drops two, by the car's seed. There are `rim`, `grille` and `lamp`. New materials go at the end of the table, or every old file changes its meaning.

About 31,000 to 37,000 triangles near by, a third of them picks that are dropped, and 24,000 for a parked one. Godot thins both further with distance. The far one must not cost more than what it replaces, for there are hundreds.

## What went wrong, so that it doesn't again

- **Noise in the reflections** comes from a fold with no corners along it. Give folds rows of points (`rows`), and round them with the quintic `step`, not with a straight slope.
- **Holes between two sheets**: both must run along the same points. Compute the line once in space and lay it into both charts.
- **Holes at the upper rear corner**: `corner` of the wrap must reach further in than the corner of the roof, or that corner has two places on the paper.
- **Light between body and window**: there must be something dark behind every gap and a lining under the roof.
- A ragged line in the paint is a hard corner in the surface, and no finer mesh cures it. Print how the metal faces every centimetre across it (`facing(car.skin, ...)`) and look for the jump. Ours was the flat floor of the cabin within reach of the fillet at the doors; a wider fillet made it worse.
- `TELLS=1` before the command says which sheets eat the triangles.

## Options added for the motorcade's cars
`tools/car/street/car.py` takes `more_doors` (a long car), `slant_start`, `sight` (how far the camera stands), `facts` (a function that adds to facts.json), `one_face` (no picks) and `turn` (larger means fewer triangles). Materials that only one family needs go in a table of their own, as `escort.py` does from number 48 on, not into the shared one. `CPU=1` renders on the processor when the graphics card is busy.
