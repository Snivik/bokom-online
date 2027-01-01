# Parts of the Амбар Tvåa

Metres in the model: the nose points along +Y, right is +X, up is +Z, and y = 0 lies midway between the axles. Programs: `tools/car/models/2102/`.

**It is the Öre with another tail.** Everything up to the rear doors, the floor, axles, engine, cabin, dashboard and wheels come from `tools/car/models/2101/`. `estate.py`, `body.py` and `panels.py` put their own lines, surfaces and sheets in the place of the saloon's before its other programs are read, and `car.py` exchanges the parts at the back. A change to the saloon's front half changes the estate too.

## What is ours
| Part | Where it comes from |
|---|---|
| Length 3.96, roof, long side window, upright tail | measured lengths of the estate and photos to look at (`photos.json`) |
| Pylon lamps, barn doors with an X, grille | the owner's drawings of 2027-01-01. No such car exists, so nothing can be compared with a photo |
| How far the door is from the corner, the slant of the tail, hinges, lock plate | guesses that follow the drawing and have to let the door swing |
| Depth of the doors, 24 mm, and everything inside them | guess |
| Load floor, lining, junk, rack and sledge | ours, as anybody's shed |

## Measures
- Pylon: z 0.604 to 1.300. From below: reversing to 0.676, brake to 0.757, tail to 0.838, turn to 0.922, and tail again to the top. 7.8 mm from the door, 68 mm inside the widest place, 4.9 mm ahead of the rearmost one.
- Doors turn about x 0.598, y -2.040 and open to 100° without touching anything. `check.py` measures all of this.
- Boards at 0.566, level with the sill.
- The plate hangs under the bumper: upper edge 0.489, lower 0.377, y -2.101.

## Origin in the game
The estate is 8 cm shorter than the Öre, but takes its origin (`MIDDLE` in `car.py`), so eyes, hands, dials, lamps and people fit without numbers of their own. Only its tail, plates, rear windows and weight stand in `CarKit.KINDS`.

## Known faults
- The doors open in the model only. In the game they stay shut. **Idea for later, not wanted now (2027-01-01):** rear doors that open in the game. The model is ready for it: each leaf turns about its hinges to 100° without touching anything.
- The glass beside the load is bent both ways, which a real glass works would not like.

## How it drives
0 to 60 km/h in 4.1 s and 145 km/h at most on asphalt, where the Öre needs 3.9 s and does 150. The rally takes the computer's driver 253 s and 251 s. Racers on the roadside, an average driver: of the 15 chases in `racers_test.gd` the estate happens to win 6, and of 45 others 11, where the Öre won 16 (2027-01-01). So it is the harder car, and the test lets it have 6.

## Frame rate
1920 × 1080, the two cars in turn, on a computer that others were using: avenue 82 to 83 frames with the estate and 84 with the Öre, map `estate` 96 to 97 and 97 (2027-01-01). An earlier 42 was other programs' load: measured alone, one after the other, such numbers mean nothing here.
