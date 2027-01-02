# The Сайгак: light lorries and the tow truck

Status 2027-01-02: all eight are in the game. The owner has seen shapes and liveries of the five lorries ("Норм"), not yet the pickup, the каблучок, the taxi, or any of it on the road.

Asked for by the owner on 2027-01-01: panel vans, flatbeds, grocery vans after Утконос, tow trucks after ЦОДД with a car on the bed, tents with a parody of Петрович or the like.

One cab and one chassis, drawn once in `tools/car/street/saiga.py`. Liveries: `tools/car/street/saiga/livery.py`. Heavy lorries are in `truck.py`, not here.

| Kind | What it is | Length |
|---|---|---|
| `saiga_van` | panel van, sliding door on both sides because the body is mirrored | 5.6 m |
| `saiga_bed` | open, drop sides | 5.9 m |
| `saiga_tent` | the same under a tent | 5.9 m |
| `saiga_box` | box with two doors, a cooler over the cab | 6.0 m |
| `saiga_tow` | tilting bed, short crane, amber bar; carries a saloon, crossover or minivan | 8.1 m |

**What makes one think of a газелька:** the short steep bonnet that runs on into the screen, the small wheels, the cab lower than the load, double rear tyres, a grey bumper. **What is ours:** two planks of light in each lamp, boards in the grille, the horns of a saiga as a badge. Газель is a gazelle; a сайгак is the antelope with the nose.

Beside it, each in a file of its own and made by `car.py`: `tsap.py` (pickup of the road patrol ЦАП), `kabluk.py` (каблучок, a small car with a tall box), `chereshnya.py` (a modern crossover as a taxi). Asked for by the owner's friend Toha on 2027-01-01; the owner agreed to the last two.

## In the game

- `game/town/kit/light_lorries.gd` (`LightLorries`, a `StreetCars`) draws them. Which firm a lorry belongs to follows from its seed. All prints are one picture, `saiga.png`.
- **Prints behind throw light back**, like foil, while the lamps are on (`print_on` in `printed.gdshaderinc`), as the letters of the heavy trucks do, and road dirt mostly slides off them: that is where one reads them from, and before that they drowned in the dark. Where words are dark on light ground, the ground lights up instead. What a finger wrote is no foil and stays dim. Judge it from the seat at 10 to 12 m; the sides are as they were.
- `"saiga"` in a map's `traffic` becomes one of the five bodies, by the number of the car. Shares agreed with the owner's assistant: about one in ten that drive, one in sixteen that are parked. New kinds take the place of others in these lists, they do not make them longer.
- Three in four tow trucks carry one of our street cars. Parked ones are empty.
- `game/town/road_help.gd` (`RoadHelp`): the pickup stands still behind a broken-down car, three times on each map (`help` in `map.json`). The places follow from the map, so everybody has the same. They lie beside the lane and not in it, because ordinary traffic looks at other cars only and would drive into them. Race bots and players meet both as solid things (`Standing`). The cones are only for the eye.
- **The ground under it is cut free.** A snowbank is raised by the ground shader beside every road, so whatever is put down at `plan.height()` there ends up inside it: on Rublyovka the first pickup had its rear wheels in the ridge and light under its front ones. Now `TownPlan.clear_away()` takes the snow out of the map itself, for the eye and for the physics, and `_set_down()` lays each car on the four points under its wheels. `tests/places_test.gd` checks every wheel and cone to 4 cm. Ordinary parked cars still stand in the ridge, which suits them.
- Its amber lamp casts shadows within 45 m. Without them it lit the snow under the car, which looked like hanging in the air.
- Build: `blender -b --factory-startup -P tools/car/street/saiga.py -- all into=game/car/street`, or `tsap.py`, `kabluk.py`, `chereshnya.py` with `-- <name> into=game/car/street`. Then import.
- Look: `tools/pictures.sh kits light_lorries` by night, `tools/car/street/day.gd` by day.
- Measured on 2027-01-02, the same places with and without them: 0.4% more draw calls (cats 3164 to 3176, Rublyovka 2256 to 2267, 4 and 6 places). Knocks among the traffic of cats, over the same 79 starts of five minutes: 199 with the old list of cars and 197 with this one, and 43 and 48 of the 79 pass the test, so the lists are level. That is with two older faults of the traffic mended (`Crossings._crosses`, `Traffic._room`); the second of them made no difference in any of 30 starts on cats. The first 49 starts made this list look worse and the next 30 better: one start says nothing here, and 30 can mislead. Crashes per hour on the road, over 60 of them: electrobus 3.0 (1.9 with the old list), tow truck 1.7, flatbed 1.8 (only 9 crashes), cars about 0.9. Where and why: see "Traffic that meets beyond the junction" in the roadmap.
- In the chases of `racers_test.gd` the average driver seems to win a little more often among these cars; not proven, and not settled. Before the two traffic faults were mended: 19 of 75 with them, 15 of 75 with the old list. After: 27 of 90 against 18 of 90 (ore 5 and 2, ore9 2 and 4, ore9fir 4 and 5, tvaa 8 and 3, tvaa2 4 and 3, tvaafir 4 and 1). Together 46 of 165 against 33 of 165, which chance alone would do about one time in ten. tvaaled gives the same as tvaa to the last number, so it is left out; 15 chases on other dice would be worth more than that car. With this list `chases tvaa average` and `chases tvaaled average` fail at 8 of 15, every time, as the dice are fixed; with the old list they pass. To be measured again, on more dice, once the branches are joined.
- `racers_test.gd -- meet` fails with this list (2 racers met in 12 minutes, 3 are wanted) and passes with the old one (4). It is known to fail by chance about one evening in nine, in part through a fault at junctions that is mended on the bus branch.
- Frame rate against 3aa3c9e, the street cars without these vehicles (Linux, RTX 3060 Ti, 1920x1080, by turns on an idle computer, four rounds with the order swapped, 2027-01-02):

| | before | with them |
|---|---|---|
| cats, 7 places | 73.7 | 74.2 |
| estate, 6 places | 106.6 | 107.0 |
| rublevka, 7 places | 85.5 | 85.1 |
| slowly up to a loaded tow truck with a printed tent lorry beside it, 30 to 14 m (cats) | 71.1 with the old skip lorry and van | 71.2 |
| the same street empty | 73.2 | 73.9 |
| slowly up to the road patrol, 32 to 16 m, arrow, beacons and shadows on (cats) | | 112.0 |
| the same roadside without it | 114.1 | 114.4 |

  So two lorries right in front cost 0.5 ms, much as the old ones did (0.4), and the patrol 0.2 ms. Four of the 20 places were slower in every round: first street on cats 72.1 to 71.3, avenue on cats 67.4 to 65.7, avenue on the estate 85.2 to 84.8, forest on rublevka 110.7 to 107.0; five were faster in every round. What traffic is in view differs between the versions, so single places say little; why was not looked into.
- Known and left: the bonnet of the broken-down car stays shut. Nobody stands beside it.

## Firms

| Firm | After | Body |
|---|---|---|
| УТКОВОЗ, «Кря — и ужин дома», behind «НЕ КРЯКАЙ! Везём яйца» (крякать is also what a siren does) | Утконос | van, box |
| ПЕРФОРАТЫЧ, «Сделаем к майским. К каким — увидим.» | Петрович | tent |
| ПИАНИНО УШЛО, movers, «переезды без слёз*» | nobody | tent |
| СКВОЗНЯК, windows, «Дует? Значит, ещё не наши!» | nobody | tent |
| ДЯДЯ ПЕЛЬМЕНЬ, «Сметана едет следующей машиной» | nobody | box |
| ЁЛКИ НА ДОМ, «Вынос к 8 Марта — бесплатно» | nobody | tent |
| СУХАРЬ МЕДОВИЧ, bread, «Горбушку не обещаем: водитель тоже человек» (after Сахар Медович, who is too sweet to be true) | nobody | van, box |
| no firm: a faded blue tent; or a dirty white body with «Помой меня!», «сам помойся», «тут был Вася» wiped out of the grime by a finger. Never on cloth: "на тентах редко по грязи рисуют, обычно на жестких кузовах" (the owner) | every winter | tent; van, box |
| ЦАП, Центр аккуратного перемещения, «Цап — наш. Царап — не наш.», a crocodile | ЦОДД and its tow trucks | tow truck |
| ЦАП патруль, «Прикроем хвостом», behind «ОБЪЕЗЖАЙ, НЕ ГЛАЗЕЙ» | the road patrol of ЦОДД | pickup |
| ГДЕ-ТО МАРКЕТ, «Найдётся. Когда-нибудь.», a string bag with a parcel | a large yellow marketplace | каблучок |
| ЧЕРЕШНЯ, «такси без косточек» | the Chinese crossovers that drive as taxis | taxi |

## Looked up on 2027-01-01

- Moscow's tow trucks are green and white, and people call them crocodiles: [Wikipedia](https://ru.wikipedia.org/wiki/Парковка_в_Москве), [Drive.ru](https://www.drive.ru/russia/5256b00a94a656678e000031.html). Hence ours. Nothing found on whether they were repainted in 2025 or 2026.
- ЦОДД's own colour is lemon: [the agency](https://optimism.ru/blog/kejs-nash-dizajn-operedil-vremya-razrabotali-firmennyj-stil-dlya-gosudarstvennogo-uchrezhdeniya-codd/). Ours has it on the board behind.
- Утконос was green until 2018, then yellow and black with a beak as its sign: [oborot.ru](https://oborot.ru/news/novyj-logotip-utkonosa-stal-agressivnee-i62113.html). Ours is a whole duck on green. Their beak with two dots is not used.
- The road patrol is bright green with yellow beacons, has pickups among its cars ([mos.ru](https://www.mos.ru/news/item/133841073/)), stands as a shield with orange cones round it and carries cones and signs in the bed ([a ride along, about 2019](https://starina-chuk.livejournal.com/712003.html)). Whether the real ones have an arrow board was not found; ours has one.
- Names, one web search each, so a small firm may have been missed. Nobody found: УТКОВОЗ, ПЕРФОРАТЫЧ, СКВОЗНЯК, ДЯДЯ ПЕЛЬМЕНЬ, ПИАНИНО УШЛО, СУХАРЬ МЕДОВИЧ, ГДЕ-ТО МАРКЕТ, ЧЕРЕШНЯ as a taxi in Moscow, ЦАП as a tow service. ЁЛКИ НА ДОМ is no firm's name, but many shops use the words, and an old one is called [Ёлка в дом](https://elkavdom.com/).
- Not verified: the colours of Петрович (navy and yellow are a guess).
- Dropped because real firms have them: Батон Батоныч (a bakery in [Rostov](https://www.afisha.ru/rostov-na-donu/restaurant/baton-batonych-491148/), closed), Авось Маркет (too near to the supermarkets [Авоська](https://avoska.ru/delivery/faq/)), Кузьмич (several shops for building materials), Раз-два-взяли (movers).
