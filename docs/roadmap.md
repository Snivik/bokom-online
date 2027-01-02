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

On 2026-12-30 the owner found that the handbrake pulls "100%" at once, as only a hydraulic one does. It now pulls the harder the longer it is held, for the computer's drivers as well. The owner said to keep it as it is, with the full pull after 0.6 s.

On 2026-12-27 a rare crash was mended: the game could vanish while a map loaded or the radio changed station, when several threads were the first to run the same line (`memory/godot-threads.md`). Copies given out before that still have it.

**Real cars** (asked for on 2026-12-30, `memory/real-cars.md`): a repeatable way from a car's name to a detailed car that can be driven, met in traffic and found under snow. The skill is `.claude/skills/build-car`, the first car the Lada 2101 (`docs/cars/2101/`):
- [x] 1 to 3. Photos, numbers and sound are found
- [x] 4. The owner's picks in the wizard (`node tools/car/wizard.mjs`), sent on 2026-12-30
- [ ] 5 and 6. The full model and its check. **The outside is whole since 2026-12-30** (`tools/car/models/2101/car.py`, measures in `docs/cars/2101/parts.md`): a red 21011 on bare steel wheels and rally tyres, and the checker finds nothing wrong with it. The rear wing ends in a small fin with the lamp in it, which is ours; the owner drew it and likes it very much. Our own brand Амбар (Barn) replaces Lada, with its lettering in `tools/car/blender/brand.py`, an öre coin in `coin.py`, the logo in `docs/brand/` and the grille badge in `tools/car/blender/badge.py`. **It drives in the game: Лёха, one of the street racers, has it** (kind `ore` in `CarKit`). They found the first body sloppy up close, so **it was built again from parts, as in a factory** ("Round two" in `docs/cars/2101/brief.md`, `car.py` with `puzzle.json`). That body is in the game since 2026-12-31, with old paint and number plates. **The inside was built the same way in the night to 2026-12-31** ("The inside" in `docs/cars/2101/parts.md`). It has an underside, and its weight, gears and engine are its own ("friends have been under the bonnet"), since the same day. Left: tyres tuned with the owner
- [x] A checklist for every pick and wish (`docs/cars/2101/checklist.json`), asked for by the owner on 2026-12-31 so that none gets lost
- [x] A racing version with dents and rust, after the owner's own car (`docs/cars/2101/racing.md`). One can drive it since 2026-12-31: Pause > Car > Öre №9. The owner has not judged it yet
- [x] Number 9 with fir branches on its roof (`docs/cars/2101/fir.md`), asked for and built on 2027-01-01. The owner has not judged it in the game yet
- [x] Livelier electricity and a dancing speedometer needle in every Öre (`game/car/quirks.gd`), asked for and built on 2027-01-01. How strong it should be is for the owner to say
- [x] The estate Амбар Tvåa (`docs/cars/2102/`), asked for on 2027-01-01 as a run of the skill without the owner: Menu > Car. Barn doors, pylon lamps, a grille like a roof ([0008](decisions/0008-the-face-of-ambar.md)). Not judged in the game yet
- [x] The same grille on every Öre, built on 2027-01-01. Pointed fins and upright corner lamps were built too, and the owner took both back when they saw them
- [x] Three versions of the estate ([versions](cars/2102/versions.md)): number 2, light blue with a cage, a bashed corner and one headlamp; one with the fir on its rack; one with home-made diodes for tail lamps. Not judged by the owner yet
- [ ] 8. The version to sit in. **One can drive it since 2026-12-31**: it is the car one starts in, and Pause > Car changes it. Friends see which car it is. Done: painted dials, odometer that flips, levers that move, six toys, duck, dog and a clock that shows the real time, change or a drink in the cup holder. Since the same day also: body and hands that hold what they use, the hand on the seat when one looks back, lamps that follow the electricity, a gear lever that rattles, and the engine from the recording they picked. And: friends see your toy, a finger at the wiper stalk, a disc that throws the street lamps about, coffee that fogs cold glass, an aerial that swings. Left: inner door parts, which wait until doors open (see the checklist). The owner has not driven it yet
- [ ] 9 and 10. The versions for traffic, with people inside, and for parking, under snow. Somebody sits in every Öre one meets since 2026-12-31, always alone
- [ ] 11. Dirt that grows, odd panels, dead and blinding lamps

**One world** (asked for on 2026-12-31, answered and built in the night to 2027-01-01, `docs/free-roam.md`). The owner drove it the same morning, alone: "Works amazing". It is version 0.0.1 (`CHANGELOG.md`):
- [x] One server with all maps, 16 people, and the same code when one plays alone
- [x] **Only free roam** (asked for on 2027-01-01 in the afternoon, [decision 0006](decisions/0006-free-roam-is-the-game.md)): no modes in the menu, rally, drift and errand at the roadside for everybody, the car changed on the spot. Tested with scripted drivers; the owner has not seen it yet, and it needs a new server and new packages
- [x] Lads at the roadside who gather races: ten places, honk to join, the leader starts, computer drivers fill up
- [x] The world map, with the flight up and down and the next map loading behind it
- [x] Highways out of every map that lead up to it
- [x] More traffic, also during races
- [x] Chases in which one has to shake the other off after passing
- [x] Bots that race like people and cope with traffic, and 40% more cars on highways (asked for on 2027-01-01, `memory/race-bots.md`, [decision 0007](decisions/0007-bots-fight.md)): measured on all ten routes with scripted drivers; the owner drives it in 0.1.0 on their Mac since the same evening, and has not said anything yet. The second round is in 0.2.0
- [x] The rented server and packages for friends, on the owner's yes, as 0.0.2 (2027-01-01): Frankfurt runs it with room for 16, and there are zips for Windows and for Macs with Apple silicon. The owner hands them out
- [x] 0.1.0 (2027-01-01): free roam only, bots that fight, the fir branches and the livelier dials put together and pushed on the owner's yes, for them to drive alone on their Mac
- [x] 0.2.0 (2027-01-01): the estate Амбар Tvåa in four versions, the new grille, and the second round for the bots put together and pushed on the owner's yes
- [x] **Snow ploughs of our own** (asked for on 2027-01-01, `memory/snow-ploughs.md`, [decision 0010](decisions/0010-trucks-of-gorsugrob.md)): an orange domestic truck of the city service Горсугроб with blade, brush and spreader that move, and on the same chassis a skip lorry, and the «камазы» asked for the same evening: tipper, flatbed with a tent, concrete mixer. In the game since 0.3.0; right behind a full pack of five the graphics card needs 13.0 ms for a picture against 12.3 in `main`, and 60 a second hold; should a weaker card need it, first light the street from two trucks instead of three, then drop the cloud behind the brush (numbers in the decision); the owner has seen pictures only
- [x] 0.3.0 put together (2027-01-02): street cars, bus, ploughs and heavy trucks, motorcades and light lorries of our own on one branch, protocol 6. Not pushed yet
- [ ] The rented server and packages for friends with 0.3.0 (protocol 6), both at the same time. Waits for the owner's yes; until then Frankfurt stays on 0.0.2
- [ ] Tried by people, over the internet, on a Mac and on a Steam Deck

**Traffic on the 1905 map, known and left as it is (2027-01-02):** with some dice more cars touch or turn too sharply than the test allows. Without highways dice 7 and 10 have 4 and 3 knocks (2 are allowed). With highways 3 dice of 16 have more than 40 steps that are too tight, and it was 3 of 16 in 0.2.0 too; one of them is now dice 5, which the test uses, so `highways-cats` is red. Most of them are in the bend at (-408, 1304), and some are a plough that settles its heading as it stops.

**Next:** people on the new server, and somebody who starts the package on a real Mac and a real Windows computer: neither was possible here. They have said nothing about the chases or the traffic in particular. After that the family races (wished for on 2026-12-25).

**Motorcades that guard** (asked for on 2027-01-01, `memory/motorcades.md`, [decision 0011](decisions/0011-motorcades-guard.md)):
- [x] They guard one car, warn, block, squeeze and ram, and can be beaten; on the server, for everybody
- [x] Cars of our own in place of the shapes made by code
- [x] Siren, whoops and quacking horn made by code after measurements
- [x] The same cars without anything of the police, driving and parked among the ordinary ones
- [x] Full test run, and the contest counted again with the new cars (`MERCY` in `motorcade.gd` is the difficulty)
- [x] Frame rate against the street cars without motorcades, on a quiet machine: the same (tables in the decision)
- [x] Frame rate against main in the same car: level on cats and Rublyovka, 3% faster on the estate (measured by the session of the street cars, without the motorcades' work)
- [x] The same with a whole motorcade right ahead, lights and sirens on: about 2 ms of the graphics card, 60 pictures a second while it blocks
- [ ] Judged by the owner. Needs a new server and new packages at the same time

**Films** (asked for on 2026-12-31): short upright films from a list of shots, made with one command (`docs/films/README.md`). The first, 50 seconds with a pack of Öres, was finished the same day. The owner found it a parade rather than a race, so a second take followed (`docs/films/street_race.md`: their notes, ticked off), and after that a story cut to music, one evening of the racer in number 9 (`docs/films/one_evening.md`). They found its cuts chopped and brought a song of their own, so its second version is cut to the beat of that song, with ways from one shot into the next; made on 2026-12-31 and approved the same evening («Супер»). Nobody has said yet who may use the song, so it is not published. The owner decides whether it is published, and wants new ones now and then.

**Later: the cabin by hand** (asked for on 2026-12-31, `docs/cabin-by-hand.md`): every car gets features of its own, keys stay only for driving, and the rest is done with the cursor: stereo, toy, heater, choke, drink, a rag against mist, an open window.

**New maps** are made with the skill `.claude/skills/build-map`: the user draws a route, the agent walks it in street view, catalogues what is missing, has it built, and checks the result. The first one made for the owner with it is "Рублёвка" (`docs/maps/rublevka/`): 20 km of real hills, forest and villages, built and first driven by them on 2026-12-25. To play it online the server and everybody's copy of the game need the new version.

**No borrowed cars** (asked for on 2027-01-01, `memory/street-cars.md`, [decision 0009](decisions/0009-no-borrowed-cars.md)):
- [x] A saloon, a crossover and a minivan of our own, driving and parked, with taxi and delivery van made from them (`docs/cars/street/design.md`)
- [x] The five downloaded models are gone, and players, bots and the racers of the town drive our own
- [x] Light lorries with invented firms, a tow truck with our cars on it, a road patrol at the roadside, a каблучок and a Chinese-style taxi (`docs/cars/saiga/design.md`)
- [x] Bus, snow ploughs with the lorries, and the motorcade, joined in 0.3.0
- [ ] Special cars for races, to mix with the generic ones. The owner wants them later
- [ ] Judged by the owner

**Known weakness, found on 2027-01-01, not fixed:** online, hits between two of the light cars are felt unevenly. The one who is hit gets up to 1.6 times what the other loses, and now and then more on a slow line (140 ms). It was so in 0.2.0 already. The `hits` part of `net_test.gd` still measures with the weight of the first car (1420 kg), for which `Friend.hit_me` was tuned.

**Turns that cut a corner, found on 2027-01-02, not fixed:** at three junctions eight turns of the traffic leave the road: cats (-743, 148) by 1.4 m and (-136, 700) by up to 4.9 m, Rublyovka (-1223, -1647) by up to 3.3 m. `TownPlan._joined` draws each turn as one single curve, and at a big junction with arms at a slant no single curve stays on the road. Looking more closely at the curves it has does not help; it needs a way through the junction in two pieces.

**Known weaknesses of the traffic, found on 2027-01-02, not fixed:** the usual traffic test passes, other random numbers do not (`traffic_test.gd -- <map> dice=7`). `main` has them too, so the new cars did not bring them. The checks allow no more than two knocks in five minutes.

| | `main` | with the street cars | with the lorries as well |
|---|---|---|---|
| Rublyovka, dice 7: steps of turning that are too tight | 163 | 193 | 130 |
| Rublyovka, dice 8 | 277 | 222 | 113 |
| cats, dice 6: knocks in 5 minutes | 6 | 8 | 8 |

**To run again once the branches are joined:** the races to Ilyinskoe on Rublyovka. With the long lorries in the traffic a bot had 24 knocks an hour there, without them 6 (three races each, dice 2, 3 and 4; 3 knocks with ploughs against none; it stood for 5 s against 3 s). That is about 1.5 knocks for each car in a race, so it may be chance: on the other two routes there was no such difference, and the same race twice gave 27 s of standing and then 9 s. `tools/field.py --dice 2,3,4 --how average --only rublevka/ilyinskoe`

**Traffic doesn't see standing things** (found on 2027-01-02, not fixed): ordinary traffic looks at other cars and players only, so it would drive into whatever stands in a lane. Race bots do get round such things. Until this is mended the road patrol and the car it covers stay beside the lane (`game/town/road_help.gd`); afterwards they may close the right-hand one.

**Traffic that meets beyond the junction** (found on 2027-01-02, tried, not taken in; **to be tried first once the branches of that night are joined**, and measured again there, as the new bus and its mended waiting order change the numbers):

- The fault: two turns are compared only up to 16 m past a junction (`Crossings._way`), and others count as in the way only within 1.95 m, the width of two small cars (`Traffic._room`). Where a road splits off slowly, cats (-272, -833) on Begovaya, two cars are let go together and touch 45 m further on.
- The fix that was tried: the real widths of both vehicles, and two turns compared for as long as either car still turns.
- The numbers: crashes at that place went from 21 to 0 in 90 starts of five minutes. Over all of cats the gain is likely, not proven: 139 to 110 knocks on 60 starts that it was not tuned on. Traffic stayed as quick.
- What is wrong with it: at the fixed start of the traffic test two buses come together at (-570, -417), where the tail of one that turns cuts past the waiting line of the other, both end up off the road and the test fails. `Crossings._look_at_lane` knows nothing of tails. Drawing that line further back made the test pass, but over 60 starts the gain in knocks was gone.
- The test misses hits below 7 m/s on vehicles over 5 t (`Traffic.Car.struck` leaves them in their lane), so what buses touch is counted too low.

**For milestone 4:** the owner wants a police car. It has to be one of our own, perhaps an Öre in white and blue.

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
- [x] Starting the game alone launches a local server and joins it (2027-01-01, inside the game itself)
- [ ] A second computer can join by address (works between programs on one Mac, not tried between two computers)
- [x] Other cars look smooth at 100 ms of simulated delay (2026-12-25, 8 pretend players at 128 ms: at most 8 cm uneven)
- [ ] Hitting another car feels fair on both screens (both feel it and agree on the result; people have not judged it)
- [ ] Falling snow, fog, lamps and headlights set the mood
- [ ] It runs on macOS and Linux

**The city bus with children who wave** (asked for on 2027-01-01, `docs/cars/bus/design.md`):
- [x] The bus itself after Moscow's electric ones, in two parody liveries that the owner chose, mixed in the traffic of the cats map
- [x] Passengers who notice racers, turn, press to the glass and wave, also at the rear window. The owner has not judged them yet
- [x] Stops, bus lanes, doors and indicators, the same for everybody in a game with others; buses on all three maps; a parked version
- [x] What they cost in frame rate: nothing that can be measured against the version before (2027-01-02, `docs/cars/bus/design.md`)
- [ ] Knocks on the 1905 map with a bus right beside the car that is hit. Five minutes each with dice 5 to 12, after the rules for going round buses: 2, 1, 1, 0, 0, 1, 6, 4, so 15 (18 and 16 before), where 2 an evening are allowed. In five of the ten with dice 11 and 12 a bus is beside it, mostly at junctions: around (-737, 601), (-571, -417), (-516, -385), (849, -318), (776, -378). Three others with dice 11 are near a truck of the ploughs. How many there would be without buses is not known: compare after the branches are joined, with and without buses, dice 5 to 12 (2027-01-02)
- [ ] In the same runs a car turns more sharply than a car can: 3.9 degrees in one step with dice 7, 12.6 with dice 11, where 3 are allowed. Not looked into (2027-01-02)
- [ ] `racers_test.gd -- chases ore9 average` fails on this branch: 6 of 15 won, 5 allowed. Over 45 chases it is 11 with buses and 10 without, so within chance. The limit stays; limits are decided for all cars after the branches are joined, with more starts each (2027-01-02)
- [ ] Cars that merge between two junctions very close to each other sometimes touch, mostly ordinary cars, around (-615, -438), (733, -313) and (-290, -817) on the 1905 map. Eight evenings of five minutes with dice 5 to 12: 18 knocks with the mended junction rules, 16 before, so within chance (2027-01-02)

**The website, bokom.online** (asked for on 2027-01-02, `docs/website.md`): one page with the three downloads, the server, GitHub and a word built of blocks of flats.
- [x] Page in Russian and English, the word, the workflow for GitHub Pages
- [x] The film behind it ([shot list](films/site.md)), not judged by the owner yet
- [ ] Seen by the owner, and published on their yes
