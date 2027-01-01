---
name: build-map
description: Builds a playable map of real streets for Bokom Online from a route somebody draws, by walking it in street view the way they would drive it. Covers taking the route apart, asking about the places that matter, the walk and its notes, the catalogue of what exists and what is missing, handing models to subagents, building, dressing, checking and tuning the map, and what to do with the owner's list afterwards. Use it whenever the user shares a map link, a drawn track, a walkthrough or screenshots of streets and wants to drive there, asks for a new map, track, district, street or yard, or says that a place on a real-streets map looks wrong, even if they do not mention a skill or the word map.
---

# Build a map from a walk

Somebody knows these streets by heart and wants to drive them at night. The measure is their sentence about the first map: "Make it feel like I'm home please, not like MSFS generated it out of satellite images." Open data gives the lines. **The walk gives the place**: how wide it feels, which fence, where the bridge starts to climb. The first map was sent back because it was built from data while a finished walk log lay beside it unread. So do not build a street you have not walked.

Read before you start:
- `docs/map-format.md`: the files of a map and every field.
- [references/retro.md](references/retro.md): what went wrong on the first map, and what catches it now. Read it again before you hand over.

What you make, and where it lives, so that another session can carry on:

| File | From phase |
|---|---|
| `docs/maps/<id>/route.md`, `places.md`, `walk.md`, `assets.md` | 1, 2, 3, 4 |
| `tools/maps/<id>.osm.json.gz`, `tools/maps/<id>.json` | 1, 6 |
| `game/maps/<id>/` | 1, 6 |
| new models in `game/town/kit/` | 5 |

Templates for the notes are in `assets/`. Write into them as you go, not at the end: a walk of 9 km is more than one context holds.

## Rules that hold throughout

- **Street view is for looking.** Take no picture, tile or data from it into the repo, not even as a reference. Notes are in your own words. Geometry comes from OpenStreetMap, which has a licence for it; its credit is on the map screen and in `CREDITS.md`.
- **Homes stay private.** Routes often begin or end at one. No house numbers, no names, no "X lives here" in notes, labels, file names or commit messages. Do not send the route to any service beyond the one the user drew it on and the data server, and ask that server for a district, never for an address.
- **The person outranks the walk, the walk outranks the data, the data outranks your guess.** When they say the street is narrower, it is. When you counted five storeys and the data has seven, count again on another frame, then believe your eyes.
- **Do not disturb a game in progress.** `pgrep -fl "Godot --path game|Bokom Online"` before you open a window or start something heavy. While somebody plays, run only checks without a window, with `taskpolicy -b` in front on a Mac, and never edit the folder they play from: work in a copy or a worktree.
- **A changed map shuts out everybody with the old one online.** Friends need new packages and the server a new deploy. Say so before you change a map that is in use.

## 1. The route

Ask for a link or a screenshot from a service with street view. Then make sure you have *their* route: a shared link is often routed afresh when opened, and traffic bends it.

1. Open the link and read the turn list, the length and the via points. Compare with the picture they sent. If it is a drive with the start and end at the same place, every part driven twice needs its own via points.
2. Get the district's data: `python3 -I tools/map/osm.py query south,west,north,east` prints the question for overpass-api.de. Take 400 m more on each side than the route reaches. It is a download, so tell the user what, from where and how big, and wait for their yes.
3. Trace the route on the data and hold it against the turn list, street by street and in length:
   ```bash
   python3 -I tools/map/osm.py trace <data> <recipe> @lat,lon @lat,lon ...
   ```
   (`recipe` needs only `middle` and `size`.) Give a stop on every street. "Turns on the spot" means that a stop lies on the wrong road. More than 5 % off in length means a wrong turn somewhere.
4. `python3 -I tools/map/osm.py start <data> <id> "Name" @lat,lon ...` writes the first files. A race needs a ring; anything else becomes a drive there and back.
5. **Show the turn list with lengths and ask "is this your route?"** This costs one message. Building on the wrong streets means starting over.

Write `route.md`.

## 2. The places that matter

Ask which places they want to recognise, and why. Usually three to eight: a yard, a gate, a bridge, a junction with levels, the shop on the corner. Ask in one go, and add what you suspect yourself: anything with levels, and both ends of the route.

For each write an entry in `places.md`: what it is, what they said about it **in their words**, where on the route, from which side it is reached, and what must be right. Their own photos and drawings are worth more than any panorama; look at every one and write down what it shows, since the picture will not outlive the session. Ask how one *drives* it: which entrance, which lane, on which level. At the first map the yard's narrow way in, the flyover's order and the place of the start were all missed until the owner drew them.

## 3. The walk

Go along the whole route yourself, in the user's browser if they want to watch, frame by frame. How to do it with each service, what to write for each stretch, and how to look round at a key place: [references/walking.md](references/walking.md). Read it now.

Notes from an older map help only where they fit: compare direction, both ends and length of the street before you use a line of them. The same name may mean the stretch behind the junction, and left and right change with the direction.

Do not hand the walk to a subagent. What you did not see you will not miss when it is absent. A second pair of eyes for side streets is fine.

The walk is done when for every 50 to 100 m of the route `walk.md` says, for both sides: width and lanes, edge (kerb, rail, fence, wall) with its distance, houses with storeys and colour, lamps, what stands there, level and slope. Gaps are marked "not seen".

## 4. The catalogue

Now hold the notes against what the game already has.

```bash
tools/pictures.sh kits
tools/pictures.sh kits each
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game -s "$PWD/tools/map/stock.gd"
```
The first photographs all models at night as a driver sees them (sheets `captures/kits/<kit>.png`, `<kit>_2.png` and so on), the second every single thing with its name (`each.png`, `each_2.png`...), the third lists all names with sizes and needs no window. Look at the sheets. Names mislead, pictures do not. If somebody is playing and you may not open a window, begin with the list, mark each choice "not seen", and look before you hand over.

Fill in `docs/maps/<id>/assets.md` from the template: every kind of thing in the walk is **have** (name and options), **bend** (exists, needs another colour, size or option) or **missing**, with how often it occurs and how near one passes. The picture of a thing that exists is ours. For a missing one describe its shape with measurements, draw a small SVG where words fail, and link to the place in street view.

Sort the missing by *how much of the feeling hangs on it*: what stands at a key place, then what repeats along the way, then what is seen once from afar. Show the user the sheets and the list of missing things. They will say which ones matter and which you got wrong.

## 5. The missing models

One subagent for each family (edges, small things, houses, landmarks, vehicles), not for each object, at most five at once. Each works in its own copy of `game/`, because two writers in one folder overwrite each other and the user may be playing. How to brief them, take their work over and merge it: [references/assets.md](references/assets.md). The brief is in [assets/brief.md](assets/brief.md); fill it in rather than writing a new one, since each of its lines stands for something that went wrong without it.

Look at every model yourself, at night, from the road at 1.15 m, before you place it.

## 6. Build

In this order, because each step stands on the one before. Details and pitfalls: [references/building.md](references/building.md).

1. **Roads**: import, then correct widths, missing yards and driveways, stubs, turning loops where big roads leave the map.
2. **Levels**: bridges, tunnels, ramps, slopes. Open data has no heights. All of them come from the walk.
3. **Drive it bare**: `tools/map/check.sh <id>` until the road is right. Then let the user drive the empty streets for five minutes if they are there. Widths and levels are cheap to change now and dear later.
4. **Key places**, exactly, in `yard.json`.
5. **Streets**, one after another in driving order, in `dress.json`, with `walk.md` open beside it. `tools/map/street.gd` tells what stands along a street and at which metre.
6. **Beyond**: landmarks on the axis of a street, skyline, haze.
7. **Gatherings** (`meets.json`): at least two places with their ways. Things at exact places: `docs/exact-places.md`.

## 7. Walk the map

Machines first, then eyes, then tuning. The whole pass, with numbers: [references/checking.md](references/checking.md).

```bash
tools/map/check.sh <id>
tools/map/check.sh <id> window
```
The first knows whether anything overlaps, stands on a road, hangs into an underpass, jolts the car or leads nowhere, whether traffic behaves, and whether every race and errand can be driven to the end. The second photographs each route and measures the frame rate.

Then go through the pictures every 100 to 150 m **beside `walk.md`**, and at every key place from each side it is reached. For each ask: would somebody who grew up here know where they are? Correct, and look again. At least two rounds.

## 8. Hand over

Tell the user in a few lines what is there, what you guessed, and what you could not see. Then let them drive, and **let them finish**: they will send a list, one thing at a time, with screenshots. Collect it all in `places.md` before you change anything, as one cause often explains several entries.

For each entry find the cause, and ask whether a check could have seen it. If yes, add the check to `game/tests/` first and watch it fail. That is how the checks in phase 7 came about.

Commit when the person who knows the streets has driven them and is content, not before. Then write in `memory/` what this map taught, and add to [references/retro.md](references/retro.md) what this skill did not catch.

## How much is enough

A route of 1 to 2 km on flat streets needs a handful of new models at most. The first map (9 km, three levels, a yard) took 5 builders and three rounds. If the user wants a quick look, stop after step 6.3: a drivable bare map from a link takes minutes. Say that it is bare.
