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

## Frame rate
**The main column does not count.** All these runs forgot `--car=`. A bench then takes the first car of the list: the old 2105 with 26,000 triangles on main, the Öre with 660,000 in the other two versions (found by the session of the street cars on 2027-01-02). "Street cars" and "with motorcades" both drove the Öre, so those two columns can be compared, and say what the motorcades' work costs: nothing measurable, unless one is right ahead. Always pass `--car=ore` to every version.

**Against main in the same car**, measured by the session of the street cars on a quiet computer on 2027-01-02 (their branch at 3aa3c9e, without the motorcades' work):

| Öre in both | main (ee0981d) | street cars |
|---|---|---|
| cats, pictures a second over all places | 74.2 | 74.1 |
| Rublyovka | 82.4 | 83.4 |
| estate | 102.6 | 105.6 |
| halfway along the motorcades' road, no motorcade: graphics card | 9.27 ms | 9.26 ms |

On that stretch main with the 2105 takes 7.65 ms, so the 1.6 ms in the table further down are the player's own car.

Measured on 2027-01-02 on a quiet computer (RTX 3060 Ti, 1920x1080, `--bench=3`), three versions by turns, the middle of four rounds. Pictures a second on average, the slowest 1% in brackets. "Street cars" is bb610d5: everything but the motorcades' own work.

| Rublyovka | main, in the 2105 | street cars | with motorcades |
|---|---|---|---|
| junction | 65 (57) | 71 (68) | 71 (69) |
| village | 72 (57) | 95 (90) | 95 (90) |
| gate | 76 (59) | 91 (85) | 91 (89) |
| forest | 93 (78) | 110 (102) | 111 (105) |
| bridge | 76 (64) | 89 (84) | 91 (89) |
| station | 73 (64) | 70 (67) | 70 (68) |
| Marani | 71 (62) | 75 (73) | 75 (73) |

| Cats | main, in the 2105 | street cars | with motorcades |
|---|---|---|---|
| interchange | 61 (51) | 88 (80) | 87 (72) |
| avenue | 55 (46) | 67 (66) | 67 (65) |
| yard | 60 (54) | 66 (65) | 66 (63) |
| tunnel | 59 (54) | 68 (66) | 68 (66) |
| Nordstar | 65 (58) | 81 (77) | 82 (78) |

Averages at one place differed by at most 6 between rounds. No motorcade comes into these pictures.

### A whole motorcade right ahead
Measured the same day with `tests/bench_motorcade.gd`, halfway along the motorcades' road, no ordinary traffic driving, three versions by turns, the middle of three rounds. Milliseconds of the graphics card for one picture; rounds differ by 0.04 at most.

| | main, in the 2105 | street cars | with motorcades |
|---|---|---|---|
| without a motorcade | 7.70 | 9.33 | 9.32 |
| close behind it | 8.69 (+0.99) | 10.65 (+1.32) | 10.92 (+1.60) |
| while it blocks | 8.96 (+1.26) | 11.01 (+1.68) | 11.39 (+2.07) |
| pictures a second: without, close, blocked | 89, 81, 81 | 80, 62, 61 | 84, 62, 60 |

- Five cars with lights and sirens cost about 2 ms, 0.4 more than the old motorcade in the same cabin (street cars' column). The processor needs 0.5 ms more to draw them, in every version.
- The 1.6 ms between main and the others without any motorcade are the other car (see above).
- **Do not trust the pictures a second of this bench.** In the heavier scenes of the two newer versions most pictures took exactly 16.7 ms, as if held to 60 a second, although v-sync is off, the game sets no limit and card and processor were done after 13 ms. What holds them is not found. Compare the milliseconds.
- The two older versions have no siren, horn or ram warning, and a second limousine where the newest has a guard.
