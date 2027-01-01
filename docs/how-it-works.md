# How the game works

## The town
- `game/town/town_plan.gd` turns a map's files ([map-format.md](map-format.md)) into numbers: roads, open ground, junctions, lanes and puddles. After changing a map run `tools/map/check.sh <id>`. Nothing in it is random between runs, so every computer builds the same town.
- The plan bakes a picture of 2048 x 2048 m, one pixel per metre, holding the distance to the nearest road edge: negative on the road, positive in the snow. Physics, traffic, rivals and the ground shader all read it. A snowbank is simply a place where that distance passes zero.
- `town.gd` draws the ground as tiles that are finer near the car. `scenery.gd` puts up everything else and keeps things from overlapping. It all builds in about a second.
- `plan.route(stops, closed, shut)` makes one line through junctions by the shortest way. `shut` names roads it must not use. Without that, making a road longer can quietly send a route another way.

## Driving
- `game/car/car_model.gd` is how a car drives: tyres, engine, clutch, gears and brakes. It grew out of Bokom's model ([where and why it went its own way](reference-bokom.md)) and knows nothing about the game. Its yaw is positive to the right, the opposite of Godot's. The grip and the slides of each surface are in `town/surfaces.gd`.
- **How it should feel** (the owner, 2026-12-26): like a rally, still a race game, no ice rink. One slides *through* corners, on keys. So: lift, brake or pull the handbrake and turn in, and the tail comes round; on the gas the slide holds and pulls the car round the bend; with the wheel straight it is over within a second. Wide slides belong to packed snow, short ones to asphalt.
- **The engine** is a tuned VAZ: strong low down, out of breath early. 100 km/h in 8 to 9 s, still pulling at 130, just under 150 at the end of a very long road. The gearbox takes whichever gear pulls best.
- **The clutch** (`_drive`): on the handbrake and while the gear changes the engine turns freely and its revs follow the gas, up to a limiter that stutters. When the clutch comes back whatever the engine has more of kicks the rear wheels.
- **Each car has numbers of its own**, `drive` in `CarKit.KINDS`: weight, axles, gears, torque, revs. What is missing there is as in the 2105. `slower` tells the computer's drivers that a car needs a little more time. The Öre is "friends have been under the bonnet": 106 hp in 1030 kg.
- **A lighter car sinks in less and is held less** (`weighs`, weight against the 2105 to the power of 1.2). The forces of the snow were set for the heavy car; with the same ones a light car could not get out of a bank at all.
- **The handbrake** (`lever`) is a hand on a cable, not a hydraulic one: it pulls the harder the longer it is held, all the way after `PULLING` (0.6 s), and drops when let go. So a tap only drags the tail, and the rear wheels lock after half a second or so: sooner on ice and at low speed, later on asphalt. How far sideways the car may go on it grows with the lever too. The clutch is out from the first moment. Computer drivers hold it for `Rival.FLICK`, which has to follow if `PULLING` changes. `feel.gd -- handbrake` prints what each length of pull does.
- "Is it sliding?" is judged at the rear axle (`tail`), not in the middle of the car. In a tight circle the middle points where it goes while the tail slides, and the assists that hold a doughnut would stay off.
- **To tune:** `tests/feel.gd` prints times, braking, circles and slides on each surface, and sends a scripted human round three real corners and whole laps, on keys or with a stick. `tests/keen_driver.gd` is that human: flat out, a bit late on everything, and with a handbrake. It is not the computer's driver. Leave it as it is while comparing two versions of the car. `tests/car_model_test.gd` holds the results.
- `town/sim.gd` moves everything 120 times a second whatever the frame rate, and the picture is drawn between two ticks. It needs no window, so a server can run it.
- `town/free_car.gd` is a car with real handling: yours, a rival's or a friend's. It adds key smoothing, snowbanks and slush. `town/traffic.gd` holds simpler cars that follow lanes and give way at junctions. Their front axle keeps to the lane and the rear one trails behind, so they turn like cars. They appear and leave only where nobody sees it: behind houses (`town/cover.gd`), far behind you, or beyond the haze. Turns between lanes come from `TownPlan.onward()`, which leaves out hairpins and dead ends. `town/bump.gd` handles contact between any two of them.
- `town/rival.gd` drives a FreeCar with the same controls as you. It pulls a line tight through the route, works out how fast each bend can be taken, flicks the car into tight ones with the handbrake, goes round slower cars, keeps two metres off the snowbanks, and rocks itself out of them. It waits behind a jam for some twenty seconds, then it is set down again where there is room. It never cheats with extra grip.
- Any car that hits a puddle throws slush. Slush that reaches your car covers the glass, and some of it freezes on.
- Snowbanks stop cars before lamp posts and parked cars, so those have no collision of their own yet.

## Snowbanks
The owner's rule: nose first you are stuck, dragging along sucks the front in, and only a tail that swings into the snow is helped.
- **`game/town/snowbank.gd` holds all the numbers and all the forces**, one `Snowbank` for each `FreeCar`. It measures how deep each of the four corners is (`TownPlan.edge`), and pushes through `CarModel.push`, so the model itself does not know about snow.
- **A front corner** (`_plough`) pushes the snow aside for good, so nothing springs back. It drags, and is pulled further in as long as the nose points into the bank. On the gas the rear wheels lose up to half of their grip (`SPINS`), so the tail comes round and the nose goes in. Off the gas the pull is a seventh and the drag a good half: whoever lifts off and steers out within about half a second gets away with half of the speed at best, whoever stays on the gas is stuck after one and a half to three.
- **A rear corner** (`_push_back`) springs back like a cushion. The further the nose points away from the bank, the more of the push turns the car straight.
- **Held** (`_hold`): a nose deeper than half a metre in a car that has stopped. It can only roll in the `room` its wheels have made. Every run against the end of that adds some, so rocking works. Wheels on full gas spin, polish the ground and dig in; a light foot grips. Holding reverse alone works too, more slowly. A good knock from another car sets it free.
- Below 5 m/s the snow drags less and less (`ROLLS`). Without that a car on ice could stand in the snow on full gas without being held, and nobody would have told its driver.
- **A strip of snow between two roads** holds nobody (`is_strip`, `_gives`, since 2027-01-01): below 1.5 m/s it gives way slowly to wheels that pull. Before that a car could stand across it on full gas for ever, a player's too. Where the other road lies lower, as beside the ramps of the 1905 map, one gets down that way but not up.
- Under roofs there is only a kerb, and low banks (`RoadKind.bank`) hold less.
- `R` costs `FreeCar.DUG_OUT` seconds everywhere: the car stands on the road where it left it until somebody has dug it out. That is a bit worse than rocking out well.
- **What one sees:** `Snowbank.look()` works out nose, tail, blows and lean from where a car is, also for friends' cars, so nothing about it goes over the network. `_snowbanks()` in `night_drive.gd` makes snow, sound and shaking of that. Snow thrown on the road is real (`Snow.spill`), and lies there for everybody.
- **Hollows** in the banks (`town/dents.gd`) are worked out on each computer from the cars it sees. The ground shader lowers the bank there and shows pressed snow; as long as a car is in one it heaps the snow up around it instead. It knows the 16 nearest; 300 are kept, and a film starts without any. Cars do not feel them.
- `snowbank_test.gd` holds the rules above. Anybody who changes grip, engine or weight should run it: its times depend on how hard the wheels can pull.

## The snow on the roads
- **`game/town/surfaces.gd` is the table to tune.** For asphalt, loose snow, packed snow and ice it says how well tyres hold, how the car steers, what drags, how much snow flies and how it sounds; below that, how firmly tracks guide a wheel and how hard they kick it.
- `town/snow.gd` holds what lies where: loose, packed and ice, a byte each, in 64 cells across every road and a row every 2 m. It has no picture, so the server runs it too. Rows where nothing has happened share a line that `snow_usual.gd` works out: what the usual traffic and ploughs have made of such a road. Only rows that somebody touched have cells of their own: at most 8 MB for a whole map, and 0.5 µs a tick.
- Wheels press loose snow into packed tracks (`press`), and throw some to either side. Where roads cross, tracks turn into ice. Within 170 m of a player snow falls and the usual traffic presses it, a step every 6 seconds of the shared clock; elsewhere a row drifts back to what is usual. Patches of ice lie in the same places every time. Nothing lies in tunnels or under bridges.
- `town/tread.gd` reads the ground under each wheel and leaves its tracks. `Tread.carry()` hands the car what its tyres stand on.
- `Snow.reset()` lays everything as it was in the beginning. Only films start with it now.
- **Where two roads cross, the wider one owns the ground** (`goes_over`).
- To draw it, `town/snow_view.gd` puts the cells into textures, only those that changed, and looks at them from above with two small cameras: one sharp picture of 256 m around the car and one of 900 m. The ground shader reads those (`living_snow.gdshaderinc`), which costs no measurable time.

## Snow ploughs
- `town/ploughs.gd` extends `Convoy`, so packs come, go and travel over the network like motorcades. Each truck drives one lane further right and 17.5 m behind the one before it, and hands its snow on; the last one pushes it over the kerb. A pack has as many trucks out as there are lanes, up to what the map allows.
- Which roads are kept clean, and how often, is in the map's `snow` ([map-format.md](map-format.md)).
- The gap between two trucks fits a car that drives 15 to 35 km/h faster than they do. `plough_test.gd -- cats gaps` drives through it.
- On a road with one lane each way two packs would never get past each other, so there is one at a time within 1.5 km.
- Looking for a place to appear takes a while, so a pack tries one player at a time. Twice a second for everybody was a hitch of 13 ms.
- `--shots=pack/900/1/14/2` takes a picture from 14 m behind truck 1.

## Controls and settings
- `game/menu/actions.gd` is the one table of everything the player can do, with its usual keys and gamepad inputs. Nothing else in the game names a key. It puts them into Godot's own `InputMap`, so the rest asks `Input.is_action_pressed("washer")` or, for things that happen once, gets a line in `_do()` in `night_drive.gd`.
- **A new action is one line in `LIST`.** The settings page, the page of all controls (T) and the file with the player's keys follow from it. Words before a colon are shared, so "Heater: warmer" and "Heater: cooler" stand on one line of the T page. For words on the screen use `Actions.called("map")` or `Actions.hint([...])`: they name the player's own key, or the button if a gamepad was used last. `controls_test.gd` fails if two actions start on the same key.
- Keys count by their place on the keyboard, so they work with a Russian layout. `key_names.gd` says what is printed there.
- Two actions never share a key. In the settings they change places, and an action's last key is not given away. Esc and Start always open the menu and cannot be moved.
- The player's changes are in `user://controls.cfg`, only what differs from the usual. If a later version wants a key the player uses for something else, the player keeps it and the new action gets any free one. Tests and pictures always use the usual keys (`_somebody_plays()`).
- In menus the keys are fixed: arrows, Enter and Esc, or D-pad, A and B. Godot gives its menu actions no gamepad button of their own, so `actions.gd` adds A and B.
- A page of the settings extends `SettingsPage` (`game/menu/settings_page.gd`), fills `list` in `fill()`, and is named in `sheets` in `game_menu.gd`. It then has its button, heading, scrolling and Back. `weave()` tells the arrow keys and the gamepad the way through its controls.

## Sound
- `game/music/volumes.gd` is the one table of kinds of sound. Each kind has its own audio bus, made in code. A player joins one with `player.bus = Volumes.bus("others")`; without that it only listens to "Everything". A new kind is one line in `LIST`, and Settings > Sound shows it.
- The last number of each line is the standard level. They came from measurements, because a player could not hear the old music at all: it was at -38 LUFS (the loudness broadcasters use) and everything else at -16 when driving 120 km/h. Now the music is at -14 and the rest at -23.5 at 120 km/h, -26 at 60 and -32 standing. `music_test.gd -- stereo` fails if the music sinks into the noise again. `tests/loudness.gd` is the meter.
- The effects are all worked out by code in `night_drive/sound.gd`, the horns in `horns.gd`. `engine_sound.gd` gives the three nearest rivals and friends their engines, with the same recording; for friends one byte of the network message says how fast the engine turns and whether it pulls.
- **An engine of a car of ours comes from its recording.** `tools/car/voice.mjs` measures one and builds loops at a few speeds from the numbers, with and without gas (`game/car/models/<kind>/sound/`). `engine_voice.gd` fades between them. Nothing of the recording itself is in the game.
- **A slide is one long sound** (`_scrub` in `sound.gd`): four seconds of broad, dull rushing without a beat in it. It swells fast and dies slowly (`follow`), and its pitch goes with the speed. Ruts under a sliding car feed the rustle of snow (`ploughs`) and play no knocks: one every quarter of a second sounded like shots. `engine_sound.gd` plays the same for others who slide, at their rear wheels.
- **You hear others hit the snow** (`CabinSound.bank_of`), from where it happens, and see their hazard lights as long as they are stuck (`Rival.HAZARDS`).

## The stereo
- `game/music/stereo.gd` plays internet radio, music that comes with the game (`game/music/tracks/`), or the player's own files (`user://music`, MP3, Ogg or WAV). If no station answers it plays files, the player's own before those of the game, tries the radio again every 40 seconds and goes back to it. With no file either there is `last_tune.gd`, 16 seconds worked out by code.
- It hangs on the root of the tree, so the music goes on while another map is loaded. Only `_somebody_plays()` starts it: no test, picture, bench or server makes music. `--music` starts it anyway, for benches; add `--audio-driver Dummy` before the `--` to keep them silent.
- **Stations** are in `game/music/stations.json`. They must send MP3, because Godot cannot play AAC. A player's own `stations.json` in their music folder is added to the dial.
- **Tracks** play if they are named in `game/music/tracks/tracks.json` and the file lies beside it. The list also holds the licences. Whatever is added goes into `CREDITS.md` too.
- `even_level.gd` makes everything equally loud, since stations are up to 12 dB apart. It also gives the bars of the display.
- The display is `night_drive/stereo_face.gd`, in a unit under the dashboard (`_mount_stereo()` in `cabin.gd`). The model's own radio is too low to be seen while driving.
- Nothing about the music goes over the game's network. The stations see the player's internet address, as with any radio on the internet.

## The radio
`game/radio/` knows nothing about the game, so it could be given to other Godot projects. Godot has no way to play a stream from the internet.
- `web_radio.gd` is the node to use. Each station has a thread (`radio_line.gd`) that fetches, decodes and feeds the sound card, so a slow picture or a loading map does not stop the music.
- `mp3_pieces.gd` joins the pieces. Every MP3 frame leans on those before it, so each piece is decoded together with a few that were heard already, and their sound is thrown away. The result is the same as decoding the whole file, sample for sample.
- When the line breaks it plays the 1.5 to 60 seconds it has, fades out, calls again after 0.3 to 15 seconds and fades in. After a break it waits for more music before it starts.
- `http_stream.gd` is an HTTP client of its own, because Godot's reads headers without a limit. All that comes in is limited: 16 kB of headers, 5 redirects, 7 seconds for each step. A station outside may not send the game to an address in the home network.
- `old_text.gd` reads titles in UTF-8 and in Windows-1251, which many Russian stations still use.
- `tests/bad_station.gd` is a radio station that does everything wrong, and `tests/small_mp3.gd` makes MP3 out of nothing for it.

## What one can begin
There are no modes. Everything to play is a gathering in free roam with a `kind`, see "Gatherings and races" and [decision 0006](decisions/0006-free-roam-is-the-game.md).
- On the player's side each kind is a script in `game/events/` or `race_run.gd` that extends `TownEvent`: countdown by the server's clock, called bends, arrow boards, flares. `TownEvent.from()` picks the script. A new kind needs a line there, in `Meet.stand` (where the cars are put), in `Trial` if it counts something new, in `MeetsView.what` (its words) and in `TownMap.paint_meets` (its sign).
- Progress counts only near the route, so cutting across town gains nothing.
- **Who judges:** a race is judged by the server. For the others each game says how it went (`done` with milliseconds or points), and the server takes it as far as its clock allows, adds the locals and sends the table (`races/trial.gd`).
- In the drift contest a slide counts more the longer it lasts, up to ×3, and half a step more each time the car is thrown over to the other side without straightening, so eights beat endless circles. A scripted slider makes 2000 to 7000 points when it is clumsy and 46000 at best.
- The rally times to beat come from `par` in `meets.json`, the time of a computer driver at the limit. If the route or the grip changes, `tests/drive_test.gd` fails and prints the new time.

## Another car
`change_car()` in `night_drive.gd` builds the new cabin where the old one stood, without loading the map again: about 1.3 s here, under a black picture. `stays_in_car()` says why one cannot just now. The server hears `SEAT`, turns it down during a race, and tells the others, whose games exchange the body they see.

## Street racers
A few locals race through every map in free roam. Honk near one and they take it up. Catch them and pass them; then they hunt you, and you have to shake them off: 12 seconds more than 110 m ahead, or out of their sight from 70 m on. Only then do they honk with respect. If they get past you again, you are the one who chases.
- **Who they are** is `CAST` in `game/town/racer.gd`: name, car, how fast they take bends, their top speed, how often a bend goes wrong for them. Tune them there. They have the grip and engine of every other car, so never help them with more of either.
- **`racer.gd` drives.** A racer has no route. It picks the next streets as it goes (`racing_roads.gd`, which knows how wide and how straight every street is), and pulls a line through them a little in each step (`line_maker.gd`, the same code that makes the lines of the rivals). It looks far ahead for traffic, passes when nobody comes, and shows with indicators where it will turn.
- **`racers.gd` decides who is out.** Each player meets one every 2 to 3 minutes. It starts out of sight, on a street that leads to where the player is or soon will be, and goes home when nobody has it around any more. Now and then two race each other. It also hears the horns. With nobody to take it up, somebody in the traffic may honk back.
- **`pursuit.gd` holds the rules of a chase**, all as numbers at the top, in two halves, `ON` and `SHAKES`. While you chase, they wait a little for somebody who falls behind, but not for ever, and after 70 s they tire. The chase is over 250 m away, or after 13 s out of sight. While they hunt, they follow your own track through whatever streets you take. What you gained of the 12 seconds drains away when they come closer. After 90 s they begin to tire, and from 180 s on they are 12% slower. Knocking a racer aside stops the count for 5 s. They make more mistakes with somebody on their bumper.
- **It is meant to be hard** (the owner, 2027-01-01: «надо чтобы прям сложно было»). **To tune:** `tests/racers_test.gd -- chases ore good` lets a scripted driver chase through the full streets. On that night `good` won 25 of 72 and `average` 14 of 64. The same day racers learned to get through traffic better (see below), which made them harder to catch, so `CHASED` takes 12% off while somebody chases them, and `HUNTS` 4% while they hunt. `good` and `average` are in `tests/pursuer.gd`.
- How often a player has passed each of them is kept with the best times (`beaten` in the records), and is shown under Free roam and in the pause menu. Whoever has been beaten tries a little harder next time.
- `night_drive/racers_view.gd` shows it all: stickers, extra lamps, the line about who is in, the distance. `night_drive/horns.gd` makes the horns, two notes worked out by code. `menu/name_tags.gd` writes the names over racers and friends.
- `sim.racers.on = false` sends the racers home, for films. Whoever waits at a gathering or races from there is left alone by them.

## Traffic
- `busy` in `map.json` says how many cars one has around: 20 to 32. They are moved along with you: who has driven far away from everybody is put down again out of sight, rather ahead of you than behind.
- **Junctions** (`crossings.gd`): as many drive at once as can without crossing each other's way, whoever has waited much longer goes first, and nobody drives into a junction they cannot leave. Three of four drivers wait up to 6 seconds when somebody comes racing; the fourth does not look.
- On the highways of the invented town traffic only comes in (`Edge.flows`): a car that drove out would have to vanish where one can see it. On real maps the big roads turn round in a loop beyond the exit.
- **What the extra cars cost the picture** (RTX 3060 Ti, 1080p, v-sync off, `--bench=3`, the version before and this one by turns on a quiet computer, 2027-01-01, the Öre): over the estate 73 to 105 pictures a second on average (80 to 105 before) and on Rublyovka 66 to 91 (67 to 91 before). The cats map does not reach 60 everywhere, with or without them: 54 to 65 now, 54 to 65 with the same code and no extra cars; the avenue and the interchange lose 1 to 4, the rest is within what two runs differ. Not measured on a Steam Deck or a Mac.
- The limit there is the processor: one core is full while the graphics card is at 65 to 70 %. So what is far away does less. Further than 90 m (`CLOSE`) a car's wheels stand still and it looks for no puddles; lamps are told to the engine only when they change; a plume of snow is put away when its car is more than 100 m off. One tick of the traffic takes 0.34 ms with 54 cars, as much as with 41 before. Whoever wants more there should begin with `Traffic.move` (0.22 ms).
- **A second look, for 0.1.1** (the same evening, the 1905 map, 0.1.0 and 0.1.1 by turns): 1 to 3 pictures a second more at all seven places, 55 to 66 now. Of the 18 ms of a picture the scripts take 3.3, and all traffic together 4, most of it drawing. So further than `CLOSE` a car loses its wheels and the volume that keeps the fog off its lamps (no fog is worked out beyond 90 m). To move distant cars half as often, twice as far, was tried and taken out: it saved 0.2 ms, and some came and went in plain sight. Headlamp shadows that begin nearer gained nothing. Other programs on the same computer spoil these numbers by 20 and more: compare only runs by turns, and throw away those that were disturbed.
- **More on highways** (`setup(…, more)`, asked for on 2027-01-01): each player has 40% more cars around as long as they are near a road with two lanes or more each way, or one that the map names in `highways`. They only come onto such roads and leave when the player turns off, so small streets and yards are as they were. Game and server must agree on the number.
- Many cars make queues, and a queue that never dissolves is the first thing to look for after a change. `tests/traffic_test.gd` counts who stands and for how long.

## Gatherings and races
Lads stand by a fire at the roadside (`races/lads.gd`), two or more places on each map (`meets.json`). An errand has one lone figure and no fire. Stop beside them and you lead. Others honk to join. The leader honks again, chooses laps and cars, and starts. Four race at least; bots fill up the rest.
- **The server holds it all**: `meets.gd` who waits where, `meet.gd` one place with its route, `race.gd` one race with its order and its end, `race_bot.gd` a driver, `trial.gd` what only people drive. Up to four races at once on one map. Each player's game only shows it: `meets_view.gd` the plans and results, `race_run.gd` flares, arrows, places and the way back onto the road.
- **Nobody else notices a race** but the traffic, which is in the way. No roads are closed, and races may cross each other.
- **If the leader leaves**, the next one leads, and a running race goes on. Who drives 75 m away from the lads does not wait any more.
- **The lines of the bots** take up to 1.7 s to work out, so the server does it once after it has started, in small pieces. It hurries when somebody waits there (`Meets.WORK`), or the first race on a long route would begin a minute after "Start".
- The route of a place is fixed. How its `stops` are chosen is in [map-format.md](map-format.md).

### The computer's drivers in a race
`race_bot.gd` is a street racer (`racer.gd`) with a fixed way, so both see and pass the traffic alike, and what helps one helps the other.
- **It stays a fight** ([decision 0007](decisions/0007-bots-fight.md)): `feel()` hears from the race how far ahead or behind the people are, and `heart` decides how well the bot drives. All numbers are at the top of the file, in metres and shares.
- **Four sorts of people** (`SORTS`): bold, clean, careful, wild. They differ in how late they brake, how much room they want before they pass, which side of the line they like, how long they wait behind somebody, and where in the field they want to be. A race of four has three different ones.
- **Getting out of something** is `town/way_out.gd`. Whoever has not moved for half a second to a second (longer behind somebody who still rolls) looks at where everybody stands, tries a few hundred short ways in its head (so far back with the wheels turned like this, then so far on like that), and drives the best one. It looks again four times a second, because the others move as well. Out of a snowbank it goes back the way it came in. A way that did not move it counts as failed, and with every failure it is content with less room.
- **Beside the way.** A bot only steers for places it can reach without crossing snow (`Racer._reach`), or it would see the free road beyond the bank and drive into the bank. Whoever ends up on a road that lies higher or lower (`_apart`) drives on along it at `BESIDE` and is taken back to the way once nobody looks. The same goes for a bot that left out a part of the way: what it drives after that does not count (`RaceBot.misses`).
- **Knocked cars clear the road by themselves** (`Traffic._takes_up`): hit in the middle of a turn they used to stay there for ever, because they were too far from any lane. Of 16 cars hit in a turn 3 drove on before; now all do, within 6 seconds (`traffic_test.gd -- knocked`).
- **Ploughs** are passed by `Rival._slip`: through the gaps of the pack, one lane at a time, and only if the next gap can be reached before the truck in front of it. A bot that cannot, waits behind them. One pack is passed by six bots in about half a minute.
- **They flash at whoever holds them up**, and a car in the traffic that is flashed or honked at from behind moves to the right where there is a lane (`Traffic.HEARS`, `YIELDS`). That works for players too.
- **After the finish** they drive home through the town. They used to stand at the line in the way of the next.

**Measured on 2027-01-01** on ten routes, old bots against new, 80 races each. Share of the race with a bot within 5 seconds, and races won, by how well the scripted person drives:

| | weak | average | good | ace | all |
|---|---|---|---|---|---|
| somebody near, before | 12% | 39% | 43% | 50% | 36% |
| somebody near, now | 51% | 70% | 73% | 68% | 65% |
| wins before | 0 of 20 | 1 of 20 | 3 of 20 | 1 of 20 | 5 of 80 |
| wins now | 0 of 20 | 2 of 20 | 6 of 20 | 13 of 20 | 21 of 80 |

The second round, the same evening (0.1.0 against 0.1.1, the same 80 races; 0.1.0 measured again next to it):

| | before 0.1.0 | 0.1.0 | 0.1.1 |
|---|---|---|---|
| somebody near | 36% | 65%, again 66% | 64% |
| seconds from getting stuck to driving on, average and slowest tenth | 11 and 24 | 10 and 20, again 10 and 23 | 8 and 15 |
| stops that take longer than 20 s | | 74 | 30 |
| seconds that a bot stands in a race | 6 | 11 | 7 |
| knocks near ploughs | 11 | 18, again 12 | 12 |
| bots that finish, of 240 | 227 | 221, again 218 | 221 |
| moved by the server, in sight | 301, 185 | 29, 0; again 48, 0 | 18, 0 |

- **Who does not finish is not stuck.** The race is over once the last person is in or has given up. Of the 19 in the last run 13 were still driving 360 to 960 m behind a fast person, and 6 were in two races that the scripted person gave up after standing for 75 s.
- **The engine could catch itself** (`CarModel._drive`, `SPINS`): on full gas at walking pace in first gear the clutch let go and bit again in every step, and the car stayed at 12 km/h. A quarter of all slow rolling starts did that, for players as well, and a bot could crawl through a whole race. `car_model_test.gd` tries them all.
- **Ploughs scatter**: 8 to 23 knocks in runs of nearly the same code. What is certain is that nobody slips past a plough that is turning any more (`TURNS` in `_slip`): 0 knocks with those in 48 races on the three routes with most ploughs, 6 before.

**To tune:** `tools/field.py` runs the races of all gatherings with a scripted person (weak, average, good, ace) and prints how close it was, who won, how long bots stood and for what. A change is only better if that says so: one race proves nothing, and single numbers jump by a third between two runs. To change things while it runs, give it a copy: `GAME=/some/copy/of/game tools/field.py`. `tests/field_test.gd -- cats ring good tell` tells the story of one race, and `tests/race_bots_test.gd` holds the rules. `tools/film.sh name race/podushkino/25/20` films such a race from the seat (`MAP=rublevka`). The person in these tests has eyes of its own (`person_eyes.gd`, those of a racer of 2027-01-01), so it does not get better along with the bots.

## The world map
Every map lies at its place on one picture, drawn as its roads and street lamps look from a plane at night. `menu/world_map.gd` is that picture and the flight; `menu/world_section.gd` draws one map.
- **It outlives the scene.** It hangs on the root of the tree, so the game can load another map under it. `on_pick` is called when somebody has chosen, and it comes down once the game says `ready_to_play`.
- **The way up**: the eye leaves the car (`WorldMap.LOW` metres up), and between `HIGH[0]` and `HIGH[1]` metres the drawing takes the place of the real town. Both must lie exactly on each other then, so the eye stays right above the car until the town is gone (`_climb`). `tests/world_test.gd -- flight` measures it.
- **`overview.json`** holds the thinned roads and lamps of a map, so that nothing has to be loaded to draw it. **Make it again when roads or lamps change**: `godot --headless --path game -s res://tests/overview.gd`. `world_test.gd -- map <id>` fails until you have.
- **Highways** (`town/highways.gd`): `exits` in `map.json`. Crossing the line of one starts the flight, and the car drives on by itself. Who comes from another map comes in by the highway from there, if there is one. During a race or anything else from the roadside they are just roads.
- **Looking at a server** before joining: the game calls it and asks for its rooms without being a player (`Wire.ASK_ROOMS`). The server keeps `LOOKERS` lines free for that.

### Loading while somebody looks on
The plan of a map is worked out on a thread (so everything in `town_plan.gd`, `track.gd` and `game_map.gd` has types, see `tests/threads_test.gd`). The town is built in the main loop, and whatever takes long calls `await town.rest()` in its loops: it lets a picture through if the last one is more than 25 ms old. **Anything new that takes longer than about 0.2 s needs that too.** Longest standstill now: 1.0 s (1905), 0.7 s (estate), 1.3 s (Rublyovka); it was up to 6.3 s.

**Nothing of the old map may stay in memory** (2027-01-01). Players, races and gatherings hold each other, so a room lets go of them when it leaves (`Room._exit_tree`). Six changes of map in a row ended within 7 MB of where they began. `world_test.gd -- arrive` checks it after a race.

## Playing together
See [multiplayer.md](multiplayer.md).

## Builds
- **The version** stands in three places that have to agree: `config/version` in `game/project.godot`, and `short_version` and `version` of the Mac in `game/export_presets.cfg`. What a player notices gets a line in [CHANGELOG.md](../CHANGELOG.md) together with the change, and git gets a tag such as `v0.0.1`.
- Packages open on the world map, because both presets have the custom feature `free_roam`. Take it out of `custom_features` to start in the menu.
- `tools/build.sh windows|mac` makes the zips; `game/export_presets.cfg` describes both builds. Tests are left out. `night_drive/card.txt` is included on purpose, but it is not in the repository (see `memory/dashboard-note.md`). Without it the card on the dashboard says only "Скоро вернусь".
- The Mac build is for Apple silicon only and carries every texture in two formats. Godot refuses to export it unless `import_etc2_astc` is on in the project settings, even though the game does not need it.
- All three builds can be made on Linux too. Godot signs the Mac app itself there, but only a Mac can say whether it starts.
- **Run what you hand out before you hand it out.** The program that players get has faults that tests and the editor do not show. To run a package's contents on Linux, put Godot's `linux_release.x86_64` and the `.pck` into one folder under the same name (`game`, `game.pck`) and start it with a `HOME` of its own.
- The Mac app is signed "ad hoc", without a paid Apple account, so players must allow it once in System Settings.
- A Mac cannot run the Windows build, but it can come close: `--rendering-driver vulkan` uses the graphics path Windows uses, and `--export-pack` makes the same game contents, which `--main-pack` then runs.
- Fonts come from the computer, so each list of names needs one that Windows has (Bahnschrift, Arial, Consolas) and one for Linux (DejaVu).

## Frame rate and an even picture
- **An even pace counts more than a high number.** On a 120 Hz screen 71 pictures a second showed 64 % of the pictures for a different time than the one before, and that is the stutter one feels. `game/night_drive/pace.gd` holds an even share of what the screen can show: 60 of 120, 72 of 144, all 60 of 60. A computer that is fast enough gets a larger share.
- It sets `Engine.max_fps`. With v-sync on, Godot's Metal driver also tells the screen to show each picture for at least that long. In nine drives of 30 seconds on the real screen, alone and online, fewer than 1 % of the pictures then stayed for another time than the one before (17 to 84 % without it).
- The game draws about 1080 lines and upscales. When the graphics card needs nearly all the time that a picture has, it draws fewer, in one step of the right size, and stays there: a change is seen as a small blink. If something else is slow, or fewer lines are not enough, the share gets smaller. Later it tries the larger share again, less often each time that fails. Lines and share are kept when another map is loaded.
- **What shines on everything must not jump.** Lamps close to the driver light the whole picture, so what they do from one picture to the next is seen everywhere. That was the flicker, and these rules came of it:
  - Brake lamps go through `Traffic.Car.press()`. Cars in a line keep wanting to brake for a moment: of 160 times that lamps lit up in three minutes, 154 were shorter than a quarter of a second.
  - Lamps of other cars take 0.14 s to change (`CarLook.WARMS`), like bulbs.
  - Hazard lamps are the amber ones. The red ones stay as they are.
  - The glow round a blue lamp fades out right beside you, or it lies over your whole cabin. The light it throws is weaker close to your eyes.
- Small things fade in within 20 m (`Town.FADES`). Half transparent things are expensive: one long fence took 3 ms.
- The mirror has the same night without reflections, ambient occlusion and glow.
- `--profile=<metres>` says what each effect costs, `--bench=<seconds>` how fast it runs without v-sync.

### The recorder
- **L** starts it (*Recorder, for flicker and stutter* in the settings). Press it again right after you saw something: it writes the last half minute to a table in `user://recordings` (on a Mac `~/Library/Application Support/Godot/app_userdata/Bokom Online/recordings`), one line for each picture. The first lines of the file explain the columns. It stays on until the game is closed, also on another map, and costs nothing before the first press.
- In the table look for `ms` far above its neighbours (a hitch) and `blink` over 4 with small ones around it (a flicker), then at what else happened in that line.
- For something new that may take time or that everybody sees, add a column to `Recorder.COLUMNS` and a `Recorder.note("name")` where it happens.
- `game/tests/evenness.gd` lets a computer driver take the same stretch every time and records it, alone, on a server, or with a motorcade. Its head lists the options. Run it with nothing else going on, and compare only runs in a window of the same size. A lower frame rate makes each step of brightness larger, so compare `blink` for the same length of time. To see for how long pictures were really on the screen, set `MTL_HUD_ENABLED=1 MTL_HUD_LOG_ENABLED=1 MTL_HUD_LOGGING_ENABLED=1`: Metal then writes it to the log.
- `even_test.gd` holds the rules above.

## The cabin
- **Every car one can drive has a cabin.** `Cabin` (`game/night_drive/cabin.gd`) does what all share: glass, wipers, mirrors, stereo, phone, toys. The numbers at its top say where things are and are those of the 2105. Another car extends it and changes them, as `OreCabin` (`cabin_ore.gd`) does. `Cabin.of(which)` picks it, `CarKit.DRIVEN` lists what can be driven, with name and words for the menu; the first is the one a new player starts in. `--car=2105` picks one for a test or a picture.
- The Öre's inside is `game/car/models/ore/inside.gltf`, made by `tools/car/into_game.py`. Everything in it that moves is an object with its origin where it turns, and turns about -Z. `fixed` is all the rest, `cast` is unseen and throws the shadows, a little inside the real surfaces, or cushions get stripes. `tests/cabin_test.gd` drives it and compares needles, drums and levers with the car.
- **The gear lever** of a car that has one as a part of its own shakes in worn bushes (`loose_lever.gd`, pure sums without a node): it rocks with the engine at idle, leans over with the gas, kicks over holes, buzzes most around 2350 and 4300 turns, and is calm while a gear goes in. `CabinSound.lever()` makes it heard. Tune it with `BUZZES`, `ROCK`, `TWIST` and `PLAY`.
- **Your own body** (`game/night_drive/driver.gd`): jacket, trousers, hands with fingers. Each hand is at the wheel, or goes to what it uses: gear lever, handbrake, heater, stereo, and the headrest when you look far back. It lets go when it is done, and changes its grip in tight bends. `does/…` puts a hand somewhere for a picture.
- **A finger for the wipers.** `Driver.flick` lets the right hand slip 20 degrees down the rim, and its first finger reaches behind it for the stalk. The wipers start at once and only the stalk waits for the finger, as with every other button: nobody likes to wait for a hand.
- **The lamps follow the electricity** (`game/car/electrics.gd`), as the owner remembers their Lada. There is no good regulator: fan, wipers, brake lamps and a loud stereo dim them at any revs, most of all at idle, and revs make them brighter all the way up. They flicker all the time, slowly and deeply at idle (about twice a second), faster and fainter with the revs, until it is one steady light. The first version, until 2027-01-01, only changed below 1100 revs, and the owner did not notice it while driving. `light` is for the dials and whatever else hangs inside, `beam` for the headlamps and for the lamps others see: that one follows less, for one has to see the road. The picture is kinder to weak light than the eye (AgX), so measure on a film whether a change can be seen. `cabin_test.gd` counts that nothing flashes more than three times a second. `lamps` in `CarKit.KINDS` switches it on for a car.
- **The needle of the speedometer** of every Öre (`game/car/cable_needle.gd`) hangs on a cable that turns a magnet: in town it jerks once for every turn of the wheels, faster that becomes a tremble, and it follows late and swings a little past. Standing, it quivers in step with the engine, and more when the throttle is blipped. From the seat one degree is one pixel at its tip (1080p): the first version shivered by 0.3 degrees at idle, which nobody could see, so `cabin_test.gd` now counts pixels. The needles are drawn 1.7 times as wide as they were built and redder (`_dial` in `cabin_ore.gd`), for the same reason. Only the needle is wrong. Everybody else asks the car for its speed.
- **How strong all of that is** stands in one file, `game/car/quirks.gd`. What fan, wipers and stereo take is `NEEDS` in `electrics.gd`.
- **What moves needs a film, not a picture:** `tools/film.sh name 0/0/-10/-20,4/1/-10/-20,11/0.5/0/-3,15/0/0/0` drives and records with sound into `captures/name.mp4` (second/gas/yaw/pitch); `HEAR=inside` leaves only one kind of sound, to measure it against the rest.
- **Toys and drinks** are in `trinkets.gd`, for every car: **Y** changes what hangs from the mirror, **V** what is in the cup holder. What hangs has a weight and a stiffness of its own (`TOYS`). The models come from `tools/car/things/things.py`, with labels of our own brands. The clock shows the real time; pictures set it to 03:47. What stands on a dashboard leans less than that does, on a pad that fills the gap; a car gives the place and how steeply it rises there (`standing`).
- **The disc throws light about** (`disc_light.gd`): the game tells it which lamps shine into the car, and it throws the two strongest back as a mirror would, as a picture of a spot with a hole and a ring of rainbow. Godot shows the picture of a light only while its shadow is on, so the shadow is on and nothing casts one. What the third strongest lamp would give is taken off both, or a spot would jump when lamps change places.
- **Friends see your toy.** It goes along with HELLO, and as a message of its own (`Wire.TOY`) when you change it. `Charm` hangs it in their car. A server or a game from before simply passes over it.
- **The phone** sits in a cradle on an arm (`Cabin.mount_phone`): a car says only where the phone is and where the foot stands (`phone_at`, `phone_foot`), and the arm joins the two.
- **Nothing in a cabin may stick in anything else.** `tests/apart_test.gd` tries every drink and every toy, at rest and swinging, against phone, holder, dashboard, mirror and windscreen in every car, and looks whether what stands there touches it. It counts in millimetres, for Godot's `intersect_segment` misses small triangles in metres. To look closely yourself: `--shots=lamp/0.35,in/-0.1/1.13/-0.35/0.16/0.93/-0.82/40` holds a work lamp under the roof and looks from one place in the car to another.
- Measured on an RTX 3060 Ti at 1080p on 2026-12-31 with toys and a drink in both (`--bench=8 --car=…`): the Öre 96 to 138 fps over the estate, the 2105 95 to 119, because the Öre needs a quarter to a half fewer draw calls. Not measured on a Mac yet.
- **With others around** (same computer and day, v-sync off, Öres with a driver in each): alone 85 fps over the estate and 62 over the cats map, with 3 to 9 others close by 59 to 63, the slowest 1 % never below 48.
- The server passes on which car each player drives (`car` in HELLO). A name it does not know becomes the 2105, so older versions still see somebody.
- What follows was written about the 2105. `cabin.gd` is that model with live parts put into it: dials, stereo, mirrors, glass, wipers, coins, the card and the tree. The model's own dials, mirror faces and wipers are left out.
- The eye is 1.135 m up, 34 cm left of the middle.
- Live dials must sit in front of the model's panel (z -0.7145). Further back, its switch frames show through them.
- Every window is cut into tiles (`game/car/glass_pane.gd`: 26 × 10 in front, 10 × 6 at each side), and each tile has its own temperature. That alone decides what happens there: ice below −3°, slush, soft slush, warm, water that runs off, and from 30° fog. Heat comes from the vents, the cabin air and the rubbing blades; it goes to the wind, to landing and melting snow and to colder neighbours, and at the rim it is lost.
- **A hot cup** (`GlassWeather.hot_cup`) fogs the tiles above it as long as they are cold. `steams` in the settings says how thick.
- `game/car/glass_weather.gd` holds the three windows, the cabin temperature, the vents (`fans` in `_init`) and the washer. It is only numbers, about 80 µs a frame, so it can be tested. One of four parts is stepped each frame. `tests/glass_test.gd` holds the owner's rules, and `tests/glass_look.gd` prints how the windows develop.
- `windscreen.gdshader` gets the tiles as small pictures, four numbers a dot. Under the blades there are two of them, the state now and before the last stroke, so every pixel changes exactly when the blade passes it.
- All the numbers are in `game/car/glass_settings.gd`. **Tab** in the game opens a slider for each (keys here are the usual ones). Changes are kept in `user://glass_settings.cfg`, only those that differ. To make somebody's values the standard, copy them from that file into `LIST`. Tests and pictures always use the standard values.
- "Always clear" in that panel, or `--clear-glass`, keeps every window clean, for looking at the town.
- For pictures, `glass/ready/1/25/60/2` as a shot means: a ready car, heater on 1, 25 m/s for 60 s, the last 2 s with the washer.
- All warning lights are on for the first 2.2 seconds, like a real bulb check. Pictures start at 5 seconds for that reason.
- `game/car/wipers.gd` moves the blades and remembers when they last crossed each of 128 angles. The shader compares that with when things landed, so every stroke cleans exactly what it passes. Slush takes two strokes. Each blade has 12 parts that pack with snow in the cold and get dirty; a dirty part misses a random share, new for every stroke. Washer fluid (**F**) cleans them. On cold glass it freezes to a crust once the alcohol is gone.
- `game/car/thrown_slush.gd` keeps up to 32 pieces of slush per window. Each splash is a random handful of lumps and specks. Pieces melt on warm glass and slide down.
- `game/night_drive/wake.gd` keeps a trail of powder behind every car near you, along the path it took, and says how much of it reaches your windscreen. `Wake.thrown` is the one number behind both the plume you see (`snow_spray.gd`) and the snow you get. `ROLLING`, `TRAFFIC` and `REACH` set how much and how far. The computer's racers (`FreeCar.races`) throw up about three times as much (`WORSE`), a white wall that also holds back whoever sits in it (`FreeCar.WADES`): flat out in the lane of a racer at 100 km/h you get no nearer than about 10 m, and in the next lane you are past it in 6 s. That is meant to make racing harder. Traffic, ploughs and friends do not hold anybody back.
- `game/car/glass_powder.gd` keeps how thick that powder lies at each wiper angle, at the edges and on the side windows. One stroke clears it, unlike slush, and the wind blows it off. `LANDS` sets how fast it builds up. It never touches the ice under the blades. `tests/wake_test.gd` guards that the driver always gets a view back.
- Bars beside the wiper and fan lights show their settings. The knobs on the heater panel move too: warmth above, fan below.
- Door mirrors reuse the picture drawn for the inside mirror. Each shows its own side of it.
- The head turns towards where the car is really going, so slides stay readable.

## Other cars
- **New cars are built by us from photos** with the skill `.claude/skills/build-car` (`docs/decisions/0004-cars-from-photos.md`). The first is in the game as the kind `ore`. The tools are in `tools/car/` and tested by `car.test.mjs`. All but the models themselves need only Node: `gather.mjs` finds photos, `listen.mjs` measures a recording, `voice.mjs` makes an engine out of that, `feel.mjs` forecasts how a set of numbers drives, `wizard.mjs` is the page where the owner chooses, `inspect.mjs` looks for faults in a model. The models are programs in `models/<id>/` for Blender 5.2 LTS, built on `blender/kit.py`; their tests are left out where Blender is missing. What follows is about the downloaded models that are in the game now.
- `tools/car/into_game.py` merges a car of ours into the parts the game moves or lights, in a few seconds: `blender -b --factory-startup -P tools/car/into_game.py -- <car.glb> game/car/models/<kind>`. Its materials keep their names, and `CarKit` dresses them by those: `paint_red` takes the colour of the car, each `lens_…` glows with its own lamp (`car_lens.gdshader`). The first is the kind `ore`, the car of Лёха. It has about 360,000 triangles and its four wheels 130,000 more, so it is for the few cars that come close. Traffic gets a lighter one. Its part `shade` is a rough copy that nobody sees and that casts the shadow, with plain rollers for the wheels. Without it one moving car near a lamp drew 1.3 million triangles of shadow. Measured on an RTX 3060 Ti at 1080p on 2026-12-30: one car costs 0.5 ms (0.8 without `shade`, 0.4 for the old model), twelve close ones 4.6 ms (8.6 and 3.1).
- **Old paint.** `age` in `CarKit.KINDS` says what the years have done to a car of ours, from 0 to 1. `car_skin.gdshader` makes it all by rule, without pictures: paint gone to chalk where the sun stands on it, rust blisters at folded edges, arches and sills, stone chips on the nose and behind the wheels, metal that is not quite flat, pitted chrome. It finds the edges in the colour red of the model's corners, which `into_game.py` writes there. `CarKit.REPAINTED` names a door and a wing that were sprayed again in nearly the right shade.
- **A version of a car** says in `CarKit.KINDS` which one it is `like`, and then only what differs. `CarKit.facts` puts both together, so ask that and never `KINDS` itself. The first is `ore9`, the Öre after some winters of racing ([how it is built](cars/2101/racing.md)): its own metal and inside, but the wheel, engine and people of the Öre. `dead` leaves a lamp out, `sprayed` paints one part from a can, `wheels` gives the wheels of one side other steel.
- **A load on the roof** is `load` in `CarKit.KINDS`: a folder with parts of its own, put on top of the car that the kind is `like` ([how](cars/2101/fir.md)). `CarKit.model` says whose files a kind uses. `RoofLoad` swings it, for our own car and for those of others. Others are told the car and its load apart, so an older version shows the car without it. Eight such cars within 12 m cost 0.7 ms more than eight of number 9 on an RTX 3060 Ti at 1080p, and 0.1 ms beyond 34 m (2027-01-01).
- **Damage** is made in the model by `tools/car/blender/damage.py`, which bends the finished sheets and notes how bare the metal is. `into_game.py` hands that on in the colour blue of the model's corners, and `car_skin.gdshader` draws primer, filler and rust there.
- **Stickers** are the part `stickers` of a model (`car_sticker.gdshader`). A picture `own_<name>.png` beside the model takes the place of the one that comes with the game, on that computer only: git ignores it and builds leave it out. Pictures, films and tests show the ones that come with the game, unless they are asked with `--own`.
- **Number plates** are a picture, `game/car/plates.png`, drawn by `tools/car/blender/plates.py`: eight for everybody and one for each car that has its own. All of these are invented, from regions that do not exist (00 and 100). `plate` below 1 picks one of the eight, from 1 on a car's own.
- **Somebody drives every Öre you meet** (`game/car/figure.gd`, model from `tools/car/people/figure.py`): a face, a knitted hat, a jacket and hands on the wheel, 10,600 triangles, seen from 40 m on. Jackets and hats are dyed by the number of the plate, so one car always has the same driver. The people are built on MakeHuman's free body, see `CREDITS.md`.
- **They look around.** `CarLook.watch` turns a driver's head towards a place, and `_worth_a_look` in `night_drive.gd` says what is worth it: a stuck car they drive past, now and then whoever stands beside them. Each computer works that out from where the cars are, so nothing goes over the network. The shader turns the head (`own_look` in `figure.gdshader`), there are no bones.
- **Snow, dirt and rust on a car stick to the car.** Their patterns must come from the place on the car, never from the place on the map, or they race across the paint like the noise of an old television as soon as it drives.
- **The air right at a headlamp is kept clear** (`CarLook._clear_air`): fog is worked out in coarse blocks, and the one at the lamp shone as a square.
- **The aerial swings** (`game/car/whip.gd`): a spring that wind, bends and holes push, worked out for the tip only. `car_skin.gdshader` finds the rod by its place (`whip` in `CarKit.KINDS`) and bends it. Whoever moves the aerial in the model has to change that place too: `tests/whip_test.gd` notices.
- **Built a model again, and the game shows the old one?** Godot looks only at the `.gltf`, and a part that merely moved changes nothing but the `.bin`. So whatever writes a model ends with `kit.stamp`, which puts the sum of the `.bin` into the `.gltf`.
- **How low a car stands** is `low` in `CarKit.KINDS`: its wheels sit that much higher in the model, and the whole car goes down by it. Its underside is there too (gearbox, shaft, axle, springs, exhaust), because a car on its nose in a snowbank shows it.
- **To judge a car by day**, as the game draws it: `godot --path game -s "$PWD/tools/car/studio.gd" -- --out=/some/folder [--only=front_left,door]`. For the shape without paint use `tools/car/blender/corners.py -- <car.glb> <folder> clay` or `stripes`.
- **A car is a puzzle of parts somebody could make.** `docs/cars/<id>/puzzle.json` lists them, `tools/car/blender/factory.py` has the machines (press, rollers, glass works, foundry), and `node tools/car/puzzle.mjs <car.glb> <puzzle.json>` measures whether the finished car keeps to it: gaps, steps at the joints, ripples, glass, what holds what, left like right.
- To see any car on the street, or with a number instead of the kind one of the street racers with all that is stuck to it (`car/1/36/2.2/0/0`): `tools/pictures.sh shots car/ore/36/2.2/0/7,near/2.6/3.2/1.0/48,dark/,near/3.6/-1.9/1.25/50` (see `game/night_drive/capture.gd`). At 36 m of the tour it stands under a lamp.
- **Films** are made from a list of shots with `tools/promo.sh docs/films/<list>.json` ([how](films/README.md)): several cars with the real physics, cameras outside and in the seat, any shape of picture. The game lives in a viewport of its own (`game/tests/promo.gd`), so the picture may be larger than the screen. `tools/film.sh` is the small one, for one car and one seat.
- Downloaded models are prepared once, outside the game: `python3 -I tools/prepare_car.py <name> <unpacked folder>`. It drops hidden parts, sets the real size, turns the car to face -Z and merges it into a few named parts. It needs macOS.
- To add a car, give it rules in `CARS` in that script and an entry in `CarKit.KINDS` (lamp positions, factory paint, plates), then credit it in `CREDITS.md`.
- `game/car/car_kit.gd` loads each kind once and shares it. `Color.BLACK` as paint keeps the model's own colour.
- The downloads also hold engines and suspension, which the script leaves out. They could serve the garage in milestone 3.
- `reference/ladas_by_hand/` holds the cars built in code before the models came. The game does not use them.

## Lights
- Oncoming headlights dazzle: the picture darkens around them and recovers slowly (`game/night_drive/eyes.gd`). A line of cars is one long dazzle. It takes at most 40 % of the light and never more than 3 % from one picture to the next, or it looks like a flicker of everything.
- Headlights fade more gently with distance than real ones. With real falloff, a snowbank two metres away blinds the driver.
- **The glow of a lamp** is a flat picture that faces you (`halo.gdshader`). One of a car hangs low, so its lower part fades where it meets the road, and none is seen from behind (`faces`). Before that a hard line of light lay across the road beside every car, which only low cameras showed.
- Snow in the air (`powder.gdshader`) fades out where it meets the ground or a car, or each puff ends in a straight edge.

## Traps already met
- Instance uniforms of different shaders on one node share slots. Give each an explicit `instance_index(n)`, or a car's paint ends up in its lamps.
- A font used in `_draw` must be kept in a member, or the text disappears.
- Shake at speed came from sampling road bumps too fast for the frame rate, so their pace is capped. Hiss came from white noise in the road sound. `tests/comfort_test.gd` guards both.
- Snow patterns must mix in height as well as ground position, or they run down car sides as stripes.
- Without a window, the engine forgets the places of scattered (MultiMesh) objects and returns zeros. Checks that need them must open a window.
- Headlights graze the ground, so they exaggerate every bump in the snow. A little too much relief looks like cobblestones.
- A mesh joined from parts with and without an index loses the parts without one. Call `index()` on the surface first.
- Godot ends with code 0 when a test script fails to load. `tools/test.sh` checks for that itself.
- Godot can crash when several threads are the first to run the same line of maths. The map loader and the radio run on threads, so there every value has a type, whole numbers are never divided with `/` or `%`, and objects are not compared. `tests/threads_test.gd` finds lines that break this by reading the code; `memory/godot-threads.md` says what to write instead.

## View distance

- A map's `view` is the distance in metres at which the haze has closed (380 if it says nothing). `mist` bends the curve: lower is thicker close by.
- Large things are drawn from beyond that distance, so they come out of the haze and never pop up. Small ones that would cost too much out there fade in over a quarter of their own distance. `Town._veil()` sets both for everything that stands in the town. A thing that sets its own `visibility_range_end_margin` is left alone.
- Fading things are drawn like glass, layer over layer, so never let thin or dense ones fade: bare trees alone cost 5 ms on the avenue. They stand as a very simple copy from 130 m out into the haze instead (`Scenery.bare_trees()`).
- Within 90 m banks of mist drift low over the street (`shaders/mist.gdshader`), and lamps and headlights light them up. A map's `banks` sets how thick they are (0.11 per metre if it says nothing). The air within a few metres of the car stays clear, so none drifts through the cabin.
- Beyond the haze stands the painted skyline (`town/skyline.gd`), in exactly the haze's colour at its foot.
- `--shots=pops/300/16` measures it: the camera stands still, the drawing distances shrink, and whatever changes in the picture would have popped up.

## What shadows cost

- **Shadows of lamps are kept in 32 bits** (`atlas_16_bits=false`, also in every viewport of its own). In 16 the light of a street lamp ten metres away went through the edge of the dashboard and drew bright striped triangles below it. It costs 128 MB more on the graphics card.
- A lamp's shadow is drawn again whenever something moves in its light, and headlights move all the time. So shadows can be several times more work than the picture. `--shots` pictures do not show this; count it with `RenderingServer.viewport_get_render_info(..., SHADOW, PRIMITIVES_IN_FRAME)`.
- The ground and the bare trees therefore cast from simpler copies nobody sees: `Town._shade` and `Town.cast()`.
- A material that uses `TIME` together with `discard`, or in `vertex()`, counts as moving for the engine, so lamps near it may have to redraw their shadows in every frame. Use the global `now` instead. (A precaution: on its own it did not lower the count.)
