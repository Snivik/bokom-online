# Brief for builders of models (copy, fill in the <...>, give to all of them)

## The game
A Godot 4.8 (Forward+, GDScript) winter driving game at night, seen from the driver's seat of an old Lada: eye 1.15 m above the road, 54 degrees field of view. Made for friends, not sold. This map recreates real streets somebody knows by heart: <name, one line about the place>. It must feel like home, not like something generated from satellite images. So things must look like THE things of that street, at night, from 3 to 40 m away, by street lamps and low beams, with snow on every flat top. Recognisable shape, right size, right colours, a little dirt and wear. No toys, no bare boxes.

## What it looks like there
<the lines from walk.md and places.md that concern these models, with measurements. Sketches as SVG. Say what is most telling about each thing.>

## Where you work
Your own copy: <path>. Write only new files in `game/town/kit/` and `game/shaders/kit_*.gdshader`. If an existing file stands in your way, say so in your report. Never write into <the user's folder>, somebody may be playing from it. No commits, no downloads, no browser.
Read first: `game/town/town.gd` (helpers), `game/night_drive/mesh_kit.gd`, and the kit nearest to yours in `game/town/kit/`.

## Your class
```gdscript
class_name KitXxx
extends RefCounted
func _init(on: Town) -> void
func put(kind: String, place: Transform3D, options := {}) -> void   # collects places, may add single big nodes at once
func finish() -> void                                               # writes out all collected copies with town.scatter
func demo() -> Array                                                # one of each along the test street; returns [[name, eye, look_at], ...]
```
- Metres, y up. A place stands on the ground. The FRONT of a thing looks along its local +Z, its width runs along X.
- The test street runs along -Z through x = 0, 8 m wide, snow beside it, lamps every 36 m. Take most shots from 1.15 m above the road.
- Random only from a generator with a fixed seed: every player's computer must build the same town.
- Report the ground a thing covers and its height, so that nothing is placed into it.

## Look at your own work
`tools/pictures.sh kits <kit> [shot,shot]` in your copy writes pictures and sheets to `captures/kits/`. READ them and judge honestly against the lines above: would somebody who grew up there recognise it? Improve, repeat, at least three rounds, some shots at full size. <While somebody is playing: no windows before ...>

## Limits
- Repeated things through `town.scatter(mesh, material, places, shadows, seen_from)`: small ones seen from 60 to 120 m, poles 200, big ones 300 and more. One mesh for each material, few materials.
- Small props below 1500 triangles, landmarks below 40 000. Things on side streets and backs of houses simpler still.
- Glow and `town.halo` instead of lights. At most one `town.omni` for a lit thing, without shadow.
- No shadow from what is small or far. Never let thin or dense things fade.
- The whole demo builds within 300 ms.
- Colours of real materials (snow 0.72, concrete 0.25 to 0.4, dark iron 0.035), never pure white or black.
- Words invented or generic (АПТЕКА, ПРОДУКТЫ); streets, directions and metro may be real. No house numbers, phone numbers, private addresses.

## Style
As the code around it: tabs, short clear names, comments only for reasons. A lambda cannot change outer locals, typed arrays need typed values, faces wind clockwise seen from the front. Godot ends with code 0 in spite of script errors, so read the output.

## Your list
<kinds, how many of each on the map, how near one passes, which one matters most>

## Report
Functions and options, kinds, footprint and height of each, what is weak or missing, path of the last sheet.
