# What went wrong on the first map

The map `cats`, December 2026: 9 km, a ring road under an avenue, a railway bridge, two yards. It took three rounds. Each row is something its owner had to say. "Caught by" is what would find it today, and *eyes* means that nothing but looking will.

## The way of working

| What happened | Why | Now |
|---|---|---|
| "It doesn't feel like you went through the whole route frame by frame" | A scout had written a log with widths, fences and levels for every metre. The map was then built from the open data without it | You walk it yourself. Every line of the notes becomes a row or is struck out |
| "I also didn't see you take over my browser" | The user had offered to watch and got a finished thing instead | Say when the walk starts, use their browser |
| Work on streets that are not on the route | The shared link was routed afresh because of traffic | Turn list, length and "is this your route?" before anything else |
| The owner had to send two long lists | Most checks were written *after* they had found the mistakes | `tools/map/check.sh`, before handing over |
| 215 things stood in each other, 76 on a road | Five builders and three lists placed things without knowing of each other | One register of taken ground (`Town.taken`). New kinds must report to it |
| Fixes came while the list was still being told | Impatience. Three entries had one cause | Collect the whole list first |
| Corrections by hand were nearly lost | A one-off script had written `dress.json` and did not know them | Hand-written files stay hand-written, made files are never edited, a test compares |
| The map could not have been made again | The street data and half the tools were in a temporary folder | Data, recipe, notes and tools are in the repo from the first day |
| `docs/map-format.md` was named in the code and did not exist | Promised, never written | It exists. Keep it true |

## The place

| The owner's words, shortened | Cause | Caught by |
|---|---|---|
| The first street is far too wide | Lanes in the data times a standard width; the camera widens streets too | widths set street by street from the walk; *eyes* |
| This is a bridge, I haven't felt that it rises | Open data has no heights | "crosses without meeting" from the importer, levels in the notes |
| This part is a lot more multi-level, on your map it's completely wrong | The crossing was understood from above, never followed through each way | a cut from the side in the notes, each way followed once |
| A very narrow driveway is part of the track | Not in the data, so it was left out silently | asking about both ends; `places.md` |
| The start should be where the X is, in the yard, one behind another | A start on the street was easier | asking how they *drive* it |
| The petrol station stands on the road | Placed at the kerb like a kiosk | `paving` for forecourts; places check |
| Markings are not Russian | Invented from memory | rules looked up, then tested (`road_marks_test`) |
| The skyline is flat | One row of boxes | *eyes*, "ahead" in the list |
| Shops look frosted | One material for all glass | *eyes*, ground floors |

## The driving

| The owner's words, shortened | Cause | Caught by |
|---|---|---|
| Bumpy | slopes meeting at an angle, round ends of raised ground, ramps that split sideways: jolts of 8 to 47 m/s² | ride check |
| Strange light on the bridge | rails and lamps followed the ground below the bridge | places check, *eyes* at night |
| Cars in lamp posts, in a wall, in a house | things and parked cars placed by different rules | places check |
| Bins through a divider, posts in the road | `off` counted from the wrong road where two run side by side | places check |
| Things hang from the ceiling of the underpass. "Pure slop" | skirts of the ground tiles above | places check, *eyes from inside* |
| No railing on the bridge, gap in the divider | edges made only for the ends of roads | places check |
| Only one of two crossing signs | placed at one edge | *eyes*, signs |
| Cars appear out of nowhere and turn in an instant | when no hidden place was free, traffic took a visible one; lanes that lead nowhere | traffic check |
| Houses "render in place" | drawn from a distance the haze had not closed yet | `pops`, `view` and `mist` |
| Parked cars stood on the stop of the errand | rows know nothing of events | event check with a driver |

## What a newcomer found

Somebody who knew nothing of this project built a second map, a ring of 1.6 km, with this skill alone. It worked, and showed what the skill and its checks had kept quiet about:

| Found | Now |
|---|---|
| Six rows broken on purpose, and every check stayed green: a misspelt word, a house that is not there, a lamp inside a house | the places check reads the lists for words nobody knows and reports whatever found no place |
| The same check then found a mistake on the *first* map that three rounds had missed: a landmark of 128 m stood there as a plain office block, because a row of the street pointed at the same house | a landmark is never painted over |
| No way to learn at which metre a house stands, so everybody would write a script for it | `tools/map/street.gd` |
| Notes give kerb to kerb, kinds want the ground between parked rows | in `building.md`, with an example |
| Notes from another map were for the other side of the junction | compare direction, ends and length first |
| The car of a new map looked nowhere | the starter is mended, the ride check looks at it |

Let somebody new follow the skill whenever it has changed much. The writer no longer sees the gaps.

## What the second big map taught

Rublyovka: 20 km through forest and hills, a luxury village, motorcades. Two remarks from the owner before the first drive, the rest from our own checks:

| Found | Why | Now |
|---|---|---|
| "I see you're putting cars along the road. Federal highways don't allow that" | the parking rule of a city | `rules.cars`, and a check that nobody stands at the edge |
| "this track has a lot of elevation change which is what's gonna make it fun" | the first map had heights by hand only | real heights, `tools/import_heights.py` |
| Three buildings were placed, no complaint, and they were not there | the list was read at one stage and the kind belonged to another | the places check looks for each thing of `far` |
| An underpass lost its headroom when the map grew elsewhere | size changed in one file of two | the lists check compares size and heights |
| A motorcade drove through the player, though its test was green | the game did not give it its height on slopes | tried in the real game; see checking.md |
| Its cars ran into each other after a bump | whoever was hit kept his number in the line though he now drove at the back | they follow whoever is in front |
| The ride check found steps of 11 m/s² in a smooth bend | it took metres of the middle line for metres driven | it uses the way really made, and its limit went from 11 to 6 |
| A big house seemed to stand on a drive | it had told the rectangle around it, not its outline | big models tell `Town.taken` their real ring |

## Things that cost time

- A test that passes once is luck, since traffic decides much. Run events eight times or more.
- Frame rates measured beside other windows, or at another window size, say nothing.
- Godot ends with code 0 in spite of script errors. Read the output.
- After adding files run `--headless --import`, or classes are unknown.
- Without a window, places inside a MultiMesh are zeros, so whatever looks at them needs one.
- A new route failed at once with the old importer because it asked for things only `cats` had. Try tools on a second example before calling them finished.

## Add yours

After each map: what did the user have to say that this skill did not catch? One row, with the check that now does.
