# Starting in a yard, and things at exact places

A yard is too narrow for a grid of race cars, and too well known to be dressed by rules.
Two parts of a map's data are for it. The map `cats` uses both.

## The start (files in `maps/<id>/events/`)

- `"grid": "file"`: the cars stand one behind another in the middle of the road, 9 m apart, you last.
  Without it they stand staggered in two columns, as on a street.
- `"out": [[x, z], [x, z]]` (races): the way from a yard to the ring. The first place is where the last
  car stands, the second is the next junction to make for. The ring itself never passes the yard: a lap
  counts from `"start"`, which should lie a little after the place where the way out joins it.
- An open route (`"closed"` left out) on a map of real streets may begin and end anywhere on a road, not only
  at a junction. It takes the shorter way out of the place and into it.
- `"back"` and `"hint"` (errands): what the display and the message call the way back.

On the way out the computer's drivers follow each other and do not overtake (`Rival.then`). Waiting there
does not count as being stuck. On a road of kind `court` there are no arrow boards at the bends.

## Exact places (`"places"` in `map.json` names the file, its list is `"spots"`)

Places are `[x, z]` in metres on the map; `front` is the way a thing looks, also as `[x, z]`.
Each row has one of these:

- `"put": kind` puts a thing from `KitProps`; `"with"` holds its options, `"vary"` makes each of a row a little different.
- `"lamp": kind` puts a street lamp whose arm reaches along `front`; `"led"` makes it white, `"strength"` weaker or stronger.
- `"car": kind` parks one car; `"snow"` from 0 to 1, `"paint"`.
- `"cars": 0.95` parks a row; the number is the share of places taken. With `"nose"` the noses stand in line.
- `"tree": size` plants a tree.
- `"edge": kind` runs a fence along `"line": [x, z, x, z, ...]`. Seen from its front, the line starts on the right.
- `"house": {...}` tells how the house at `at` looks, with the same words as in `dress.json`. It wins over a row there.
- `"trim": "round_tower"` adds balconies and white belts to the tower at `at`.

Where: `"at"` is one place, `"all"` a list of them, `"from"`, `"to"` and `"every"` a row.

Check a yard with `tests/map_test.gd -- cats start` (everybody gets out, nobody touches) and
`tests/clear_road.gd -- cats` (nothing stands on a road).
