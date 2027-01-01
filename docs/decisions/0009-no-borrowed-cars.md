# 0009: No borrowed cars

**Status:** what (points 1 and 2) was asked for by the owner on 2027-01-01. How (points 3 to 6) is Claude's: Proposed.

## Decision
1. **No car in the game was made by somebody else.** The models of the VAZ-2101, 2105 and 2108 and the UAZ-452 and 469 are gone, with their licences. The owner: «К утру у нас не должно остаться "украденных" машин, все те, что нарушают копирайт, давай уберём» (by morning no "stolen" cars may be left; let us remove all that break copyright).
2. **The street is filled with generic cars:** a saloon, a crossover and a minivan, scattered at random in different colours. No single real car was the pattern for any of them. Special cars for races come later.
3. **A build with a foreign model is refused.** `tools/own_cars.sh` lists the folders that are ours by name, rather than looking for licences: a model that somebody forgot to credit has none.
4. **The Öre is the car of whoever brings none** or one that is gone. The network protocol stays at 5.
5. **Opponents are seen in our seven cars, and drive as before.** Race bots have the engine of the people in the race and the racers of the town that of whoever chases them, so the change of looks moved no balance.
6. **The numbers in `car_model.gd` stay those of the first car.** The forces of snow, bumps and banks were set for its weight, and every test without a car of its own counts on them.

## What it costs
- Öre and Tvåa are far more detailed than the cars they replace: a race with seven of them takes 0.7 ms longer to draw (3.67 against 2.94 ms, RTX 3060 Ti, 1920x1080), and ten street cars round a player at a junction 0.5 ms (4.06 against 3.57 ms).
- On the maps, old and new by turns on a quiet machine: the estate gained 1 to 8 %, Rublyovka is level (within 2 %, the forest 4 % better), and the cats map is level in five places and loses about 3 fps in two, the yard (67.6 to 64.3) and the tunnel (68.4 to 65.7).
- **The old models are still in the history of git, and in the packages up to 0.2.0.** Nothing was rewritten. Two of the five were under CC BY-NC, which allows passing them on for free with their credits, and those stood in the versions that had the models.
