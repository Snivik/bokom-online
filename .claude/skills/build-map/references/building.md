# Building the map

Fields and rows are explained in `docs/map-format.md`. This is the order, and what goes wrong.

## Roads

```bash
python3 -I tools/import_osm.py tools/maps/<id>.osm.json.gz tools/maps/<id>.json game/maps/<id>
python3 -I tools/import_paint.py tools/maps/<id>.osm.json.gz tools/maps/<id>.json game/maps/<id>/paint.json
tools/map/check.sh <id>
```
Change the recipe, never the made files. Read what the importer prints:

| It says | Do |
|---|---|
| `cut off: junction ...` on your route or where traffic should come from | something is one-way without a way back. At the rim of the map add `loops` (from the lane that leaves to the one that comes back), or take in a street with `also` |
| the same far from the route | nothing, or leave the ways out |
| `crosses without meeting at` | one passes over the other: give heights (`ground`), or an `under` or `decks` row. **Every one of these within sight of the route is a question of levels** |
| a house on a road | `gone`, or the kind of the road is too wide. (The importer looks at corners only. The places check names houses whose wall crosses a road: the game does not build them.) |

The road check says which streets the route takes and how long it is. Hold that against the turn list. A shorter one has found a shortcut: add a stop.

**Widths.** The importer guesses from the number of lanes. Go through `walk.md` street by street and set `kinds` where the width differs by more than a metre. Do this before you dress anything, since `off` counts from the edge.

A kind's width is the ground one drives on, **between** the parked rows: parked cars stand outside its edge. So take 2.1 m off the kerb-to-kerb width of your notes for each parked row, then choose. A street of 9 m with cars on both sides is not a `street` of 9.7 m but a `one_way_1` of 5.8 m. Where one street changes on the way, name single ways in `kinds` by the end of their number.

**Yards and driveways** are often missing in the data or drawn as footways. Draw them with `roads`, tied to real ways by `["end", way]` and `["on", way, x, z]`. Real yard lanes are 5 to 6 m wide: take `court`. A yard that somebody named is a key place, so do not simplify it away.

**Petrol stations, squares, forecourts** are ground of their own: `paving`, `islands`. Putting the canopy at the kerb puts it on the road.

## Levels

- Heights come from the walk. A bridge is 5 to 6.5 m above what it crosses, a ramp climbs 3 to 5 in 100, an underpass needs 5 m headroom (4.2 where a sign says so).
- Give long bridges marks every 50 m with gentle ends, and let the climb begin where it begins in reality, often 100 to 200 m before the bridge.
- `snap: "between"` for the two halves of a wide road, `snap: true` for one way, `marks` with `on` for a ramp that belongs to one road.
- Every road that leaves a raised one needs its own row, or it ends in the air.
- After each change: `tools/map/check.sh`. It measures the jolt at 60 km/h. A step of 3 cm is a hit one feels. Causes so far: two slopes that meet at an angle, round caps at the ends of raised ground, and a ramp splitting off with a height of its own.
- To see one spot from above: `tools/map/spot.gd`.

**Real hills.** For anything outside a flat city take the land from a height model instead of the walk: `tools/import_heights.py`, with a tile of FABDEM (the ground without trees and houses; ask before you download it, 1 degree is some tens of MB; its terms are in `CREDITS.md`). Smooth 20 to 30 m or the roads get steps. Bridges and underpasses still come from the walk and count from the ground that is there. Then look at the profile of the whole route: does it climb where the person said it does?

## Big maps

- Set `area` as a band of 250 to 400 m around the route, not a rectangle round it. 20 km with everything in between is four times the loading time for things nobody sees.
- Making the map larger later: the size stands in the recipe **and** in `map.json`, and the heights have to be imported anew. When only one of them changed, an underpass lost its headroom, 4 km from the new part.
- Events begin and turn at junctions, so a stop in the middle of a long road needs a junction there.

## Not a city

- **Nobody parks at the edge of a highway.** `"rules": {"cars": 0}`, and cars only in car parks. The owner saw this at once.
- Set the other `rules` at the start: a village has no shops in its ground floors, no overhead wires and no city on the horizon.
- In the forest the light comes from your own headlamps. Put reflectors on posts, chevrons in bends and a lit thing every few hundred metres, or the drive is a black tunnel. Car parks need lamps as well: from the road a lit front looks fine, and standing before it one sees no ground.

## Key places and streets

Key places go exactly into `yard.json`, streets by metres into `dress.json`. `osm.py start` has made an entry for each street.

- One street at a time, with `walk.md` open. Every line of the notes becomes a row or is struck out with a reason.
- Houses first (`house` rows say what the outline there looks like), then edges, lamps, cars, trees, single things.
- The notes have houses in order, the rows want metres and `off`. This lists every outline along a street with both, and what a row has told it:
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path game -s "$PWD/tools/map/street.gd" -- <id> <part of the street's name> houses
  ```
  Match by order, length and storeys. Afterwards run it without `houses` and hold what stands there against the notes; it shows what the rules added as well, and how to forbid that is in `docs/map-format.md`.
- One outline has one look. Where the walk saw several fronts in one outline, take the one that tells most, and list the rest as missing.
- Where the notes say that something is *not* there, make sure that nothing puts it there.
- `dress.json` is written by hand. If a script helps to write a first version, throw the script away afterwards: on the first map it did not know the corrections made later and would have wiped them out.
- Run the places check after each street. What it calls left out found no room. Usually `off` or the metres are wrong. Do not push the thing in by force. Read the lines "little of a row is there" too. They do not fail, since a long row loses some of its things to gates and crossings, but a fence of which nothing is there is a mistake.
- Do not hand streets to several writers at once unless each street is a file of its own until merged.

## Beyond

- Every long street ends in something. Put it there: `far` with `mark` or `mark_on`.
- `view` 380 to 450 m with `mist` for a city. The haze hides where things begin to be drawn, so a longer view costs frame rate and shows things popping up.
- `skyline`: what stands beyond the haze, in the right direction.

## Events

- The stops are written by the starter. Set `start` a little after the place where the way out of a yard joins the ring.
- Whatever an event asks the player to reach must stay free of parked cars.
- Try each event eight times or more before you trust it. Traffic is dealt anew each time, so once is luck:
  ```bash
  for i in 1 2 3 4 5 6 7 8; do /Applications/Godot.app/Contents/MacOS/Godot --headless --path game -s res://tests/map_test.gd -- <id> <event> | grep -E "PASS|FAIL"; done
  ```
