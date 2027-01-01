# Things at exact places

A yard is too well known to be dressed by rules. The map `cats` shows how it is done.
(Races used to start in a yard, in single file. That went with the event menu, see [decision 0006](decisions/0006-free-roam-is-the-game.md).)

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

Check it with `tests/clear_road.gd -- cats` (nothing stands on a road). On a road of kind `court` there are no arrow boards at the bends.
