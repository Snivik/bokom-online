# The third take: one evening in the life of a racer

Asked for on 2026-12-31 at 12:22, after the second take: «Давай теперь переделаем это в сюжетный вариант. Типа один вечер из жизни гонщика» (let's make a story of it now, an evening in the life of a racer), and at 12:25 «главный герой пусть будет на гоночной жиге 9» (the hero should be in the racing Zhiguli number 9). 58 seconds, upright, cut to the beat. The table is about the first version; [the second](#the-second-version-their-own-song-and-ways-between-the-shots) has the same shots. Ticked after going through the finished film of 2026-12-31, 13:58, in 2.5 pictures a second and the changed shots one by one. The sound was measured and not heard: somebody with ears has to judge the balance.

| | Asked for | Shot |
|---|---|---|
| [x] | The start line at night, everybody gets ready | `line`: along the row, lamps come on one after the other |
| [x] | He switches the music on | `radio`: the hand goes to the stereo, and from there on one hears it |
| [x] | Number 9 shown from all round at the start | `nine`: from the dented tail past the number to the nose, until its lamps come on |
| [x] | He looks around at the others | `start`, from the seat: left, right, ahead. The neighbour looks back |
| [x] | The music opens up, and there the fast shots begin | the start: first beat of the open part, tyres spin |
| [x] | The shots of the second take, cut to the music | `weave`, `drift`, `floored`, `ploughs`, `blind`, `bus` |
| [x] | From the seat with looks ahead and to the sides (12:06) | `weave`, third camera |
| [x] | A crash that is not his | `crash`: the white car. It leaves the road where the bass of the song stops |
| [x] | One of those who go past follows the crashed car with the eyes | `glance`: from the seat of number 9, then his face from outside |
| [x] | The slide is one long sound, not shots | in the game: `sound.gd`, `_scrub` |
| [x] | All drive off into the snow, it fades to black | `end`, where the bass comes back |
| [x] | «Боком» in the lettering of the old badges | `title` |
| [x] | Weak spots of the second take: the overtaking car was too dark, and headlamps whitened the picture after the crash | `floored` has a lamp off the picture, `crash` other cameras |
| [x] | The phone is not drowned in the dashboard any more (13:20), and the white car can be seen in the snowbank for a second and a half before number 9 sweeps past | a fault of the game, put right there; `crash`, last camera |

**Number 9 wears what comes with the game:** the invented plate, region 00, and the invented race «Долгая ночь». The camera stops if any other picture was loaded.

## The second version: their own song, and ways between the shots
Asked for on 2026-12-31 at 18:26, about the first version: «Окей, с музоном пацаны помогли. Надо добавить эффектов киношных в переходах, а то как-то рубленно сильно помещается. Ща скину трек. Попробуй переходы подбить под такт музыки, что-ли» (the lads helped with the music; add film effects to the transitions, it feels too chopped; try to put the transitions on the beat). The shots and the story are the same, 58 seconds.

**Approved the same evening:** «Супер, кидай фулл в хорошем качестве» (great, send the full one in good quality). That is a yes to the film, not to publishing it. To film it again: `tools/promo.sh docs/films/one_evening.json`, with the song at the place named below.

The song came without artist or title. **Nobody has said yet who may use it.** It is only for this film: not in git, not in the game, not on its radio (`captures/music/one_evening.mp3`, copied from what the owner sent). The stereo says «Трек 9». The first version ran to «Мегаполисы» by Сергей Восьмой (CC BY 3.0); its finished files are in `captures/one_evening_first/`, on the computer it was made on.

The song has 130 beats a minute, like the first one. It opens up at beat 144 and rests at beat 208, exactly as long as the race takes.

| Beat | What happens there | In the song |
|---|---|---|
| 6 | into the windscreen of №9 | nothing yet, only engines |
| 10 | the finger is on the stereo | the quiet part before it opens up (128) |
| 12 | the head turns away and the camera goes on turning, round the car | first of a bar |
| 18 | its lamps come on and drown the picture | first of a bar |
| 22 | the wheel, in slow motion, revs up | the bar in which the drums stop (140) |
| 26 | they are off | it opens up (144) |
| 30 | time runs faster into the first shot of the race | first of a bar |
| 34, 38 | hard cuts | first of a bar |
| 46 | headlamps into the lens, the slide | first of a bar |
| 54 | №9 slides past the lens, and we sit in it, in slow motion | the drums stop for a bar (172) |
| 58 | the foot goes down | they come back (176) |
| 62 to 68 | hard cuts, every two beats | |
| 72 | snow from the plough covers the lens, and then the windscreen | third of a bar |
| 78 | a look to the side, out of the slush and next to a trolleybus | first of a bar |
| 82 | the trolleybus goes past the lens | first of a bar |
| 90 | the white car hits the snowbank, in slow motion | the last hit, and silence (208, which is the same as 80) |
| 98 | №9 goes past the lens, and we sit in it | the drums come back quietly (jump to 136) |
| 106 | along the red door into the drive home | it opens up once more (144) |
| 114 | it gets dark | the last bar (jump to 204) |
| 118 | headlamps light up the name | the last hit (208) |

The engines are about as loud as the song between 250 and 1500 Hz, and louder above; the slide is 9 dB over it. Measured, not heard. The name can be hit by another song with its last beat: `hit` in its shot, but then it takes 25 minutes again.

## What is staged
- Where everybody stands, when they start, when they change lanes, the traffic, the snow on the road at the start and before the ploughs, and the pull at the wheel that ends in the snowbank. How the cars take it is the game's own physics.
- Lamps of the film people, not of the game: a small one in the roof of the cabin while he reaches for the stereo; one beside the cars in `drift`, `floored`, `crash`, `glance` and `end`; one on the cloud of snow at the end of `ploughs`.
- That cloud itself is thrown at the lens, with the game's own powder. Slow motion, and everything between two shots.
- The banner is the one the game uses for its races. The word in chrome is a picture film from Blender.

## How to film it again
`tools/promo.sh docs/films/one_evening.json <shots>`, then `... join`. Everything but `title` takes about four minutes with `JOBS=4`. `title` alone takes about twenty at full size, so leave it out if the word has not changed.
