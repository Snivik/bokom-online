# 0006: Free roam is the game, and everything else is found in it

**Status:** Accepted, 2027-01-01: the first part is the owner's own instruction. How it is done below "What follows" was Claude's choice, and the owner has not judged it yet.

> Надо убрать все режимы, кроме одиночного и мультиплеера, всё остальное должно быть внутри фри роума. Т.е. в меню должен быть фри роум, внутри которого можно выбрать машину, и в целом всё

## Decision
The menu offers free roam, alone or with friends, and nothing else to play. Night race, rally stage, drift contest and errand are no modes any more. Whatever there is to do stands at the roadside as a gathering (`meets.json`), is begun by stopping and honking, and works alone and on a server with the same code. A new idea for something to play becomes a **kind** of gathering, not a line in the menu.

## What follows
- **Four kinds:** `race`, `rally`, `drift`, `errand`. Races have computer drivers. In the other three only people take part, as many as like to, each for themselves, with the locals' results in the same table. None is for one player only.
- **Races are judged by the server, the other three by each player's own game,** which then says the time or the points. The server only checks them against its clock. Among friends that is enough; for strangers who play for a ranking it would not be.
- **The car is changed from the pause menu, where one stands,** not in a garage: fewer clicks, and it works on every map. Not at speed, in the snow, in a chase or in the middle of an event, because that would be a way out of trouble. A garage can still come and call the same `change_car()`.
- **The world map stays the first thing after "Free roam".** It is one key more, but it is where one sees who is where.
- **Until somebody has been with the lads once, the phone draws the way to the nearest ones.** That is all there is of a tutorial.
- **Old best times stay** where the way is still the same. The race of the 1905 map began in a yard and was longer, so that time is kept in the file but shown nowhere.

## What it costs
- Protocol 5: older games and servers do not get along with it.
- The old night race had five opponents with chosen cars and skill. The gathering on the same ring has bots like every other, and the leader picks up to eight cars.
- The start out of a yard in single file is gone (it stays in the history, before this decision).
