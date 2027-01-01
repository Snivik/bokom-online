# Steps 1 to 3: photos, numbers, sound

**Search `docs/` and `memory/` first.** A wish may have been looked up for another car: what НИИШП tyres are stood in the notes of number 9. Photos of earlier cars are only on the owner's computer, in `reference/` of the main folder; a worktree does not have them.

## Photos

```bash
node tools/car/gather.mjs commons <id> "<category on Wikimedia Commons>" 1 "<words of other models, as a pattern>"
node tools/car/gather.mjs openverse <id> "<name> interior"
node tools/car/gather.mjs add <id> <address of the picture> <page it is on> "<author>" "<licence>"
node tools/car/gather.mjs drop <id> "<pattern of numbers or titles>"
node tools/car/gather.mjs get <id>
node tools/car/gather.mjs sheets <id> new
```

The first three only fill the list, `get` fetches. Look at the list and drop what the title already rules out before you fetch. A category two levels deep already wanders into every sister model: stay at depth 1 and give it words to skip.

Wikimedia tells programs to rest for ten minutes after about a hundred pictures. The tool then keeps what it has and stops (exit code 3 while searching). Do as it says: run `get` again later in the background, and do not edit `photos.json` yourself while it runs. (Photos that the owner adds in the wizard meanwhile are kept.)

**No number plates in the list.** The repository is public, and people name their photos after the plate. `gather.mjs` masks Russian, Soviet and Dutch ones in titles and links (`plates.mjs`), and the tests fail if one is left. Plates of other countries it does not know: read the titles before you commit, and write `(plate removed)` yourself. Once committed, a plate stays in the history.

Then look at every sheet and write into `photos.json` for each photo:
- `view`: front, front34, side, rear34, rear, detail, dash, inside, engine, under (or others that `car.json` names),
- `shows`: a few words, and which sister model it is if it is the wrong one,
- `suggest`: true for what the model should follow. Ten good ones beat fifty,
- `best`: true for the one to go by in each view. **Best is what was taken from far away with a long lens, exactly from the side or the front**: such a photo can be measured. Beauty does not count.

You have enough when there is one measurable side and front, both ends, wheel, lamps, handle, dials, seats, door trim, and something from below. Name in `car.json` what is missing, and ask the owner for photos of it: the wizard takes them.

Sister models look alike to everybody but their owners. Write the differences down before you label, and check every photo against them.

## Numbers

At least two sources for each, with links and the date in `docs/research/`. Encyclopaedias copy from each other, so two of them are one source. Where sources disagree, give both and measure the photo. Needed: length, width, height, wheelbase, tracks, weight, power and torque with revs, gears, final drive, tyre size, top speed, time to 100, kind of suspension. What you did not find goes into `facts` as "Not found".

Put `size` (metres: long, wide, high, wheelbase, tracks) into `car.json`. The checker compares the model with it.

Then the sets for `numbers`. Only what differs from `game/car/car_model.gd` is written down. `MASS` includes the driver. Try them:

```bash
node -e 'import("./tools/car/feel.mjs").then(async (m) => { const read = (await import("node:fs")).readFileSync, model = m.readModel(read("game/car/car_model.gd", "utf8")); for (const set of JSON.parse(read("docs/cars/<id>/car.json")).numbers) { const run = m.drive({ ...model, ...set.car }, "asphalt", 120); console.log(set.id, m.power({ ...model, ...set.car })[0], "hp", run.to100, "s", run.top, "km/h"); } })'
```

The true set must come out near the real car's top speed and time to 100 on asphalt. If not, a number is wrong. The forecast matches the game for pulling away and top speed; its braking distance comes out 5 to 7 m short, and ice is not right, so show neither as a promise.

Fun beats realism: suggest a set that can keep up in a race, and leave the true one on offer.

## Sound

Search for recordings under a free licence with one engine, few voices, and both idle and pulling. Phones cut everything below about 100 Hz.

```bash
node tools/car/listen.mjs reference/cars/<id>/sounds/<file> 4
```

lists revs and lines four times a second. The guess of the revs is easily one octave off: four cylinders fire twice a turn, so at 720 revs the lines stand 24 Hz apart. Confirm that by hand at two places. Then measure a stretch with gas and one without:

```bash
node tools/car/listen.mjs <file> on=24-35@1000-2600 off=0-2.9@600-900 docs/cars/<id>/heard.json
node tools/car/voice.mjs try <id> <voice>
```

Offer three or four `voices`, one of them `"today"` to compare with. You cannot hear them. Say so, link the real recordings beside them, and let the owner's ear decide.

For a car without any recording take the `heard.json` of the nearest engine (same number of cylinders, similar size), and say that you did.
