# What a map is made of

A map is a folder `game/maps/<id>/` with `map.json` in it. Maps in the player's own `user://maps` work too. They are only data, never code. `game/town/game_map.gd` reads them.

Places are `[x, z]` in metres: x to the east, z to the **south**, `[0, 0]` in the middle. A line is `[x, z, x, z, ...]`; only the `line` of a street in `dress.json` is a list of places, `[[x, z], [x, z], ...]`. Colours are `[red, green, blue]` from 0 to 1, as they look by daylight. `about` is for people, the game ignores it.

Two kinds of map:

| | Invented (`estate`) | Real streets (`cats`) |
|---|---|---|
| Roads | written by hand in `map.json` as `roads` | `streets.json`, made by `tools/import_osm.py` |
| Houses | placed by rules | `buildings.json` from the same tool, dressed by hand in `dress.json` |
| Change it in | `map.json` | the recipe `tools/maps/<id>.json`, `dress.json`, `yard.json`, `map.json` |

**Never edit `streets.json`, `buildings.json` or `paint.json`:** the next import overwrites them. Never let a script write over `dress.json` or `yard.json`: they hold what somebody saw, and corrections made by hand.

## map.json

| Field | What |
|---|---|
| `format` | 1 |
| `name`, `about` | what the menu shows |
| `size` | `[wide, tall]` in metres. The ground is baked at one point per metre, so size costs loading time; above 12 km² only the ground near roads is kept. It stands in the recipe too, and both must say the same |
| `credit` | shown on the map screen. `"© OpenStreetMap contributors"` for real streets, always, and where the heights come from |
| `start` | `{"at": [x, z], "facing": [x, z]}` for free roam and for joining online |
| `streets`, `scenery`, `dressing`, `paint`, `places` | names of the files `streets.json`, `buildings.json`, `dress.json`, `paint.json`, `yard.json` |
| `heights` | name of `heights.json`: the real lie of the land, made by `tools/import_heights.py`. Made for one `size` of the map, so **change the size and import the heights again**, or every hill slides |
| `rules` | what the rules may add, see below |
| `convoys` | motorcades: `way` (stops, with `closed`), `from` and `to` in metres of it, `every` `[least, most]` seconds, `pace` in m/s, `groups` of car models. They come out of sight and stop for nobody. The first `long_saloon` or else `big_saloon` of a group is the one they guard, and each `box_offroader` is a guard |
| `snow` | `clean`: names of the roads that start clean and that ploughs keep clean. `packs`: how many trucks each pack has at most, `[5, 4]` for two packs. `every` `[least, most]`: seconds between two packs on clean roads, usually `[30, 90]`; `elsewhere` the same for all other roads, usually `[240, 480]`. Without `snow` there is one pack of 2 and no road starts clean |
| `roads`, `lots`, `islands`, `zones`, `buildings`, `infill`, `landmarks` | an invented map has these here; see `estate` |
| `kinds` | changes road kinds for this map: `{"street": {"bank": 0.75}}`. The standard ones are in `game/town/road_kind.gd` |
| `traffic` | models of the traffic cars, in turn. `saiga` is any of the light lorries |
| `bus_stops` | `[x, y]` of bus stops, for a map without `stops` in its street data. Buses pull in at all of them, see `game/town/bus_stops.gd`. On the estate they are the shelters that `scenery.gd` puts up: if its dice fall another way, `bus_test.gd -- clear-estate` prints the new list |
| `help` | how many broken-down cars with a pickup of the road patrol behind them stand at the roadside. Left out: 3 |
| `busy` | how many cars each player has around, 20 to 32. Left out: as many as `traffic` has names |
| `busy_highways` | how many more on highways. Left out: 40% of `busy` (`GameMap.MORE`) |
| `highways` | names of roads that count as highways although they have fewer than two lanes each way. All wider ones do by themselves |
| `world` | `{"at": [x, y], "wide": 0.165}`: where the map lies on the world map (1600 by 900, the middle is 0, 0), and how many of its units a metre is. Maps without it stand in a row below |
| `exits` | highways that lead out: `[{"at": [x, z], "facing": [x, z], "to": "rublevka", "board": ["↑ Рублёвка"]}]`. `at` lies on the lane that leads out, some 60 to 100 m before the road ends or turns round, and behind the last turning somebody may want to take. `to` is a map that has an exit leading back here; without it the road fades into the night. `board` is the blue sign before it |
| `zone` | `city`, `blocks`, ... what the rules build where nothing is written |
| `view`, `mist`, `banks` | metres until the haze has closed, how it thickens, low drifting mist. See [how-it-works.md](how-it-works.md#view-distance) |
| `skyline` | `{"kind": "centre", "towers": [{"what": "city" or "stalin", "at": [x, z], "size": 1}]}`: painted, beyond the haze. `{"kind": "woods"}` for a map in the forest: a dark line of treetops and no lit windows |
| `crossings`, `lights` | zebras and traffic lights. The data brings lights of its own, and `lights` here takes the place of **all** of them; it brings no zebras, except those at lights |
| `labels` | words on the map screen |
| `tour` | stops of a round trip; pictures and measurements count metres along it |
| `bench` | `{"name": metres along the tour}`: where the frame rate is measured. Put the heaviest places here |

`rules`, for places that are not a city:

| Field | What |
|---|---|
| `cars` | share of the parking places taken at the roadside. **0 on a highway**: nobody stops there, and the places check then watches that nobody does. Parked cars go into car parks, with a `line` of their own |
| `shops`, `wires`, `lamps` | share of fronts with a shop; overhead wires; whether lamps are added where the list has none |
| `houses` | `"villas"` instead of city blocks |
| `stops` | what a bus stop looks like, `"wood_stop"` |
| `forest` | `{"mix": {"spruce": 0.35, "pine": 0.25}, "dense": 0.8, "under": 0.4}`: the woods of the data become forest with undergrowth |

## meets.json

`{"meets": [...]}`, the places at the roadside where something can be begun. At least two for each map.

| Field | What |
|---|---|
| `id`, `name`, `about` | `id` is also the name of the best time: do not change it |
| `kind` | `race` if it is left out, `rally`, `drift` or `errand` (there, stop, back). In all but races only people take part |
| `at` | where they stand, as a place near the road. They look for free ground beside it |
| `line` | a few words for the display after the length of the way |
| `stops` | the way as places, each taken to the nearest junction and joined by the shortest way. Name every turn, and a junction in between where a shortcut would be shorter. A way that is not `closed` may begin and end anywhere on a road of a real-streets map. All but `drift` need it |
| `closed`, `start`, `laps` | a ring; the line is `start` metres after the first stop. `laps` is what the leader finds set. For a rally `start` is where the clock begins, so the lads must stand near there |
| `metres` | how long the drive is on the street data. The road check fails if `stops` lead another way |
| `shut` | street names that the way must not use |
| `file` | cars start one behind another, where there is no room for two |
| `was` | the event of before 0.1.0 whose best time counts here, because the way is the same |
| `par`, `end`, `times` | rally: seconds of a computer driver at the limit, metres before the end where the finish stands, the locals with their `pace` (1 is `par`) |
| `place`, `lot`, `posts`, `seconds`, `scores`, `where` | drift: the first car on the line (`at`, `facing`), which car park of `map.json`, which of its lamp posts, how long, the locals' points, a word for the display |
| `place`, `back`, `hint`, `ending` | errand: where to stop, for how many `seconds`, what is said |

`meets_test.gd -- places <id>` checks that they stand clear of the road, that everybody has room at the start and that no two hear the same horn.

## overview.json

The map as seen from far above, made by `tests/overview.gd`. Never edit it, and make it again when roads or lamps have changed.

## The recipe, `tools/maps/<id>.json`

```bash
python3 -I tools/import_osm.py tools/maps/cats.osm.json.gz tools/maps/cats.json game/maps/cats
```
Ways are named by the last digits of their number in OpenStreetMap. `tools/map/osm.py draw` shows them.

| Field | What it says that open data does not |
|---|---|
| `middle`, `size`, `area` | where the map is and which part of it is built |
| `leave_out`, `holes`, `also`, `keep` | ways not wanted, areas where only some are, service roads that are, stubs to keep |
| `kinds` | road kind by street name, or by the last digits of one way where a street changes. **This is where a street gets its true width** |
| `roads` | drawn by hand, for yards and driveways: `points` may be `["end", way]`, `["start", way]`, `["on", way, x, z]`. `way` may be the `name` of another road drawn by hand. Within half a metre of an end the two are joined there |
| `loops` | where big roads leave the map, traffic turns round instead of vanishing |
| `hills` | what `import_heights.py` does with the tile: `smooth` metres, `times` how much steeper than real, `zero` the place that is height 0. The tile itself is big and stays out of the repository |
| `ground` | heights by hand, on hills counted from the ground that is there: an `area` with a `height`, a `path` of `[x, z, height]`, or `marks` of the same `on` one road. `snap` takes the roads along, `sheer` makes a wall at that side, `last` marks ramps that leave a cutting, `before` changes the land first, and the roads are then levelled through it |
| `under` | a road below others: its ways, heights along it, `clear` headroom, `mouths`, `boards` |
| `decks` | flyovers one only drives under |
| `paving`, `islands`, `called` | forecourts, raised islands, names for nameless stretches |
| `buildings` | single houses: `style`, `paint`, `tall`, `flood`, `crown`, `legs`, or `gone` |

It prints what it doubts: roads that cross without meeting, houses with a corner on a road, marks that fall together. Read all of it. A house whose wall crosses a road is found later: `places_test` lists it as not built.

## dress.json

`dress` is a list of ways: `name`, `way` (stops, like a route) or `line` (points), and `rows`. Every row counts metres `from`, `to`, `every`, or `at` (one or a list) from the start of its way. `side` is `L`, `R` or `both` for somebody driving that way, `off` is metres from the **edge of the road**, `face` is `road`, `driver`, `along` or `away`. A `way` runs between junctions; a street that ends at the rim of the map needs a `line`.

| Row | Example |
|---|---|
| `edge` a fence, wall or rail | `{"edge": "green_sheet", "side": "L", "from": 84, "to": 186, "off": 4.4}` |
| `lamp` | `{"lamp": "lamp_led", "side": "R", "from": 14, "to": 545, "every": 37, "off": 2.5, "led": false}`; also `twin`, `dead`, `strength` |
| `cars` parked, share of places taken | `{"cars": 0.88, "side": "R", "from": 127, "to": 356}`; `nose` parks across, `kinds`. With `"cars": 0` nobody parks there |
| `put` a single thing | `{"put": "billboard", "side": "R", "at": [486, 1000], "off": 6, "face": "driver", "size": [8, 4]}` |
| `put` a road sign | `{"put": "sign", "side": "R", "at": 40, "off": 1.2, "face": "driver", "with": {"face": "speed_40", "more": ["zebra"]}}`. `with` holds options that share a name with something the row says itself |
| `trees` size | `{"trees": 1.1, "side": "R", "from": 20, "to": 350, "every": 14, "off": 3.4}` |
| `house` look of the house at that place, the nearest outline within 14 m of the point `off` metres behind the edge | `{"house": {"kind": "stalin", "floors": 7, "paint": [0.66, 0.6, 0.47]}, "side": "R", "at": 105, "off": 9}` |
| `forest` a belt of it along the road | `{"forest": {"pine": 0.6, "birch": 0.4}, "side": "R", "from": 330, "to": 560, "off": 6, "deep": 20, "dense": 0.7, "under": 0.2}`; `wall: false` without the dark mass behind it, `tall` |
| `put` things in a row | `{"put": "thuja", "side": "R", "from": 186, "to": 316, "every": 2.3, "off": 13}` |
| `mark`, `mark_on` landmark, alone or in place of a house | `{"mark": "cemetery_gate", "side": "L", "at": 0, "off": 7}` |

`off` left out means 3.4 for an edge, 1.6 for lamps, trees and things, 1.1 for cars, 2.7 for cars that stand across.

**What the rules add where the lists say nothing:** parked cars on four of ten places of every `street`, `narrow` and `yard`; lamps on alternating sides, except within 21 m of one from the list; shops in a quarter of the fronts on a `street`; fences, trees, bus stops and traffic lights from the data. Against it: `"cars": 0`, lamps `every` 33 m or less, `"shops": 0` in the look of a house.

`far` holds things not beside a way: `mark` or `put` with `at` and `to` (what it faces). `at` is the middle of the front for houses. Nothing moves them if they are in the way; the places check says so, and says when one is not there at all.

`sets` names whole ensembles that a kit brings along with its places, such as `luxury_village`.

What there is to choose from:
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game -s "$PWD/tools/map/stock.gd"
```
```bash
tools/pictures.sh kits
```
What stands along a street now, in the numbers of `dress.json`: every house with its metres and `off`, and all things.
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game -s "$PWD/tools/map/street.gd" -- cats Декабрьская
```
Options of a thing are the `o.get(...)` lines of its function in `game/town/kit/`; those of houses are listed above `KitHouses.raise`.

Things that cannot move are placed first, then walls, big things, posts, cars, small ones. Each asks `Town.taken` whether its ground is free, moves a little if not, and is left out if nothing fits; `places_test` names what was left out, what a list calls by a wrong name, and long rows of which little is there. So a new kind of thing must tell `Town.taken` what ground it covers, or nothing keeps clear of it.

## yard.json

Things at exact places, for yards and key places: [exact-places.md](exact-places.md).

## After a change

`tools/map/check.sh <id>`. A map's files are compared when somebody joins online, so a changed map needs new packages for everybody **and** a new server.
