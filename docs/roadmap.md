# Roadmap

Each milestone is playable and answers one risky question. Everything from milestone 1 on works in multiplayer.

| | Milestone | What you can do | The question it answers |
|---|---|---|---|
| 0 | **Night drive** | Sit in the car and ride down one snowy street at night | Is the atmosphere good enough to build a game on? |
| 1 | **Snowy car park** | Two players on two computers drift and bump into each other at night | Does it feel like Bokom, and do collisions work online? |
| 2 | **One real district** | Free roam streets like real Moscow ones (an invented town of about 3 km2 is there; real map data is still open) | Does it look like Moscow and run well on a Steam Deck? |
| 3 | **Consequences** | Damage that changes handling, garages for repairs, snow that ruts | Is it still fun when crashing matters? |
| 4 | **Living city** | Traffic, buses and trams, police chases, street races | Is there always something to do? |
| 5 | **Suburbs** | Dacha roads and garage rows, up to about 8 x 8 km | Does the world hold up at full size? |

**Now:** milestone 0 is approved. After driving it, the owner asked for real car models, a darker street, no shaking or hiss, readable warning lights, slush, blinding headlights and a windscreen that freezes and fogs. After driving that too, they asked for a heater that needs constant switching, random splashes and wiper speeds. All are built, and the owner called the mechanics great (2026-12-24).

On 2026-12-25 the owner asked for a larger free-roam map and events to start from a menu, including a race against computer drivers. Parts of milestones 2, 4 and 5 therefore came early: an invented town with about 20 km of road, traffic that turns at junctions, a night race, a rally stage and a drift contest. See [decision 0003](decisions/0003-town-from-code.md). The cars, traffic and events run without a window, ready for a server.

**The mechanics round** (asked for on 2026-12-26, `memory/mechanics-round.md`) is being built in the order 1, 2, 3, 5, 6, 4:
- [x] 1. Controls: every key and gamepad button can be changed in the settings, and the heater goes up (U) and down (H)
- [x] 2. Music and volumes: internet radio on a stereo you can see, own files, and a slider for each kind of sound. Nine songs come with the game for when there is no internet
- [x] 3. Living surfaces and ploughs: asphalt, loose snow, packed tracks and ice that change as people drive, and packs of ploughs that keep the main roads clean
- [x] 5. Snowbanks that hold you: a nose gets stuck and has to be rocked out, a tail is pushed back and helped
- [x] 6. Handbrake, engine and speed: revs that live on the handbrake, just under 150 km/h, brakes one can trust, and corners one slides through (measured with a scripted driver; the owner has not driven it yet)
- [x] 4. Racers in free roam: five locals with names who race about, take up a chase when you honk, and honk with respect when passed (measured with scripted drivers; the owner has not driven it yet)
- [x] 7. Flicker and stutter: brake and hazard lamps of the traffic flashed the whole picture, and 70 pictures a second did not fit a screen of 120. Lamps now behave like lamps, the game holds an even 60, and L records what happened when something is still seen (measured on the owner's Mac; the owner has not driven it yet)

After their first drive with all this (2026-12-27) the owner asked for much worse snow behind opponents that also slows you down, so that you have to pass in another lane: "The idea is to make racing harder". Built the same day; they have not driven it yet.

On 2026-12-27 a rare crash was mended: the game could vanish while a map loaded or the radio changed station, when several threads were the first to run the same line (`memory/godot-threads.md`). Copies given out before that still have it.

**Next:** friends try the server in Frankfurt (`docs/multiplayer.md`), then races together: the owner wants to race with family (2026-12-25), and online there is only free roam so far.

**New maps** are made with the skill `.claude/skills/build-map`: the user draws a route, the agent walks it in street view, catalogues what is missing, has it built, and checks the result. The first one made for the owner with it is "Рублёвка" (`docs/maps/rublevka/`): 20 km of real hills, forest and villages, built and first driven by them on 2026-12-25. To play it online the server and everybody's copy of the game need the new version.

**For milestone 4:** the owner wants a police car. Its model is not here yet. A VAZ-2105 in white and blue would also be true to life.

## Milestone 0 is done when
One street, one detailed cabin, a slow and a fast pass, no gameplay. The only milestone exempt from the multiplayer rule.
- [x] Each lamp sweeps light and moving shadows across the dashboard
- [x] Lamps visibly glide over the dashboard and flare in the windscreen, which also mirrors the dashboard
- [x] Snow lights up in lamp cones and headlight beams
- [ ] Icy asphalt stretches lights into streaks (headlights do, street lamps barely)
- [ ] No ghost trails, flicker or shimmer at speed (the owner did see flicker and stutter, on 2026-12-26. The causes that were found are mended, see 7 above; they have to say whether it is gone)
- [x] Frame rate measured: 83 fps fullscreen on an M5 Pro, drawn at 57% and upscaled. Slowest 1% is 80 fps (2026-12-24, with the car models). Since 2026-12-26 it holds an even 60 on a 120 Hz screen instead of as many as it can
- [x] **The owner looks at it and wants to keep driving** (2026-12-24: "Looks great, atmosphere wise I'd love to drive it a bit")

## Milestone 1 is done when
- [x] Bokom's driving model runs in the engine and matches the reference test
- [ ] The car handles bumps, ramps and snowbanks, not only flat ground (snowbanks done, the ground is still flat)
- [ ] Starting the game alone launches a local server and joins it
- [ ] A second computer can join by address (works between programs on one Mac, not tried between two computers)
- [x] Other cars look smooth at 100 ms of simulated delay (2026-12-25, 8 pretend players at 128 ms: at most 8 cm uneven)
- [ ] Hitting another car feels fair on both screens (both feel it and agree on the result; people have not judged it)
- [ ] Falling snow, fog, lamps and headlights set the mood
- [ ] It runs on macOS and Linux
