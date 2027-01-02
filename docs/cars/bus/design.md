# The city bus

Asked for by the owner on 2027-01-01: a bus with children who notice racers and wave. It must strongly remind one of Moscow's electric buses; the livery is a parody. State: in the traffic of all three maps with its passengers, its stops and its lanes.

## Whose it is
Everything is ours. Photos of Moscow's electric buses were looked at for proportions and habit: the black face in a blue frame, lamps in slanting rows, a high wall round the roof, white lettering between the axles, a line along the roof. None is in the repository. No logo, name or slogan of the city, the operator or the maker is used. In their place stand a cat in a drop, "Мургортранс", and our own texts. The fleet number 003003 and all plates are made up.

## The two liveries
The owner chose on 2027-01-01, from three: «машем всем можно убрать, а мурлобус переименовать в котобус, а сзади написать "едет воняет", это внутренняя шутка, пацаны поймут.» So "едет воняет" stays exactly as it is, small letters and no full stop. Both are mixed: two of three buses are котобус. Which one a bus has comes from its `seed`, so it is the same for everybody.

| Name | On the side | Along the roof | Behind |
|---|---|---|---|
| purr | Это котобус. | paw prints | едет воняет |
| horns | Это не троллейбус. | a cord that looks for its socket | Рогов нет. |

The big words stand in two lines on the blue between the rear wheel and the middle door, and end below the panes: no door cuts them, and no child sits behind them. Behind, everything is on the blue below the black of the rear window, and it shines back at whoever follows.

## Files
| File | What it does |
|---|---|
| `tools/car/street/bus.py` | the bus: shell, inside, door leaf, wheel, far model, parked model |
| `tools/car/street/bus/folk.py` | a child and a grown-up; every moving part is a material of its own |
| `tools/car/street/bus/livery.py` | the lettering (`atlas` makes what the game loads) |
| `tools/car/street/bus/inside.py` | screens, rules, and the routes, one dot for each lamp |
| `game/town/kit/city_bus.gd` | puts it together in the game |
| `game/shaders/city_bus*.gdshader*`, `bus_folk.gdshader` | how it looks; heads and arms are turned in the shader |
| `game/town/bus_folk.gd` | what the passengers do. It draws nothing and can be tested: `bus_test.gd -- folk` |
| `game/town/bus_life.gd` | ties both to a car of the traffic |
| `game/town/bus_driver.gd` | how it is driven: along the kerb, in to every stop, out again |
| `game/town/bus_stops.gd` | where buses stop and where a lane is theirs |
| `docs/films/bus.json` | the clips: overtaking it, following it, and a stop |

Build it again, in this order, then let Godot import:

    B=game/car/street/bus
    python3 tools/car/street/bus/livery.py atlas $B/livery.png
    python3 tools/car/street/bus/inside.py $B
    blender -b --factory-startup -P tools/car/street/bus.py -- $B
    blender -b --factory-startup -P tools/car/street/bus/folk.py -- $B

Pictures of both: `tools/pictures.sh kits city_bus`.

## The passengers
About 20 to 30, mostly children, at the windows on both sides and in the last row. How much there is to see in a racer hangs on how near it is, how much faster than the bus, whether it slides, honks or flashes. Each child has its own threshold, its own delay (0.1 to 0.9 s) and its own temper: wave, both arms, palms on the glass, point, or only look. Those in the last row climb on to the seat for whoever follows. When nothing happens they look out, sleep, talk, or sit over a phone. After a knock they are startled for a second, and then want to see who it was. Nobody is hurt.

Who sits where and what they are like comes from the number of the bus, and what they do from where the cars are. So all who play together see about the same, and nothing is sent: the protocol stays at 5.

What it costs: 0.06 ms of computing for a bus (measured alone on the Linux computer, 2027-01-01), and two draws for all passengers, only within 56 m.

Frame rate, against 3aa3c9e without these buses (Linux, RTX 3060 Ti, 1920x1080, by turns on an idle computer, four rounds, 2027-01-02):

| | before | with the buses |
|---|---|---|
| cats, 7 places | 73.9 | 74.5 |
| estate, 6 places | 107.3 | 107.2 |
| rublevka, 7 places | 83.2 | 83.1 |
| slowly up to a bus at its stop, windows lit, children waving (cats) | 92.3 with the old electric bus | 93.1 |
| the same stop without a bus | 96.2 | 96.7 |

So a bus right in front costs 0.4 ms, as much as the old one. Of the 20 places one is slower in every round: the gate on rublevka, 91.0 to 88.5. Why was not looked into; most likely other traffic is in view there.

## Stops and lanes
- **Where.** `BusStops` takes the stops from the street data, or from `bus_stops` in `map.json`, and looks for a lane beside each. A stop that no bus can reach is left out and named in `left_out`: 53 of 60 are used on cats, 32 of 32 on the estate, 27 of 32 on rublevka.
- **Pulling in.** From 46 m before the stop the bus goes to the kerb and brakes gently, because people stand in it. It comes to rest within about 0.2 m of its place; in bends it may be a metre off.
- **Standing.** 9 to 14 s, the same each time for the same bus at the same stop. Then it signals, lets faster cars past for up to 5 s, and pulls out.
- **Going round it.** Nobody queues behind a bus at its stop (`RoundBuses`). Cars see it 34 m ahead and move over when nobody is in the way beside it, in the next lane, or coming the other way; otherwise they wait a little further back and go when it is clear. On a street 9.7 m wide, where most stops are, the bus stands 0.3 m from the kerb, its left side 2 m from the middle: two cars still meet beside it, so they seldom have to wait. Whoever is beside the bus when its patience ends is let past first.
- **Racers.** Rivals on a rally used to drive into buses at full speed: they pulled out as late as for a car, which gives way when it is hit, and a bus does not. For anything longer than 8 m they now see it earlier, keep half a metre more air, go no faster than they get to the side, and back off further if they stand nose to nose (`Rival._round`). The bus stands still for them meanwhile. The rally stage on the estate took 272 s on average without buses and 278 s with them, eight runs each; before this one of the eight took 567 s.
- **Doors and indicators** are not sent: `BusLife` sees from where the bus stands what they must be doing. So the protocol stays at 5.
- **Bus lanes.** A bus keeps to the lane at the kerb, which is where the data has lanes for buses. At a junction it is five times as likely to take a street with stops or a lane of its own. Other cars are not kept out of bus lanes.
- **Narrow streets.** It stays out of streets less than 8 m wide (`NARROW`) if there is another way. None of them has a stop, and it hit whoever waited at their corners.
- **Appearing.** It is put only into the lane at the kerb (`starts_in`). When it was moved there afterwards, it could appear in plain sight, since only the first lane had been looked at.

Nobody gets on or off.

## Parked
No map has a parked one yet. A real map puts one with `{"car": "bus", "at": [x, y], "front": [x, y], "snow": 0.9}` in `yard.json`, or with `"kinds": ["bus"]` in a row of `cars`.

Tests: `bus_test.gd` with `stops`, `folk`, `rally` (a racer on the stage among buses), `shared` (what a guest sees of a bus that the server drives), `serves-<map>` (every stop once), `route-<map>` (five minutes of traffic), `round-<map>` (three cars come up behind a bus at its stop, also with others beside them or coming the other way: all get past, nobody touches) and `clear-<map>` (nothing stands where buses stop).
