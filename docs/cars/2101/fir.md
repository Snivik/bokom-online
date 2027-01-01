# Number 9 with fir branches on its roof

Alexander, 2027-01-01, 13:46: «давай добавим ещё вариант с ёлкой к тому, что номер 9, т.к. зимний вайб и все такое» (let's add one more variant with a fir tree to the number 9, because winter vibe and all that). With it came a photo of an old Zhiguli in the snow with a bed of decorated fir branches on its roof: «Идея для дополнительного прижима» (an idea for extra downforce).

**It is in the game as the kind `ore9fir`**: Pause > Car > "Амбар Öre №9 с ёлкой". Number 9 and the ordinary Öre stay as they were. The photo shows a real place and a real number plate, so it stays out of the repository, and nothing was taken from it but the idea: no plate, no name of a bar, no lettering.

## What it is

It is number 9 itself, with the same files, plate and stickers, and a **load** on top: `"load": "fir"` in `CarKit.KINDS`. Whatever gets better on number 9 gets better here too. Another load is another folder in `game/car/models/` and one line there.

| Part | What | Triangles |
|---|---|---|
| `fir_needles` | 730 sheets with pictures of three branching twigs, and 520 single twigs of two crossed sheets that make the outline | 51,000 |
| `fir_trim` | 30 glass balls, ribbons and bows, 12 places with berries, sawn ends of branches, three ropes taken double with steel hooks on the rain gutters, and a dark filling | 56,000 |
| `fir_snow` | lumps of snow where twigs could carry them, each with a number by which it falls off | 8,000 |
| `fir_far_…` | the same three, much simpler, from 26 m on (`LOAD_FAR`) | 7,700 |
| `fir_shade` | nobody sees it: a plain heap that casts the shadow | 200 |

```
blender -b --factory-startup -P tools/car/models/2101/fir_twigs.py -- game/car/models/fir                                  # the pictures of the twigs, 5 seconds
blender -b --factory-startup -P tools/car/models/2101/fir_roof.py  -- game/car/models/ore9/car.gltf game/car/models/fir    # the load, 5 seconds
```

- **The load is laid over the finished car**: the program reads how high roof and glass are everywhere and lifts every corner clear of them, and it keeps away from the aerial. So build it again after the roof or the windows have changed.
- **Every needle was modelled once**, for the picture. There must be air between the twigs in it. The first picture was dense, and from three metres the twigs had lobes like a leaf.
- **Snow lies only where it is not steep.** Needles close to it are white as well, those further away are not, and the lumps are thin and dark at their edge. Without that they looked like pebbles laid on top. A pattern laid on from above runs down steep sheets in white stripes, so the powder on the needles follows the twig.

## How it moves

`game/car/roof_load.gd` is one spring for everything, pushed by bends, brakes, wind, holes and hits. How far each twig, ball and ribbon goes, and when, stands in the model (UV2), and `fir_load.gdshaderinc` moves it. Above 5 m/s² or in a crash the snow comes off lump by lump and flies where the car was going. In five minutes of snowfall it is white again. Each computer works that out from how the car moves, so nothing goes over the network, and two players may see slightly different snow.

## How it drives

All of it is in `drive` of `ore9fir` in `CarKit.KINDS`: 24 kg more, a little more weight that leans over, more wind (`AIR` 0.67 for 0.60) and a **downforce** that is new in `CarModel`: `PRESS`, newtons at 1 m/s, growing with the square. With 0.45 that is 350 N at 100 km/h, the weight of 36 kg. 0 switches it off, as for every other car.

Measured with `feel.gd` on 2027-01-01, number 9 → with branches:

| | asphalt | packed snow | ice |
|---|---|---|---|
| 0 to 100 km/h | 9.2 → 9.4 s | 10.1 → 10.3 s | 12.1 → 12.2 s |
| top speed | 150 → 149 km/h | 147 → 145 km/h | 148 → 147 km/h |
| stops from 100 km/h in | 40 → 39 m | 46 → 45 m | 68 → 67 m |
| tightest circle at 90 km/h | 52 → 50 m | 60 → 59 m | 104 → 102 m |

A lap of the cats map, the scripted human, mean of three: 320.4 → 326.8 s, 2 in 100 slower.

Racers on the roadside, 48 chases for each car and driver, won: an average driver 16 → 11, a good one 25 → 21. The 15 chases of `racers_test.gd` are others, and there the average driver happens to win 6 with the branches and 4 without. So that test lets this car have 6 where the others may have 5.

The joke is real and brings nothing: it holds a little better in a fast bend and is a little slower everywhere else.

## The lights on the dashboard

Alexander, 2027-01-01, 14:15, about the branches and their snow: «норм, можно в салоне ещё гирлянду на дэш положить» (fine; could you also lay a string of lights on the dashboard inside). Only this version of the car has it.

```
blender -b --factory-startup -P tools/car/models/2101/fir_lights.py -- game/car/models/ore9/inside.gltf game/car/models/things/things.gltf game/car/models/fir
```

- 29 little bulbs, every second one warm white, on a thin green wire with four strips of tape. It starts behind the duck, goes over the hood of the dials, where only the tips of the bulbs show, over the strap of the cup holder, under the arm of the phone, and ends before the card. The places are in `WAY`. The program lays it over the finished dashboard, and a bulb that would have to stand on end is left out. **Build it again when anything on the dashboard moves**; `apart_test.gd` checks it against everything else there.
- The bulbs only glow (`garland.gdshader`). What they throw on the dashboard are soft spots in a part of its own (`garland_pools`), and two weak lights stand for all of them. They breathe slowly and never go dark.
- It hangs on the same wires as the headlamps (`Electrics`), so it flickers with them and gets dimmer at idle with the fan and the wipers on. On bumps the bulbs jump by a millimetre.
- Its faint image in the windscreen is the real one, from the camera that makes all reflections there.
- Others see it through the glass up to 45 m, without its light on things.
- From the seat it costs nothing that could be measured: 8.5 ms with it and 8.3 to 8.8 without, on an RTX 3060 Ti at 1080p.
- There is no switch for it, and no plug to be seen.

## Friends and older versions

A player tells the server `"car": "ore9", "load": "fir"` (`CarKit.told`). A game or a server of version 0.0.1 knows nothing of loads and shows number 9 without branches. Had it been told `ore9fir`, it would have shown a 2105. Loads alone would have left the protocol at 4; since 0.1.0 it is 5 for other reasons, so such games do not meet any more.

## Not decided, not done

- Size and snow are fine with Alexander, by the first pictures («норм»). They have not driven it or seen the lights yet.
- From the seat one sees some twigs at the top of the side window; the sun strip hides most of what hangs before the windscreen.
- Nothing falls off but snow, whatever the car runs into.
- It makes no sound of its own.
- Not tried on a Mac or a Steam Deck.
