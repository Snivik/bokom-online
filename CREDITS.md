# Credits

Every car in the game was built for it: those one can drive in `tools/car/models/`, those that drive around you and stand at the roadside in `tools/car/street/`. Up to version 0.2.0 there were five models by other people among them; they are gone, and `tools/build.sh` makes no build with a car that is not ours.

## People and sounds

- The driver's body and hands were shaped from the base body and the targets of [MakeHuman](https://static.makehumancommunity.org/about/license.html), which are in the public domain (CC0). Clothes, watch and movements were made for this game (`tools/car/people/`).
- The engine of the Öre is made by a program (`tools/car/voice.mjs`) from what was measured in [Lada 2101, engine and exhaust](https://www.youtube.com/watch?v=yh69aBgYD30) by Adrian _ (Adrijen), [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The recording itself is not in the game.

## Music

The stereo plays internet radio stations straight from their owners. Their names and addresses are in `game/music/stations.json`; none of their music is stored in the game or passed on by it, and none of them has anything to do with the game. The short tune that plays without internet was made for the game.

These songs come with the game and play when there is no internet. They are unchanged; the stereo only makes them equally loud. Thank you!

| Artist | Song | Licence | From |
|---|---|---|---|
| Ко$мон@вт | Энергия улиц | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) | [jamendo.com](https://www.jamendo.com/album/618109) |
| Ко$мон@вт | Грязь | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/195726) |
| Сергей Восьмой | Мегаполисы | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/272659) |
| Сергей Восьмой | Va-Bank | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/317055) |
| Ed. GOTTI feat. Фaitah | Made in Russia (prod. by BeatBrothers) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/299362) |
| Ed. GOTTI feat. ФAITAH | CA$H (prod. WakONE beats) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/306126) |
| Максим Скрим, POINT, PiTCHER | GIDRA (G-Ponik prod. feat. Песочный битмейкер) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/306341) |
| Sabir Grubiyan | Сабкультура (Zulu beats) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/223720) |
| ФРОЛ и ДИКОЙ | Хип хоп | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | [jamendo.com](https://www.jamendo.com/album/237087) |

## Map data

The streets and houses of the maps "Покормить Серёгиных котанов" and "Рублёвка" come from [OpenStreetMap](https://www.openstreetmap.org/copyright): © OpenStreetMap contributors, under the Open Database Licence (ODbL). They were changed for this game.

The hills of "Рублёвка" (`game/maps/rublevka/heights.json`) come from FABDEM V1-2: Hawker, L., Uhe, P., Paulo, L., Sosa, J., Savage, J., Sampson, C., Neal, J. (2022), [A 30 m global map of elevation with forests and buildings removed](https://doi.org/10.1088/1748-9326/ac4d4f), Environmental Research Letters. They were smoothed and levelled along the roads for this game.

- Licence: [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), so **not for sale, and whoever passes the heights on does so under the same licence**. That is what the [Earth Engine community catalogue](https://gee-community-catalog.org/projects/fabdem/) says. The [university's own page](https://data.bris.ac.uk/data/dataset/s5hqmjcdj8yo2ibzi9b4ew3sn) did not answer in December 2026: read it before the game is published more widely.
- FABDEM is produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018, provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme accept no liability for the use of it.
