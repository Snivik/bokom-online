# Walking the finished map

## 1. What a machine can see

```bash
tools/map/check.sh <id>
```
runs side by side, without a window, half a minute for a small map and three for a big one. While somebody plays it takes only what the game leaves over:

| Part | Says |
|---|---|
| files | the made files are what the recipe gives |
| ride | the route is on the road, takes these streets, has the length that was drawn, is not steep, does not lean, has no steps |
| places | nothing stands in something else or on a road, no word on the lists is misspelt, every house, landmark and thing on them found its place, long rows of which little is there, houses that were not built, no bare edge high up, nothing hangs into an underpass, no rail lies across a road |
| traffic | cars turn like cars, do not appear in plain sight, do not knock into each other |
| each event | a driver at your wheel gets to the end, rivals do not get lost |
| start | everybody gets out of the yard and nobody touches |

`tools/map/check.sh <id> window` needs a window, so not while somebody plays: loose things on the road, pictures along each route, frame rate.

**A green list does not mean that the map is good.** It means that the mistakes of the last map are not in it. An empty map is green too.

Tests drive a world of their own, not the game. What a car needs from the game's loop (its height, its splashes, who is awake) can be right in the test and missing on the road: the first motorcade drove through the player on a slope, with all tests green. So go and stand in the way of anything new that moves, in the real game, on a hill.

## 2. What only eyes can see

Pictures every 150 m of each route are in `captures/<id>-<event>/`. More, closer, or to the side:

```bash
MAP=<id> tools/pictures.sh along <event> 50 1200 1800
MAP=<id> tools/pictures.sh along <event> 100 0 9000 70
MAP=<id> tools/pictures.sh shots x/z/heading:yaw:pitch:speed
```

Hold each against `walk.md` for that metre. Go through this list, which is the first owner's list made general:

- **Width**: would two cars and a parked one fit as they do there?
- **Levels**: does the bridge climb where it should, does one look down on what lies below, what does the underpass look like *from inside, at the ceiling and at its mouths*?
- **Edges**: does every raised edge have its railing, does the divider run on without gaps, do fences have openings where gates are?
- **What stands at the kerb**: near enough to look right, far enough not to be hit? Does its front face the driver?
- **Signs**: is a crossing sign on each side and at its crossing? Does the paint on the road follow the country's rules?
- **Ground floors**: shops where there are shops, dark where there are none, glass that is glass.
- **Light**: which side of the street are the lamps on, and are they warm or white? No band of light on ground that was raised.
- **Ahead**: what closes the street, what stands on the skyline, is there depth in it?
- **Behind and beside**: turn round at each key place.
- **Moving**: drive two stretches with `speed`, and look for things that pop up, flicker or slide.

Then write down what is wrong before you mend anything, as for the owner's list.

A window that is covered by another stops drawing, and pictures taken then are old ones or never come.

## 3. What it costs

Aim for 60 frames a second in the heaviest place on a laptop. Measure alone: no other window, no tests, no builders at work, and always at the same window size, or the numbers say nothing.

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game -- --map=<id> --bench=10
/Applications/Godot.app/Contents/MacOS/Godot --path game -- --map=<id> --profile=<metres along the tour>
```
`bench` in `map.json` names the places to measure: put the busiest crossing, the longest view and the key places there. The second switches effects off one at a time and tells what each costs.

If it is too slow, in the order of what helped most:

1. **Shadows.** Small and far things cast none; big ones cast from a simple copy (`Town._shade`, `Town.cast`).
2. **Things that fade** are drawn like glass. Trees and fences must not fade, but be swapped for a simple copy that stays.
3. **What nobody sees.** Backs of houses that face no road, details above the third floor of a house 60 m away, things behind closed fronts, the inside of anything. `Cover` knows what houses hide.
4. **Secondary things get simple models.** The bin shelter on the route has slats, the one in a side street is a box with a texture. Decide by how near and how slowly one passes: at a stop 3 m away everything counts, at 60 km/h and 15 m away only shape and colour do.
5. **`seen_from`** shorter for small things. Then check with `--shots=pops/<metres>/90` that nothing jumps into view.
6. **`view` shorter with more `mist`**, only after asking: it changes the mood.

After each step take the same picture again and compare. The gain must be in the numbers and the loss must not be in the picture.

## 4. Before you hand over

- `tools/test.sh` in full, once nobody is playing.
- Drive the route yourself in pictures from start to finish, once each way.
- Search your notes, labels and files for house numbers, names and phone numbers.
- Is the map listed in `README.md` and in `docs/roadmap.md`? Is the credit for the data on the map screen?
- Tell the user: what is there, what you guessed, what you could not see, what it costs in frames.
