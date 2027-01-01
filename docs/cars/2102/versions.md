# The versions of the Амбар Tvåa

All of them come out of the ordinary estate that `tools/car/models/2102/car.py` writes. Rebuild them after every change to it.

## Number 2, the racer (`tvaa2`)
The owner, 2027-01-01: «голубая гоночная с каркасом на НИИШпе» (a light blue racer with a cage on НИИШП tyres), and «Пусть гоночная версия будет с битым передним крылом и неработающей фарой (пассажирская сторона). Ржавчина, боевые царапки, всё вот это вот.» (with a bashed front wing and a dead headlamp on the passenger's side. Rust, battle scratches, all of that.)

`race.py` makes it with the saloon's `damage.py`, `race.py` and `race_gear.py`.
- **The corner in front on the right went in as one**: wing, lamp, the ring and all that is round it, with bare rusty metal along the folds. The glass is cracked and a piece is missing. Its material is `lens_dead`. `"dead": {"head": 1.0}` in `CarKit.KINDS` takes the light away everywhere: no beam for the driver, one halo and one beam from the left for others, half the glare. Of the turn lamp under it only the inner end of the glass is left, one sees the bulb, and it still blinks. The round lamp on the wing works.
- **The damage is part of the model.** The game has no dents from driving, and "back on the road" puts a car down again without touching its looks, so nothing can repair this away. Should such dents come one day, they have to start from this model.
- **The wheel turns free**: the arch itself was left alone. Clearance at full lock is the same as on the whole estate, 22 mm, and 10 mm with 40 mm of travel.
- Rust starts where it does on such cars: arches, sills, lower edges of the doors, the edges of the dent. Long thin scratches lie along the sides.
- **Cage**: the saloon's front half, then a second hoop behind the wheel arches and tubes between the two. The load space holds two spare wheels on a strap, a tool box and an extinguisher. No potatoes, rack, bench or bumper in front.
- Tyres are our НИИЧЁ, as on number 9. Nobody's lettering is on them.
- No plate in front. Behind hangs one of the game's invented ones. This version has no pictures of anybody's own (`own_`).
- 1095 kg, with a little less wind than the ordinary one.

## With the fir (`tvaafir`)
The owner: «версию с елкой на крыше» (a version with the fir on its roof). `fir_roof.py` takes the saloon's branches, balls and snow and lays them over sledge and rack. `"load": "fir_estate"` in `CarKit.KINDS`: the car under it is the ordinary estate's model, only the load is new. The string of lights on the dashboard flickers as on number 9. 26 kg high up, more wind and the same small downforce (`PRESS`).

## With diodes (`tvaaled`)
The owner: «можно сделать вариант с колхозными диодами» (one could make a version with home-made diodes). `diodes.py` takes the glass out of the pylons and sticks strips of diodes on a piece of white plastic, with blue tape over it. Red below and above, amber in between, and the old reversing glass stays.
- Each side was another evening: other tape, other places of the dead ones, the wires hang out below on the left and bridge a tear on the right.
- **Diodes die in threes**, since three hang on one resistor.
- They share one loose earth wire. On the move they drop out for a moment now and then, all together, and the red light on the road with them. Standing still they are steady.
- It is the ordinary estate with another `lamps_rear`, 0.4 MB. `load` in `CarKit.KINDS` brings it, so a later game that does not know the diodes would show the ordinary estate. 0.1.0 does not know the estate either and shows a 2105.

## How they drive
Racers on the roadside, 15 chases each (`racers_test.gd`): number 2 wins 7 with a good driver and 5 with an average one, the fir 7 and 4. With so few chases one or two either way mean nothing. Together with the bots of 0.2.0 it is 12 and 3, the fir 10 and 4, and over 45 other chases number 2 wins 14 with a good driver. The one with diodes drives exactly as the ordinary estate.

## Older versions
- In the game since 0.2.0 (2027-01-01). That adds kinds of cars and no message, so the network protocol stays at 5 ([why](../../multiplayer.md)).
- **The server and all packages need renewing all the same.** A game from before shows `tvaa` and `tvaa2` as the 2105, and those with a `load` as the 2105 too, since it does not know the car under it.
- All models of the Öre are new as well: another grille.
