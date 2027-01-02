---
name: build-car
description: Brings a real car into Bokom Online from its name alone. Covers looking for photos, facts and recordings, working out how it drives and sounds, opening the car wizard for the owner's picks, having a subagent build a detailed model in Blender from the photos, checking it, and making the versions the game needs from it (one to sit in, one for traffic with people inside, one parked under snow) with dirt, damage and odd lamps. Use it whenever the user names a car, bus, truck or other vehicle they want to drive or see in the game, asks for a more detailed or realistic car, cabin, dashboard, driver or traffic, wants to change a car that was built this way, or says that a car looks, sounds or drives wrong, even if they do not mention a skill or the wizard.
---

# Build a car from photos

Somebody sat in this car as a child, or learned to drive in it. They notice a wrong curve of the wing before they can name it. The measure is two sentences of the owner: "resemble real-life cars" the way GTA does, and "at least the Assetto Corsa level of detail". **The photos give the car. Memory gives a car of that kind**, which is how blobs are made. So never model a part from memory that a photo can show.

**A car nobody sits in** (traffic, parked, a type and not a make) doesn't need all this: take the lighter way, [references/street.md](references/street.md).

Read before you start:
- `docs/decisions/0004-cars-from-photos.md`: what may be taken from a real car and what may not.
- [references/retro.md](references/retro.md): what went wrong so far. Read it again before you hand over.

| What you make | Where | Step |
|---|---|---|
| list of photos and recordings with authors and licences | `docs/cars/<id>/photos.json` | 1 |
| what there is to choose, with facts and sources | `docs/cars/<id>/car.json` | 2, 3 |
| what was measured in a recording | `docs/cars/<id>/heard.json` | 3 |
| the owner's picks | `docs/cars/<id>/picks.json` | 4 |
| what became of every pick and wish | `docs/cars/<id>/checklist.json` | from 4 on, at the end of every step |
| notes on every part: seen where, how large, what is guessed | `docs/cars/<id>/parts.md` | 5 |
| every part: how it is made, what holds it, what it touches | `docs/cars/<id>/puzzle.json` | 5 |
| where the photos were taken from | `docs/cars/<id>/outside_cameras.json`, `inside_points.json` and `inside_cameras.json` | 5 |
| the machines that make parts, for all cars | `tools/car/blender/factory.py`, small turned and cast things in `shapes.py` beside it | 5 |
| the program that builds the model | `tools/car/models/<id>/` | 5 |
| the finished model and its versions | `game/car/models/<id>/` | 7 to 10 |
| toys, drinks and other things for any car | `tools/car/things/`, built into `game/car/models/things/` | 8 |
| photos, recordings, renders | `reference/cars/<id>/` (git ignores it) | 1, 5 |

## State of this skill

The first car, the 2101, is on its way through. Steps 1 to 7 work, for the outside and the inside. Step 5 was done twice: the first outside was one skin fitted to photos, which the owner took apart on 2026-12-30, and since then a car is built from parts, as in a factory ("The car is a puzzle" and "The inside" in modelling.md). Step 8 is done too, with body and hands. What is still open on this car says `node tools/car/checklist.mjs 2101 short`. Steps 9 to 11 have not been done: trust what is written there as a plan, correct it as you go, and delete this section when the 2101 is finished.

## Rules that hold throughout

- **Photos are for looking.** They never become textures, never enter `game/`, never enter git. Neither do recordings: sounds are made from measurements.
- **No badges, no maker's letters, no model names** on the car, in the menu or in file names people see. The car gets a nickname and a badge of its own. The badge is a parody, as in GTA: look at the real logo first, keep its manner and change what is seen in it. One without any likeness was turned down. Ours so far: Амбар (Barn) for Lada, `tools/car/brand.mjs`.
- **A car is made of parts that somebody could make**, each held by another, in one straight and symmetrical whole. The photos say which parts and where. See "The car is a puzzle" in modelling.md.
- **The person outranks the photos, the photos outrank the data sheet, the data sheet outranks your guess.** Write every guess down as one.
- **Everybody sees the same car.** Colour, dirt, toy, damage and people come from numbers that all players share, from the first version on.
- **Ask before you download a program or a large file**, with its name, source and size. Photos and recordings of the car they named are part of what they asked for.
- **Nothing they asked for gets lost.** They forget it and rely on you: every pick, note and later wish is a line in the car's checklist. [references/checklists.md](references/checklists.md).
- **Do not disturb a game in progress**, as in the skill `build-map`.

## The eleven steps

**Each ends with its checklist**: `node tools/car/checklist.mjs <id>`. Look at every line of the step in the game itself, write down what is open and why, and put the open ones into your report. The step is not finished before that. The points named below are the same for every car; the picks and wishes come on top. How: [references/checklists.md](references/checklists.md).

**1. Look for it.** Photos from every side, inside, below and close up, and recordings. [references/research.md](references/research.md).

Checklist: photos from every side, inside, below and close up; every photo and recording has author, link and licence, and none is in git; a recording of the engine was found and may be measured.

**2. Its numbers.** Size, weight, power, gears. Then three sets of numbers for the game, tried in the forecast: true to life, tuned so that it can race, and as quick as today's car. Same file.

Checklist: size, weight, power and gears have a source; three sets of numbers were driven in the forecast.

**3. Its sound.** Measure a recording, build voices from it. Same file.

Checklist: the voices come from a measured recording, not from a guess; idle was listened to alone and for long: nothing whistles or repeats.

**4. The wizard.** (Nobody to ask? See the end of wizard.md.) Fill in `car.json`, start the wizard, test it yourself, open it for the owner and stop there. What to ask and how: [references/wizard.md](references/wizard.md). Do not build before they have pressed "Send", unless they tell you to go on with your suggestions.

Checklist: the wizard was clicked through from start to end before the owner saw it; each wish in the owner's notes has a line of its own here. Then make the car's list: a line for each pick and each wish in the notes.

**5. The model.** Photos, list of parts, each part made and judged alone, assembly. One subagent does it from the chosen photos, as a program for Blender, and stops for your look after the list and its lines, after the metal, and at the end. Not you: you check, and whoever builds a thing is the last to see what is wrong with it. If you may not start one, build it yourself, and after each stage look at fresh pictures against the list in checking.md as if somebody else had sent them. Method: [references/modelling.md](references/modelling.md). Brief: [assets/brief.md](assets/brief.md); fill it in rather than writing a new one.

Checklist: every part is in puzzle.json: how it is made, what holds it, what it touches; every guess stands in parts.md as a guess; no maker's badge, letters or model name anywhere on the car; there is something under the floor.

**6. The check.** By hand for a whole car: `tools/test.sh` only builds its wheels, or it would take minutes. First the machine, then the photos, then the owner. At least three rounds. [references/checking.md](references/checking.md). Nothing goes on to step 7 while the machine still complains or a photo laid over the render shows another line.

Checklist: nothing floats and the lamps are flush; renders were laid over photos from every side; every lamp, handle and wheel was looked at from 30 cm.

**7. Into the game.** Steps 8 to 11 are cut from the one model and never modelled again: [references/versions.md](references/versions.md).

Checklist: its picked numbers are in the game, and the other cars drive as before; its picked sound is in the game, from the seat and from the street; it stands as picked; its lamps shine as picked, from the seat and for others; friends online see, hear and bump into the right car; races, chases and the rally can be won with it; the frame rate was measured against the other car; it was tried on a Mac; whatever was measured or used is in CREDITS.md.

**8. To sit in.** Cabin, dials, body and hands, toys.

Checklist: every needle, lamp and drum shows something true; every lever and pedal moves with what it does; the hands hold what they use, and leave when they are done; looking left, right, up and back shows no hole and nothing floating; frost, breath, drops and wipers fit the glass; every picked toy and drink can be chosen, and is remembered.

**9. For traffic.** Four stages of detail and people inside.

Checklist: simpler models for further away, without a jump; nobody sees an empty driver's seat.

**10. Parked.** Lighter still, under snow.

Checklist: snow lies on it as it would.

**11. Dirt, damage and lamps.** Differences between one car and the next.

Checklist: no two neighbours in a street look alike; all players see the same dirt, damage and lamps.

The owner judges the car in the game, by its overall feel, and leaves the steps to you (2026-12-30). So get it into the game early, even with parts missing: `tools/car/into_game.py`, then `tools/pictures.sh shots car/…` (docs/how-it-works.md, "Other cars"). It shows at once what a render hides, such as wheels whose clouded paints do not survive the export. After the steps 6, 8, 9, 10 and 11 send pictures as news, not as a question, and decide shape and details yourself from the photos.

## Hand over

Say in a few lines what is there, what was guessed, and what no photo showed. Collect their whole list before changing anything, and give each entry a line in the checklist. For each entry ask whether the checker could have seen it, and if so teach it first and watch it complain. Then write what this car taught into [references/retro.md](references/retro.md), and preferences into `memory/`.
