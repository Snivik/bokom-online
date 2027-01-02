# 0011: Motorcades guard one car, and can be beaten

**Status:** Proposed (Claude, 2027-01-01). What they should do is the owner's: drive fast, sound like the police, not let you pass, shield the car they guard, squeeze, quack and ram.

## Decision
1. **One car is guarded, the rest serve it.** Whoever comes close gets noise first, then a guard in front of them and one beside them, then a ram that announces itself for three quarters of a second. Who falls back is left alone.
2. **It can be won.** A guard sees late, moves sideways more slowly than a nimble car, and is out of it for a while after a miss or a hard knock. Whoever gets past the guarded car is saluted and left alone for 40 s.
3. **Ordinary physics and damage.** No arrest, no explosion, no fail screen.
4. **The server decides.** Players are only told each car's mood, in three bits that were free. The protocol stays 5.
5. **Our own cars in the domestic manner:** square limousine with a barn for a radiator, black boxes with steel beams, patrol cars of a service called Кряква that say КРЯ. No real badges, emblems, liveries or flags (`docs/cars/escorts/design.md`).
6. **Sounds made by code** from measurements (`docs/research/sirens.md`), no recordings in the game.

## What it costs
- `SWERVES`, `LATE`, `SWINGS_OUT` and `RESTS` in `motorcade.gd` decide whether it is a contest or a wall. Measure with `tools/motorcade.py` after touching them: the average of six runs still moves a lot. Counted on 2027-01-02 for a good driver, five cars, no traffic, 24 runs each: the first version let 9 of 24 past within 90 s, today's 5 of 24. An earlier "5 of 6" was luck. `MERCY` at the head of `motorcade.gd` changes that in one number: 0.5 lets 12 of 24 past, 1 lets 19. It stays 0 until the owner has played.
- Sizes of the cars count too: wider guards close gaps that narrow ones leave open.
