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

`extras` is a list of functions `(car, bag, fine)` that add what only this car has, such as a sign on the roof. `blind` lists the windows that are metal. For something that isn't a passenger car (bus, truck), use the kit without `car.py`: `st.Bag()`, `st.wheel(...)`, `st.sheet(...)`, `st.block(...)`, and `st.write(...)` at the end.

## What one file holds

`body` (everything one cannot see through), `body_glass`, `wheel` (once; `wheel_fl` to `wheel_br` say where it stands), `driver`, `riders`, `snow` (a skin over the car, which the game lifts as it snows), `far` (the whole car in one, about 2,500 triangles). Each is one draw. A corner says with its u what it is made of: `(number + 0.5) / 64` in the table STUFF. Lamps are materials too (`led_brake`, `led_turn`), so the game lights them by number. New materials go at the end of the table, or every old file changes its meaning.

About 25,000 triangles near by, without wheels. The far one must not cost more than what it replaces, for there are hundreds.

## What went wrong, so that it doesn't again

- **Noise in the reflections** comes from a fold with no corners along it. Give folds rows of points (`rows`), and round them with the quintic `step`, not with a straight slope.
- **Holes between two sheets**: both must run along the same points. Compute the line once in space and lay it into both charts.
- **Holes at the upper rear corner**: `corner` of the wrap must reach further in than the corner of the roof, or that corner has two places on the paper.
- **Light between body and window**: there must be something dark behind every gap and a lining under the roof.
- `TELLS=1` before the command says which sheets eat the triangles.
