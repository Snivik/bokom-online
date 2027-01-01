# Step 6: the check

By whoever did not build it. Machine, then photos, then the owner.

## The machine

```bash
node tools/car/inspect.mjs reference/cars/<id>/model/<id>.glb docs/cars/<id>/car.json more
```

It ends with "ok" or "FAIL" for each of these:

| It finds | How |
|---|---|
| pieces that float | no other piece within 2 mm |
| lamps that are not flush | the widest gap along the rim, over 3 mm |
| surfaces that will flicker | two faces within 0.4 mm of each other |
| faces inside out, light on the wrong side | neighbours and normals that disagree |
| a wrong size | against `size` in `car.json`, 1 to 1.5 % |
| wheels that wobble or do not stand | middle against origin, lowest points |
| a crooked body | the share of points with a twin on the other side |

For parts that move with the car's metal, `node tools/car/puzzle.mjs <car.glb> docs/cars/<id>/puzzle.json` comes next, and for the inside the list POKES of `look_inside.py`.

On a car made of real sheets it also names places nobody sees: welded flanges that lie on each other, a strip on the rubber it presses down. Read the list from the top, look at each place once, and write in `parts.md` which are meant.

The game's older, downloaded cars fail nearly all of them, so a FAIL is not by itself proof of an ugly car. For a car of our own there is no excuse for one. If something is right in spite of a complaint, make the checker cleverer rather than getting used to the red word, and add the case to `tools/car/car.test.mjs`.

**It does not see through gaps.** Open every door and the boot in a render and look at the edges: between the two sheets of a door one could see the inside of the metal, and no check had said so.

**What the owner laid down gets a check of its own.** "The lamp is not on the door, and nothing stands past the body" became `tools/car/models/2102/check.py`, which measures both and turns the doors until they touch something.

**It does not know what a car looks like.** A shoebox can pass.

## The photos

Render from the camera of each matched photo and look at both, then at one laid over the other, half and half and as outlines. In this order: outline, proportions, gaps and lines, lamps, details, surface. Write down where the outlines part by more than 1 % of the car's length, and send those back with the photo's number.

Then renders the photos cannot give:
- striped reflections over the whole body: no kinks, no dents,
- plain grey without materials: does it still look like this car?
- each lamp, handle, wheel, corner of glass from 30 cm,
- from the driver's seat, straight on and to each side,
- doors, bonnet and boot half open, wheels turned fully and pushed up by the whole travel: nothing passes through anything,
- at night in the game under a sodium lamp, beside the old car.

Ask of each picture: would somebody who owned one know which model and which years it is? What would they laugh about? Look at pictures at full size. On a small sheet everything looks good.

## Rounds

Each round has a list in `parts.md`: what is wrong, on which picture, against which photo. Three rounds at least. Stop when a round finds only things you would not notice from the kerb, and say in the hand-over what those are.

## The owner

Show six pictures at most: the corner from the front, the side, the corner from the back, the dials, the view from the seat, and one at night in the game. Beside each the photo it follows. Ask one question: what is wrong with it?

The checker is made for parts of a car's size. A coin with 333 000 triangles kept it busy for minutes: if it does not end, some small part has far too many, and that is the finding.
