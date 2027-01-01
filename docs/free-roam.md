# One world: free roam on all maps, and races from the roadside

Asked for by the owner on 2026-12-31, planned and measured the same day, and **built in the night to 2027-01-01** after their answers. They drove it the same morning, alone, and said: "Works amazing". How it works is in [how-it-works.md](how-it-works.md) ("Gatherings and races", "The world map"), the files of a map in [map-format.md](map-format.md).

## What the owner wants
In their words, 20:39:

> Я придумал как реализовать фри роам и одиночку. Сервер всегда существует со всеми картами, между которыми можно "телепортироваться". На каждой карте нужно много уходящих в никуда шоссе, и когда ты по ним едешь, карта поднимается и удаляется наверх как в ГТА 5. И ты видишь "мировую" карту из секций и выбираешь на какую "вернуться". "Ленинградка и 1905", "Рублевка", "Вымышленный город с деревней", любые другие, какие добавим.
>
> Нравится идея из НФС, где гонки можно начинать из фри роама. давай добавим "пацанов на обочине", которые собирают гонки. Первый человек, который попал в "радиус действия", выбирает, когда начать гонку. Все, кто хотят поучаствовать, приезжают и сигналят пацанам. Главный в лобби выбирает, когда начать гонку, это создаёт им "точки", и они едут. События могут пересекаться между собой, это добавит интереса в игру.
>
> Минимум в гонке 4 человека, поэтому если лобби стартует с одним, остальные 3 - боты.
>
> Сервак стартует так же, во время "мирового обзора" показывает на какой "карте" сколько человек, если ты хочешь погонять с пацанами.

Decided by that:
- The server always has every map. One travels between them alone; the others stay where they are.
- Many highways on every map lead out into nothing. Driving down one lifts the view away from the map, up to a world map made of sections, where one picks where to come down. It shows how many people are on each map, and it is also where the game begins.
- Lads at the roadside gather races. Whoever comes near first leads. Others drive up and honk to join. The leader starts it, and those who race, and only they, get checkpoints.
- Races may cross each other.
- Four race at least: bots fill the empty places.

## What the owner answered
2027-01-01, 00:38:

> 1. да, гонка продолжается
> 2. Конечно, да и вообще должно быть больше трафика, а то слишком просто ездить
> 3. Трасса фиксирована местом старта, остальное можно повыбирать
> 4. Да, можно и через меню
> 5. Можно и 16
>
> можно все 6 за ночь сделать, чтобы одиночка и мультиплеер были одним и тем же по большей части

And at 00:44:

> Надо ещё механику спонтанных погонь поменять, чтобы когда ты обогнал надо было ещё оторваться от противника, и надо чтобы прям сложно было

So: a race goes on when its leader leaves, and the next one leads (1). Traffic stays during races, and there is more of it everywhere (2). The place decides the route; the leader chooses laps, number of cars and the moment (3). A map is left by highway and from the menu (4). 16 people on a server (5). After passing a street racer one has to shake them off as well, and that is meant to be really hard.

## What came of it
| Step | Built | Tried with |
|---|---|---|
| Gatherings | 10 places on three maps, lads by a fire, honk to join, the leader starts, bots up to four or more, results, races that cross | Scripted players over the real line, and computer drivers on all ten routes |
| All maps on one server | `Room` for each map, one person moves alone, 16 people | 16 pretend players on one map: 7 to 12% of a core here. Changing maps during somebody else's race |
| World map | The eye rises from the car until all maps are seen; also where the game begins, and where one sees who is where on a server | The whole flight on each map |
| Highways | 7 out of the 1905 map, 4 out of Rublyovka, 4 out of the invented town | Every one: out, up, back in, and from map to map |
| Alone | The same server code inside the game, without a line | Every test of free roam runs that way |
| Traffic | 32, 26 and 20 cars around each player (14, 10 and 9 before) | No queue that does not dissolve, in 4 minutes of driving on each map |
| Chases | After passing, the racer hunts you, until you have been 110 m ahead for 12 s | Scripted drivers with three cars, 45 chases each: the good one wins 23, the average one 12 |

**Not tried:** people, a real line between countries, a Mac, a Steam Deck, and the rented server, which still runs the version before (protocol 3). It needs the new one before any of this works there, and then everybody needs new packages.

## Only free roam (2027-01-01, in the afternoon)
> Надо убрать все режимы, кроме одиночного и мультиплеера, всё остальное должно быть внутри фри роума. Т.е. в меню должен быть фри роум, внутри которого можно выбрать машину, и в целом всё

Night race, rally stage, drift contest and the errand left the menu and became kinds of gathering, and the car is changed from the pause menu, alone and among friends. Why it is done this way: [decision 0006](decisions/0006-free-roam-is-the-game.md). Where things are now:

| Before, in the menu | Now |
|---|---|
| Night race | The lads of "Северное кольцо" in the invented town, and of "Рублёвское кольцо" on Rublyovka: the same way and the same best times |
| Rally stage | By the forest road in the invented town. Up to 16 at once, each starts 15 s after the one before |
| Drift contest | At the supermarket car park in the invented town. All who are in it slide at the same time |
| Errand "Покормить Серёгиных котанов" | One lone figure by the yard on the 1905 map |
| Car | Pause, "Car" |

**Not tried:** people, and two real computers.

## What was there, and what was missing (the study, 2026-12-31)

| Wanted | There already | Missing |
|---|---|---|
| All maps on one server | Three maps. A server holds one, and a change of map takes everybody along | Rooms: one for each map, and a message that moves one player |
| Who is where | The lobby lists each server with its map and players | The same for each map of one server |
| World map | Every map can be drawn from above (`menu/town_map.gd`) | The page itself, small pictures of maps that are not loaded, the flight up and down |
| Highways into nothing | Big roads reach the rim in three places on the 1905 map and in three on Rublyovka. There they turn back in a loop, or simply end. The invented town has none | The roads beyond, on all maps. Invented ones for the town |
| Loading out of sight | A loading bar. Here a map takes 4 s (town), 10 s (1905) and 18 s (Rublyovka), and the picture stands still for up to 3.8 s of it | Loading in small pieces, or the flight stutters |
| Lads at the roadside | The horn reaches the server, and five street racers answer it (`town/racers.gd`) | People standing there, places for them, the gathering |
| Races | One race route on each map, progress along a route, results, bots that overtake (`town/rival.gd`) | Races online: there is only free roam so far. The rules and the display are one piece (`events/town_event.gd`) and have to be parted |
| Bots online | The server drives its five street racers and everybody sees them | The same for bots. Numbers on the wire allow 11 more cars, so 3 races with 3 bots each at the same time; for more, the protocol changes |
| Alone | Free roam and events without a server, with the same simulation. "Open one here" starts a local server | Going through that server by itself |

## Can one server hold all maps?
**Yes.** Tried on 2026-12-31 with a throwaway script: three copies of the server's code in one program, one for each map, nothing changed in the game. Eight pretend players on each map, 24 in all, on this Linux computer (i5-13600KF), all on one machine without a real line in between.

| | |
|---|---|
| Memory, all three maps in one program | 947 MB, with and without players |
| The same as three programs | 1570 MB (508 + 417 + 641) |
| Nobody there | 0.3% of one core |
| 24 players on three maps | 24% of one core. No picture of the server took longer than 19 ms |
| To the players | 70 to 87 KB/s for each map with 8 people: about 230 KB/s in all, 0.6 TB if it went on for a whole month |
| Each player | 9 to 10 KB/s in, 0.7 KB/s out, as today |
| A race with 3 bots | 2 to 2.5% of a core on top, 6 to 7% with 9 bots |
| Working out the bots' line for a route | 0.1 s (2 km), 0.5 s (9 km), 1.7 s (20 km). It can be done in small pieces, and has to be, or everybody waits |

**An empty map need not run.** The server already works out nothing while nobody is on it; it only keeps the map in memory, and goes on when somebody comes.

**The rented server** (one core, 4 GB) should be able to do it, but this was not tried there. With 8 players on one map it needed 8% of its core in the version of 2026-12-25, where the owner's Mac needed 7%. The service may use 1500 MB (`MemoryMax`), enough for these three maps and perhaps two more. Rublyovka alone takes 17 s to load there, so everything is loaded once when it starts. After that nobody waits for a change of map any more, as they do today.

One program or one for each map: [decision 0005](decisions/0005-one-server-all-maps.md).

## Alone
The same system, without the internet. [Decision 0002](decisions/0002-multiplayer.md) says so already: alone, the game plays on a server of its own on the same computer. It would hold only the map one is on and fetch another while one looks at the world map, so it costs about 420 to 640 MB more memory. Not tried on a Steam Deck.

Until that step the races need no second version: they are written like the street racers, which run in the simulation itself, on a server and alone alike.

## The steps as they were planned

0. **The server update that is waiting** (friends see the Öre and the toys). By itself and first, once the owner says yes: it is finished, old and new games get along with it, and there is a way back. The steps below change the protocol and need new packages for everybody anyway. If the owner would rather hand out packages only once, it goes along with step 1.
1. **One gathering on each map.** Lads at the roadside by the start of the race that is there, honk to join, the leader starts, checkpoints only for those who race, bots up to four, results. With friends and alone. *Start here:* it is the most fun, the owner has wanted to race with family since 2026-12-25, and it needs neither highways nor a world map.
2. **Several gatherings,** new routes, races that cross each other.
3. **All maps on one server.** At first with a plain list in the pause menu: map, how many people, go there. Only you go.
4. **The world map** in place of that list, with the flight up and down and loading behind it. The game begins there.
5. **Highways** out of every map that lead up to it.
6. **Alone on a server of one's own,** so that both are truly one game.

The hard parts are 4 (loading without a stutter) and 1 (a race that everybody sees the same way). The highways are mostly work on the maps, and a changed map needs new packages and a new server.

## The five questions
Answered above. What we would have done:
1. **The leader drives away or the line breaks.** Whoever came second leads. A race that is under way goes on.
2. **Traffic during a race.** It stays, because others drive in the same streets.
3. **What the leader chooses.** Only when it starts, or the route and laps too? And may there be bots beyond the four?
4. **Leaving a map.** Only by highway, or from the pause menu as well? We would allow both.
5. **How many people on the server at once.** 8 today, for one map. We would try 16 for all maps together.

## Smaller things that the study noted
- Bots get the engine of whoever they race against now (`NightRace`). With several people in different cars that needs a rule.
- The street racers of free roam stay away during an event today. On a shared map they cannot; they have to keep out of the way of a gathering, or join it.
- One horn, two meanings: near the lads it means "I am in", elsewhere it calls a street racer.
- The pause menu stops the world when one is alone. With a server of one's own it does not by itself.
- Everything about checkpoints and arrows exists only on the screens of those who race.
