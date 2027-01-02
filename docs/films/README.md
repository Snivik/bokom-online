# Films of the game

The owner wants a short film now and then: to show the game, and to see how it changes over time (2026-12-31). A film is a list of shots in this folder. One command turns it into a finished film, so the same shots can be taken again in a month.

| List | What it is |
|---|---|
| [upright.json](upright.json) | the first promo film: a pack of Ladas on a snowy night, upright for stories. Its ploughs stood still by mistake; filmed again they drive, and the shot needs new places |
| [street_race.json](street_race.json) | the second take, after the owner's notes: a street race and not a parade. The notes and what became of them are in [street_race.md](street_race.md) |
| [one_evening.json](one_evening.json) | the third take, a story: one evening in the life of a racer, cut to a song from the owner's friends, with №9 as the hero. The wishes and what became of them are in [one_evening.md](one_evening.md) |
| [site.md](site.md) | the film behind the website, without sound, filmed on 2027-01-02. List: [site.json](site.json) |
| [fir.json](fir.json) | no film to show either: number 9 with fir branches on its roof, in a slide, braking hard, and from the seat |
| [wires.json](wires.json) | no film to show: the dials at idle, with fan, wipers and stereo on, then revving and driving off. Its stereo shows a title but plays nothing |
| [needle.json](needle.json) | no film to show: the needle of the speedometer from close by, at idle, creeping, in town and braking hard |
| [diodes.json](diodes.json) | no film to show: the estate with home-made diodes from behind, whose loose wire makes them flicker |
| [bus.json](bus.json) | the city bus and its children: overtaking it, then following it. In the second shot the picture is pulled nearer than the eye sees |
| [small_things.json](small_things.json) | no film to show, but four things to judge in motion: finger at the wiper stalk, disc, aerial, a friend's toy |

## How to make one
1. `tools/promo.sh docs/films/<list>.json try` drives all shots without a picture and says where everybody is. Ten seconds. Do this until the cars do what the shot needs.
2. `tools/promo.sh docs/films/<list>.json stills` takes one picture from every camera. A minute. Look at them.
3. `tools/promo.sh docs/films/<list>.json` films everything and joins it: about three minutes. After the list you can name single shots, and `join` puts together what is there.

Everything lands in `captures/<list>/`: the shots, `<list>.mp4` (up to 49 MB) and `<list>_chat.mp4` (up to 7.4 MB). `JOBS=4` films four shots side by side. It needs a screen and ffmpeg, and puts up small black windows: leave them open.

**The cars really drive.** A shot says where cars start, how far ahead they want to be and when somebody pulls the handbrake. How a car takes that is up to the same physics as in the game. So a shot can go wrong after a change in how cars drive: that is what `try` is for. Say with the film what was staged.

`game/tests/promo.gd` is the camera and the director, `tools/promo.mjs` runs the shots and joins them, `tools/film/joins.mjs` draws the ways between them and `tools/film/mix.mjs` does the sound.

## What a list says
For the film: `map`, `size` in pixels, `fades` (seconds to black at the end), `routes` (number and destination of the four kinds of bus: use invented ones).

For a shot:

| Key | What it does |
|---|---|
| `way`, `at` | the road: `"tour"` or points `[[x, y], ...]`, and how many metres along the first car starts |
| `before` | seconds that are driven before the film runs |
| `glass`, `weather` | how the windscreen looks at the start (as in `--glass` for pictures), and `true` if snow and slush go on landing on it |
| `clean` | `true` keeps the windscreen clean |
| `has` | what hangs on my mirror and what is in my cup holder: `"disc/coffee"`. For another car `"toy": "dice"` in its part |
| `wipers`, `washer` | 0 to 2, and `[[from, to], ...]` in seconds |
| `does` | things at a moment: `[1.9, "blades", 2]`, `[2.6, "warmer"]`, `[3, "slush", size, side]`, `[1, "drop", 0.8]` (a wheel falls into a hole), or any key of the game |
| `traffic`, `buses` | kinds of car in the traffic, and those that must be there: `[[metres ahead, to the right, metres per second], ...]`. With a speed they keep it and go straight on, whoever cuts in |
| `packs`, `ploughs`, `apart` | how many ploughs drive together, where each pack starts, in metres ahead, and metres from one truck to the next |
| `motorcade` | the guarded convoy ahead of us, only on a map that has one (`rublevka`): `{"which": 0, "ahead": 40, "apart": 14, "nerves": 0.6}`, in metres to its last car and from one to the next. `nerves` is how much we have annoyed it: from 0.5 on they block, from 1 on they ram. What they then do is up to the game |
| `snowed` | fresh snow on the road: `[[from, to, how much, from there, to there across], ...]`, much from 0 to 1. Put it before the ploughs, or they have nothing to do |
| `loud` | how loud this shot is, 1 as it comes |
| `gate` | a banner across the road, `[metres, text]` |
| `car` | the car we sit in, if it is not the first of the menu. The first of `cars` must be of the same `kind` |
| `fades` | seconds to black at the end of this shot |
| `word` | no drive but a word in chrome on dark paint, drawn by `tools/film/title.py`. It must be one of the `WORDS` in `tools/car/blender/brand.py`. At full size this takes far longer than all drives together, so film it apart |

For each of its `cars`, the first is the one we sit in:

| Key | What it does |
|---|---|
| `paint`, `kind`, `plate` | number of the colour in `CarKit.PAINTS`, which car, which plate |
| `speed`, `gap`, `side` | metres per second; or metres ahead of us; and how far right of the middle of the road |
| `from`, `starts` | where it starts, in metres before (or behind) the first car, instead of a `gap`; and its speed there |
| `brisk` | how much faster than a rival of the game it changes lanes. 2.5 is a race |
| `skill`, `mad` | how well it takes bends, and `true` for somebody who does not brake for them |
| `pulls` | the handbrake: `[[from, to, steering], ...]` |
| `feet` | `[[from, to, gas, steering], ...]`, gas below 0 brakes |
| `held` | it stands until this second |
| `lit` | how bright its headlamps are, 0 to 1 |
| `eyes` | `[[from, to, car], ...]`: the driver's head follows that car, −1 is the camera |

For each of its `cuts`: `says` (small print in the corner, a text or `[[second, text], ...]`, with the true speed and revs below it), `for` how many seconds, `from` `"seat"`, `"car"` (hangs on car number `on`) or `"road"` (stands beside it and looks at car number `sees`), `at` and `to` as `[right, up, ahead]`, `lens` in degrees, `yaw`, `pitch`, `tilt`, `shake`, `watch` (`[[from, to, car], ...]`: from the seat the eyes follow that car), and `still` for the second of the still picture.

Two more things for a cut. `"from": "round"` goes round a car: `at` is `[degrees from its nose to the right, metres away, metres up]`. `fill` is a lamp off the picture, `[car, [right, up, ahead], strength, reach]`; `lamp` is one in the roof of our own cabin. Both are for films only, so say so in the notes of the film. With `look` a camera at the road aims at a place on the road instead of a car.

**To music:** first `node tools/film/beats.mjs <song>`: it finds the tempo and the first beat, prints them as they go into the list, and shows every bar with how loud it is, where the song opens up and where the bass rests. Then `"music": {"file", "bpm", "first", "drop", "plays"}` for the film, and `beats` instead of `for` in every cut. A bar has four beats: put the strongest cuts on the first of a bar.

| Key | What it is |
|---|---|
| `file` | the song. One whose rights are not clear stays out of git: put it into `captures/music/` |
| `bpm`, `first` | beats a minute, and the second in the song where beat 0 lies |
| `plays` | which part of the song is heard when: `[[beat of the film, beat of the song], ...]`. The first is where somebody switches it on. Each piece runs until the next one begins. Jump at the beginning of a bar, to a bar that sounds alike, and nobody hears it |
| `drop` | the beat of the film where it opens up. Before that it comes from the stereo; after it, it is full outside and muffled in the cabin |
| `level`, `back` | how loud it is, in LUFS (−17), and how many decibels it steps back where an engine roars (4) |

In `does`, `[second, "music"]` puts the hand on the stereo. What its display says all through the film is `"stereo": [title, small line above]`. Every shot gets one steady gain, so that all are about equally loud and the engines are heard over the song; `loud` changes that for one shot, or for one of its `cuts`. A song whose licence asks for a name needs that name in the film: there is no key for it any more, so add one.

**From one picture into the next:** `"into"` in a cut says how it takes over from the one before. Without it it is a hard cut.

| `into` | What it looks like | Good for |
|---|---|---|
| `["whip", "left"]` | the camera is torn round (`right`, `up`, `down`; a third number: how far) and comes to rest somewhere else | a glance that goes on in the next shot. Take the way the next camera turns anyway |
| `["zoom"]` | into the middle of the one and out of the middle of the other | through a windscreen, or a jump ahead |
| `["flash"]` | a lamp right into the lens. `{"how": "flash", "before": 2}` is over in a moment | headlamps that look at us, before or after the cut |
| `["sweep", "right"]` | something large goes past in front of the lens and takes the old picture along | only if the last pictures are really full of a car or a bus: let it drive past |
| `["melt"]` | one lies over the other for a quarter of a second | two pictures full of snow, see `powder` |
| `["hit"]` | the picture jumps towards us and settles | the first beat after a silence |

Every shot is filmed 48 pictures longer at both ends, so its sound begins under the picture before it and runs on under the next one; `early` and `late` in a cut change by how many seconds.

**Time in a shot:** `pace` is how fast the story runs, `[[second of the film, 0.3], ...]`: slow motion of the real thing, sound included. `enters` is the second of the story at which the film begins, below 0 for earlier: with it a jump, a crash or a car that sweeps past is moved onto a beat without touching anybody's part. In `does`, `[second, "powder", [right, up, ahead of the camera], how much, how many]` throws the game's own snow into the lens; it needs light, so give it a `fill` that comes on with it. `appears` lets a shot come out of black. `hit` in a `word` is the beat of that shot on which the lamps stand before it.

**Quick looks:** `SMALLER=2 tools/promo.sh <list> <shots>` films at half the size into `captures/<list>_small/`.

**Nothing private:** the camera refuses to start with `--own`, and stops if a picture that is only on this computer was loaded for any car.

Nearly every number may be a list `[[second, value], ...]` instead, and then changes over time.

## What we learned
- Headlamps into the camera turn the night into milk. Stand at the kerb rather than between the lanes. Part of it was a fault of the game: the air right at a lamp shone in a block with hard edges (`CarLook._clear_air`, fixed on 2026-12-31).
- A bend without a street lamp is black in a film, however good it looks from the seat. Look for lamps first.
- A stuck car is only read as stuck with its nose in the snow seen from the side, and hazard lights.
- Low cameras show what the seat hides: a glow that ended at the road in a line, square edges of snow clouds, ice that looked like camouflage. All three were faults of the game and are fixed there. A fault in the game comes before a prettier shot.
- Let every shot begin when something already happens.
- Cars that keep their distance are a parade, however fast they are. A race needs somebody slow to get around, somebody next to you, and a change of places within each shot.
- A camera three metres up behind the cars tells best who overtakes whom. Low ones are for speed and for contact.
- A second of 30 pictures must hold all 60: leave every second one out, and falling snow stands about in dots. The small film lays two over each other.
- Snow on the road at the start line makes a dark row of cars readable, and it must lie there in every shot of the same place.
- Two flat things less than a hair apart flicker, and only neighbouring pictures of a film show it. Take six in a row and lay them side by side.
- Ploughs that stood still were run into in the first film. `try` says how far everything is from us: look whether those numbers change as they should.

- Shots that follow each other hard, one after the other, feel chopped, even on the beat (the owner, on the first version of the story). Join them, differently each time, and leave hard cuts where the race is fastest.
- What the game can do itself beats what is painted over it. A cloud of snow drawn by hand looked like fog; the game's own powder with a lamp on it looks like snow. A bus that really fills the lens needs only a few blurred pictures.
- A flash that is one grey sheet over the picture looks cheap. Let what is bright bloom first, and keep the light warm.
- Look at a change of camera picture by picture: a rounding error had put every cut inside a shot one picture late, and only the effect on the drop showed it.

## Checklist before anybody sees it
- [ ] Every wish for this film has a shot. Write the wishes down first and tick them off.
- [ ] It makes sense without sound: most people watch stories that way.
- [ ] Nothing that matters is near the top or bottom edge, where apps put their buttons.
- [ ] No real plates, brands, street names, faces, no desktop. Look at stills in full size, at the phone and the bus too.
- [ ] No other makers' cars close to the camera. Traffic and parked cars are models of real ones, for friends only.
- [ ] The racing version is only in it if the owner said so for this film.
- [ ] No jumps, no flicker, no black frames between shots. Look at a strip of pictures of each shot.
- [ ] The strongest moments (the start, the crash, the name) lie on the first beat of a bar. Measure it in the finished file.
- [ ] Every way between two shots looked at picture by picture, in full size.
- [ ] Sound from beginning to end, nothing clipped. Music only with a licence that allows it, and its maker named if it asks for that. If the rights are not clear, say so with the film, every time.
- [ ] The small file is under 8 MB and still looks good on a phone.
- [ ] Publishing it is the owner's decision, every time.
