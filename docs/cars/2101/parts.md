# Parts of the 21011

Millimetres unless it says otherwise. The nose points along +Y, right is +X, up is +Z. The ground is 0 and y = 0 lies midway between the axles, so the front axle is at +1212 and the rear one at -1212.

**The car that is in the game is described under "From parts" and "The inside".** Everything before that is about the first model, one skin fitted to photos. Its measures are still true and worth reading. Its programs (`skin.py`, `body/`, `parts/`) are no longer in the repository; they lie in `reference/cars/2101/first_model/` on the owner's computer.

## The skin (stages 1 to 4, 2026-12-30)
**Approved by the owner on 2026-12-30: "The shape stays."** Cut it, but do not reshape it.

Program: `tools/car/models/2101/skin.py`, with the shape in `tools/car/models/2101/body/`. The photos show thirteen different cars.

    blender -b --factory-startup -P tools/car/models/2101/skin.py -- reference/cars/2101/model quick
    blender -b --factory-startup -P tools/car/models/2101/skin.py -- reference/cars/2101/model check p196 p353
    blender -b --factory-startup -P tools/car/models/2101/skin.py -- reference/cars/2101/model stripes
    blender -b --factory-startup -P tools/car/models/2101/skin.py -- reference/cars/2101/model boxes

### How it is made
Each side of the body is one smooth sheet of a few numbers, and roundings of a known size join the sheets (`shape.py`). The numbers were found by laying all sheets on the outlines, lines and points of the photos at once, by least squares. After that a few were set by hand, see the rounds below. The scripts of that fit were throwaway work and are not in the repository; the cameras, outlines and results are (`photos.json`, `numbers.json`). To change something, change a number and run `check`.

### Measures
| y | -2100 | -1900 | -1600 | -1200 | -800 | -400 | 0 | 400 | 800 | 1200 | 1500 | 1700 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| shoulder, height | 888 | 907 | 923 | 923 | 916 | 909 | 902 | 894 | 882 | 864 | 834 | 798 |
| shoulder, half width | 704 | 722 | 739 | 749 | 762 | 773 | 777 | 778 | 776 | 768 | 751 | 731 |
| crease, height | 601 | 603 | 605 | 602 | 596 | 589 | 582 | 572 | 562 | 557 | 553 | 550 |
| crease, half width | 701 | 719 | 745 | 775 | 796 | 805 | 806 | 805 | 800 | 786 | 756 | 728 |
| bonnet and boot, middle | 928 | 946 | 982 | | | | | | | 922 | 879 | 838 |

- Skin without bumpers: 3910 long (y -2172 to 1739), 1613 wide.
- Front corner: seen from above it is a rounding of about 35 beside the headlamp and 85 below it (`corner` and `corner_low` in `numbers.json`, times 0.57).
- Creases in the bonnet: from y 885 to about 1610, 318 from the middle at the screen and 292 in front. In the boot lid: from y -1585 to about -2065, 277 and 305 from the middle. Read off p019, p353, p198 and p018, p131 through their cameras; the photos agree within about 20, the left and right side of the boot within 40.
- Roof: 1425 at y -1000, 1452 at -500, 1446 at 0, 1417 at 300. The sure number is 1440 without a load, so the roof is 12 too high or the car of p196 stands that much higher.
- Wheel openings: front y 818 to 1526, top 660; rear y -1558 to -882, top 638. The rounding of the lip is 10, the flare round it 9 and 12 high.
- Lower edge behind the rear wheel: about 350 to 365, all the way round. p195 wants it 10 higher, p018 and p020 5 lower. What hangs lower on p196 and p195 is the well of the spare wheel. It belongs to the floor, stage 7.
- Front window y -184 to 591, z 966 to 1334. Rear window y -1063 to -246, z 973 to 1336.
- Screens: half width 711 in front, 676 behind, to the outer edge of the rubber. The opening is 10 smaller all round.
- Lower edge of the bonnet 790 in the middle and 784 at the lamps, of the boot lid 833 and 824.

### Read off for the next stage
The first readings. What was built stands in the tables of stage 6.
- Doors, bonnet, boot lid and fuel flap: lines in `numbers.json`. The flap is on the right.
- Headlamp: middle x 589, z 665; ring 112 in radius. Read off p353 and p198.
- Grille: x up to 485, z 564 to 770. Turn lamps: x 524 to 640, z 487 to 541.
- Four slots: z 468 to 493, x 19 to 195 and 227 to 404 on both sides. Found by crossing the rays of p353, p376, p378 and p019 in space, which miss each other by 1 to 4. The first reading, z 447 to 478, was wrong: it laid the rays on the skin, which lies 12 to 36 behind the real metal there (see "The panel under the grille").
- Tail lamps: x 377 to 661, z 702 to 784. Vents: y -1105 to -1283, z 1009 to 1082.
- Slots in the bonnet: two fields, x 60 to 270 on both sides, y 915 to 1000. Read off p019 and p353.
- Handles: y -27 to -205 at z 845, y -896 to -1074 at z 857. Side turn lamp: y 1609, z 757. Boot lock: z 883.

### How far off
Outline of the finished mesh against the outline read off the photo, 60 places along each line. "Points" says how far the camera of the photo puts the known points beside themselves, so nothing below that can be trusted.

| photo | from | points, dots | points, mm | outline, middle value | outline, rms | nine tenths within | most | worst line |
|---|---|---|---|---|---|---|---|---|
| p196 | side | 1.5 | 5.5 | 3.0 | 4.9 | 8.4 | 18.1 | screen edge, 6.5 |
| p195 | front left, 2101 | 1.9 | 6.7 | 4.3 | 7.0 | 10.8 | 22.9 | panel low, 11.5 |
| p353 | front right, sharpest | 5.0 | 4.7 | 1.5 | 3.9 | 6.8 | 16.3 | tail, 5.1 |
| p131 | rear left | 3.9 | 6.3 | 3.3 | 5.1 | 8.7 | 13.9 | roof, 6.5 |
| p198 | front | 4.0 | 8.1 | 2.6 | 4.8 | 8.4 | 12.6 | chin, 8.1 |
| p209 | rear | 3.1 | 5.6 | 1.6 | 3.3 | 4.9 | 15.8 | rear left, 4.5 |
| p357 | rear | 1.6 | 4.1 | 1.7 | 4.2 | 7.3 | 16.1 | corner right, 5.3 |
| p356 | front | 4.1 | 10.6 | 2.9 | 3.8 | 6.1 | 11.7 | roof, 5.1 |
| p018 | rear left | 2.5 | 4.4 | 3.0 | 4.8 | 8.2 | 13.6 | panel low, 5.8 |
| p020 | front left | 2.7 | 5.6 | 2.6 | 5.1 | 10.1 | 14.1 | rear low, 7.3 |
| p140 | rear right | 3.1 | 6.4 | 3.0 | 5.4 | 7.3 | 23.3 | boot, 7.3 |
| p358 | front, rally car | 7.4 | 4.9 | 2.0 | 5.0 | 9.8 | 15.0 | far side, 7.8 |

All twelve together: about 4.7 rms. This flatters a little: the cameras were found on the same photos, the distance is to the nearest edge, and three lines are left out. They are the chin of p358 (torn, 23 off), the lower rear edge of p357 (the guessed floor shows below it, 41 off) and the part of the lower edge on p196 and p195 where the well of the spare wheel hangs.

p019 was used for its points only. p355 shows a toy, not a car, and was not used.

### Rounds
1. Boxes, then the sheets from hand-read outlines. The shoulder was a rounding; on the photos it is a crisp line that runs down into the corners.
2. The shoulder waved at the rear door: fewer numbers along the car. The lips of bonnet and boot lid, the gutter and the set-back door frames came in. The field pressed into the nose looked like a tray and went out.
3. Wheel lips were ragged: they are strips of their own now.
4. Behind the rear wheel the skin hung 40 too low, because the well of the spare wheel had been read as its edge. The chin was 6 too far back and came forward by 4.
5. A second look, at what outlines do not show. The curved rise across the bonnet was a reflection and went out. The creases in both lids ran only a third of their way. The front corners were folds of 20 instead of roundings, and this was also why p196 wanted the nose further forward than the photos from the corners did: with the right rounding both agree, 12 further forward.

Still uneven in the stripes: the small patch between headlamp, turn lamp and bumper, where the corner changes its radius. Lamps and bumper cover most of it now.

### Guessed
- How deep the shallow fields in bonnet, boot lid and tail are: 3 to 6, and that their middle is the higher part. On the photos one sees only that they are there.
- How far the panels sit back behind the lids: 10 in front, 7 behind. How far the door frames sit back behind the gutter: 12.
- The nose and the tail behind the bumpers, which hide them on all photos but p358, where they are bent.
- The floor and the wheelhouses. They only close the holes. From about 20 degrees of steering the front wheel touches this floor, so stage 7 has to shape it.

### What changed in the metal after the approval
On 2026-12-30 the owner allowed the band under the grille to come forward ("Yes, bring it forward"), and later the same day said that they judge the end result in the game and that we should use our own judgement until then. So the shape may be corrected where several photos show that it is wrong, and each correction is written down here. The rear is settled: the owner likes its slant better than the real one, and the fin and the lamp in it follow a sketch of the owner. So nothing behind the rear wheels is brought closer to the photos.

How far the metal moved, at 588 000 places near the approved skin, minus is further out: nose -35.9 to +42.5, handle hollows 0 to 12.5 deep, fin and tail lamp -29.8 to +2.8, everywhere else -0.01 to +0.04.

**The nose round the grille** (`face` in `body/shape.py`; x under 620, z 400 to 790).
- The band under the grille comes forward by up to 36. The first skin had it too far back, because the bumper hides its lower part and the rays had been laid on the skin instead of being crossed in space. Crossed from p353, p376, p378 and p019, the upper edge of the slots (z 492) lies at y 1702 near the middle and 1681 at x 403, the lower one (z 468) at 1697 and 1672. The band is furthest forward at z 510: 1709 / 1701 / 1687 at x 0 / 194 / 403.
- Between grille and headlamp the metal lies back by up to 43. p019 and p376 crossed put its edge at the grille, at the height of the lamp, at x 460, y 1686 (3.5 apart); the first skin had 1722 there. It stood in front of the chrome ring, and from the corner a broad painted strip showed that no photo has.
- The edge of the band turns up between the foot of the grille and the ring, as on p356.

**The hollows behind the door handles** (`dish`): 58 in radius, 12 deep, only their lower part. Middles at y -112, z 856 and y -962, z 863, read off p353.

**The fin** (`fin_top`, `Body.fin`; x over 590, z over 660, y behind -1500). The top line of the wing runs straight on to its end and drops upright there, where the shoulder of the real car falls away and rounds in. The line is within 1.6 of a straight one from y -1500 on, the flank goes out by up to 1.5 and in by up to 2.0.

### Room for the wheels
The 582 tyre with its middle at z 279: 42 to the front arch and 52 to the rear one. Steered, the front keeps 36, and with 50 of bump 20. The owner wants the car a little lower. 15 lower still leaves 27 in front at rest; 25 lower leaves 17, and then the tyre meets the arch on the first real bump. So how low is decided together with the springs, not before.

## The cut metal (stage 5)
Program: `tools/car/models/2101/parts/metal.py`. It lays the approved skin with a wider net, finer where a line bends, cuts it, puts every new corner back onto the function and folds the edges in by 24. Seen through a gap there is dark metal behind it.
- Gaps 4 wide, edges rounded by 2. The lid of the bonnet hangs over the panel with its lower edge.
- Under the gutter the opening for the doors lies 4 inside the edge of the roof, and the doors 6 further in, so that the gutter throws its shadow on the gap.

- The net has edges along the lines where the metal bends (`creases`): the foot of the cabin, the pillars beside the screens, the flares of the wheels, the hollows of the handles. Without them the shine frays there, and finer faces alone do not cure it.
- Behind the gap between the doors stands a dark pillar. Without it one looks straight through the car there.
- Of the painted corners that face like the skin, 99 of 100 lie on it to 0.001. The others are folded edges, up to 24 deep.

Where a folded edge would cross itself in a sharp corner, its corners meet instead. At the windscreen pillar the edge of the door opening folds in by 9 and not by 24: the pillar is too narrow, and the edge would come out in the opening of the windscreen.

## The front (stage 6)
Program: `tools/car/models/2101/parts/front.py`. Photos: p353 and p019 through their cameras, p376, p378 and p356 to check, p326 for the headlamp, p358 for the metal behind the bumper.

| Part | Measures | From |
|---|---|---|
| Headlamp | middle x 589, z 667. Ring 113 in radius, a funnel: its lip at y about 1713, the glass 86 in radius and 18 deeper, a dark gap of 2 round it. Ring and glass lean forward by 6 degrees at the top and 1 at the inner side | fitted to 60 places on p353, p019 and p376 at once: 1.2 to 4.7 rms |
| Turn lamp | glass x 529 to 639, z 489 to 540, its face at y 1698 to 1695; dull grey foot out to the slanting metal | p353, p019 |
| Side lamp | y 1609, z 758; cone 36 across, cap 28, 13 high with a flat step | p353, p019, p326 |
| Grille | seven slats every 25 from z 586 to 737, faces 9 high. y = 1702.5 - 134 x² + 0.166 (z - 563), x in metres: only on this plane do p353, p019 and p376 agree on the heights, within 2. 19 uprights every 49.7, thin and set back behind the slats. A frame goes round once, 11 broad above, 13 below and round the lower corners, 3 beside the lamp, where it follows a bow of 130 | p353, p019, p376 |
| Badge | middle z 673, its face at y 1735, 21 before the slats, leaning 5 degrees. The slats end at its sides | p353 says y 1726 and 1.6 degrees, p019 y 1736 and 10 |
| Slots | see above; their edge is thin sheet, nothing red shows in them | p353, p019 |
| Bumper | blade z 392 to 480, round above. Rubber z 404 to 435, 17 proud, its face at y 1797 in the middle | p353, p019 for the bow, the length of 4043 for how far out |
| Plate | 520 x 112, upper edge under the rubber at y 1792, lower edge 36 further back | p353, p019 |

Rounds at the front: 1. Bumper and lamps against p353 and p019. 2. Slats showed their thin edge, because a section was drawn the wrong way round. 3. Grille forward by 11.5 and with a real frame, metal back beside the lamp, ring as a funnel, badge out. 4. The corner of the grille and the band, until p353, p356 and p019 agreed.

Guessed at the front:
- How far out the bumper stands. The two photos differ by 40, because p353's has been pushed in. It stands so that the whole car becomes 4043 long.
- Bowl, bulb and the cap before it: from p326 by eye. The holders of the bumper and the straps of the plate: no photo shows them.
- The quilt: nearly black with dirt since 2027-01-01, sewn in diamonds of 90. Paler, its diamonds made a lattice of the slats before it. No photo has one.

## The rear (stage 6)
Program: `tools/car/models/2101/parts/rear.py`, and `bumpers.py` for what both ends share. Photos: p364, p131, p140, p018, p357 and p209 through their cameras. The camera of p364 was found from known places on the skin (`parts/photos.json`): 7.8 dots or 5.0 mm rms.

| Part | Measures | From |
|---|---|---|
| Tail lamp | one L in one frame (`SHAPE` in `rear.py`): x 379 to 684, z 704 to 786, its outer end up to z 908 and 18 wide at the tip, inner corner rounded by 35. Its face at y -2162 to -2157, the glass 12 before it. Red up to z 792, amber above. The red is cut at z 740: above tail, below brake. Reflector 55 x 55 in the red, middle x 533 | place, height and frame from p131, p018, p209, p357 crossed, 1 to 12; the form from the sketch |
| Reversing lamp | right only, x 446 to 588, z 615 to 679 | p364, p131, p140, p357, 5 to 14 |
| Name | Амбар in bent wire, 53 high, where others have theirs: x -443, z 653 | p364, p131 |
| Plate | 520 x 112, z 679 to 791, y -2167, in a thin frame | p364, p131, p140 |
| Bumper | blade z 492 to 566, rubber z 516 to 548, its face at y -2246 in the middle, tips at x 785, y -2004 | p131, p018, p357, the length of 4043 |
| Lamp of the plate | on the bumper, 122 x 58 | p364, p131 |
| Boot lock | z 880, 27 across, 14 out. Beside it the worn öre at x 64, 17 degrees askew, over the hole of an older lock | p364, p140; the coin is the owner's wish |
| Vents | in the rear pillars, y -1075 to -1272, z 1010 to 1076, fifteen blades | p131, p018, p357, p364 |
| Fuel flap | right only, y -1638 to -1482, z 780 to 894, hollow for a finger at z 837 | p140 |
| Exhaust | ends at x 256, y -2198, z 352 | p364, p131, p357, only 9 to 25 |

**Our own invention, do not correct it by the photos:** fin and tail lamp. The owner drew them in a sketch on 2026-12-30, saw them built and settled them. What has to stay: the straight line of the wing, the upright end, one lamp with its frame visible all round, red across the panel and amber where it runs up into the fin. On the real car the lamp is a flat box with amber outside.

Guessed at the rear: the pattern of the glass, pyramids of 6.8 x 3.2; bulbs and reflector behind it; the holders of the bumper, two blocks between blade and metal; the tray behind the flap; the pipe before its end.

## Sides, roof and glass (stage 6)
Program: `tools/car/models/2101/parts/sides.py`. Photos: p353, p364, p019, p196 and p131 through their cameras, p022 to look at.

| Part | Measures | From |
|---|---|---|
| Handles | front y -186 to -18, z 826 to 872; rear y -1073 to -891, z 824 to 875. A bright visor, below it the flap one lifts, a square end behind. Lock only in front: y -179, z 845 | p353, p364 |
| Strip at the windows | about 13 high, along the lower edge of the windows | p353, p364 |
| Uprights of the quarter windows | front y 306 to 325, rear y -830 to -805, 13 wide | p353, p364, p196 |
| Gutter | about 10 wide along the edge of the roof. At the foot of the front pillar it bends forwards with the gap of the door and ends at y 657, z 910, where that opens | p353, p019 |
| Strip at the foot of the rear pillar | y -1370 to -1090, z 962 to 971 | p364, p131 |
| Screens | rubber 0 to 8 inside the outer edge, bright strip 8 to 16, rubber again to 24 | p019, p364; p353 has lost its strip |
| Wipers | they turn at x 126, y 844 and x -368, y 817 | p353, p019 |
| Washer jets | x 233 on both sides, y 845, z 965 | p353, p019 |
| Slots in the bonnet | x 60 to 276 on both sides, y 905 to 985, fifteen each, every 14 | p353, p019 |
| Aerial | foot x -730, y 818, z 911, tip at z 1874 | p353 |
| Mirror | left only. x -697 to -854, z 967 to 1048, y about 475; foot y 533, z 915 | p364, p019, and p353 for the form |
| Strip on the sill | z 372 at y -816, 330 at y 755, about 17 high | p353, p196 |
| Mud flaps | front y 800, x 525 to 752, z 165 to 430; rear y -1580, x 505 to 738, z 185 to 420 | p353, p364, p196 |

Behind the glass there is only a dark lining, so that nobody looks into an empty shell. It goes when the cabin comes.

Rounds at the sides: 1. Handles, strips and glass against p353 and p364; gutter and rubber flew off at the pillars, because their lines had been laid straight back and not along the metal. 2. Crumpled shine under the windscreen, frayed hollows and arches: edges along the bends. Glass too milky. 3. The gutter ended 25 too early and stood open; light through the gap between the doors.

Guessed at the sides:
- The mirror. The photos show different cars, and their rays miss each other by 9 to 25. It is a middle.
- How far handles and strips stand out: by eye.
- The aerial's length: it leaves the picture. The mud flaps' thickness and the irons that hold them.
- Glass: a dark green tint by eye. The game puts its own there.

## The wheels
`parts/wheels.py` puts the wheel of `wheel.py` on the car four times as one shared mesh of 32 966 triangles, in the plain paints of the car. Bare steel, the owner's choice.

## The whole car
`car.py`, 493 319 triangles, of which the wheels take 131 864. `docs/cars/2101/brief.md` allows 500 000 for the outside. The cabin gets an allowance of its own. The outside was accepted on 2026-12-30, with the place of the mirror, the bright wiper arms and the ridge of the bonnet as they are.

The checker looks for a lamp's edge in 24 directions with a sample every 4. On the narrow tail lamp a direction can miss the edge and report a gap of 3 to 12 that is not there; measured, the glass stands 1.1 from its frame all round. So the number of points along the edge of each glass (`glass` in `rear.py`) is chosen so that every direction finds it.

Still open:
- The shine on top of the rear wing and on the shoulder of the front one waves a little in low light, over a few centimetres.
- The metal between headlamp ring and the lower corner of the grille is crumpled in the shine, about 20 across.
- The ribs of the tail lamp got hard edges last, because their soft ends showed as a row of teeth in low sun. Outline and frame are the settled ones, but the glass now looks finely ribbed, and the owner has not seen that yet. `close_tail_lamp.jpg` shows it; `rear.jpg` and `car_all.jpg` were taken before.
- Building the car takes about a minute, and up to 98 seconds with other builds beside it. The test stops a build after 90 seconds, so it wants a quiet computer.
- In sunlight thin red lines show in the dark lining at the rear pillars: painted edges behind it. The cabin will cover them.

## From parts
Stage A of the second round, 2026-12-30: which parts there are, and the lines they share. No metal yet.

- `docs/cars/2101/puzzle.json`: 100 entries, 154 parts with both sides. Beside the fields the brief asks for, `edges` names the lines of the skeleton that a part ends at or carries, `one_side` marks what is no mirror image, `root` what the checker need not see held. `node tools/car/puzzle.mjs` finds the list complete in itself.
- `tools/car/models/2101/skeleton.py`: 43 lines of the right side, each with a sentence in `LINES` and its few numbers in `NUMBERS`.
- `skeleton_dots.json`: 7600 dots of edges, read off fifteen photos. `skeleton_check.py` prints the table below and draws `reference/cars/2101/renders/skeleton.jpg`.

**How the lines were found.** Each is a simple shape: ends and a bend, or corners with radii. Its numbers were found by least squares over all photos at once, through the cameras as they were. So a miss below holds everything: the reading, the camera, and that the photos show different cars. Of p019, p020 and p356 only the front arch, the sill and the outline of the roof were used. All other lines were found without these three and miss them by 1 to 4.

How far the rays of the photos pass by each line, in mm (root mean square):

| Line | Miss | Photos | Furthest off |
|---|---|---|---|
| Wing edge | 1.8 | 7 | p140 2.4. Behind y -1.47 it is the settled fin and no photo |
| Crease | 2.1 | 10 | p376 5.5 |
| Gap wing and front door | 1.9 | 11 | p018 3.2 |
| Gap between the doors | 1.9 | 9 | p378 4.1 |
| The same between the frames | 4.2 | 7 | p364 6.6 |
| Gap rear door and wing | 2.0 | 8 | p018 2.9 |
| Window line | 2.4 | 8 | p353 3.5 |
| Front and rear window | 3.1, 3.8 | 8 | p196 5.8 |
| Bars in the windows | 4.3, 3.8 | 11 | p140 9.8, p196 6.6 |
| Gutter | 5.8 | 9 | p018 7.8 |
| Windscreen | 5.4 | 8 | p198 8.4, p195 7.0 |
| Rear screen | 4.4 | 6 | p018 5.4 |
| Bonnet: side, front, rear | 2.1, 1.6, 3.4 | 8, 8, 2 | p358 3.6 |
| Boot: side, rear, front | 1.7, 1.7, 4.2 | 4, 3, 3 | p018 6.7 |
| Fuel flap | 1.0 | 2 | |
| Ring of the headlamp | 3.1 | 7 | p353 3.7 |
| Grille | 3.0 | 6 | p353 4.0 |
| Front arch | 5.6 | 5 | p020 7.9 |
| Rear arch | 3.5 | 3 | p195 4.3 |
| Strip on the sill | 2.7 | 7 | p364 4.7 |
| Lower edge of the sill | 5.9 | 4 | p020 7.3 |
| Middle of the roof | 5.1 | 10, only its outline | p131 8.5 |

Points where lines meet, each crossed from several photos on its own:

| Point | x, y, z in mm | Miss |
|---|---|---|
| Foot of the A-pillar: door gap, wing, weld to the bonnet | 734, 648, 923 | up to 5 |
| Foot of the rear pillar: rear door gap, strip | 706, -1116, 960 | up to 4, but p196 12 along the car |
| Rear corner of the bonnet | 638, 818, 933 | up to 5 |
| Lower corner of the rear screen | 668, -1376, 960 | up to 7 |
| Front corner of the boot lid | 664, -1505, 953 | up to 4 |

**What the old model had wrong**
- The grille is a nearly flat board: at x 500 it lies 19 behind its middle, where the old one had 33. The middle itself lies about 30 further back. The ring of the headlamp lies 16 further back and is 219 across, not 226.
- The bonnet's lip runs almost straight across, from y 1716 at the corner to 1710 in the middle.
- The side of the cabin is one surface (`Skeleton.cabin`). At the rear pillar, z 1150, the door frame lies at x 665 and the pillar beside it at 663, where the old model had 647 and 658. The cover of the gutter stands on it by 6. The rear pillar then turns in a little until it meets the rubber of the rear screen.
- The lower edge of the sill runs parallel to its strip, from z 259 in front to 309 behind, and tucked under to x 709. The old one was level, at x 772.
- The front arch has a flat top at z 655 and turns round the low corner of the wing in one even bend.

**Where the photos disagree**
- p358 is a rally car: its front arches are cut open, up to 45 off. Left out there, used for bonnet, windscreen, gutter and door gap.
- p353 and p364 have rusted lips. Of the rear arch only p131, p195 and p196 were used.
- p195, p196 and p198 are the 2101 and small photos, 2 to 4 mm to a dot. For the side view of screens and bars they are off by up to 10.
- p019 and p020 show the same car, and one wants the roof 7 higher and the other 5 lower. That is the cameras, not the car.
- The real wing falls away towards the tail. Ours rises into the fin, as settled. In `skeleton.jpg` the line stands off the photo there on purpose, and so do the end of the wing and the middle of the tail.

**Guessed**
- Middle of bonnet and boot lid: from the outline on p196 alone and the old model. Not in the table, because nothing measures them.
- How far the side swells between edge and crease (8), the step at the crease (4), the thickness of the gutter's cover (6), how far rubber and glass lie behind the frames (7 and 16).
- The rear edge of the bonnet in its middle, y 873: p353 and p358 look at it from the same side. They would also fit anything from 860 to 890.
- Joint of wing and front panel under the bumper: the photos give x 640 only within 20.
- How the flap is hinged, what holds quilt and vents, and all sheet thicknesses.

**The front corner in metal** (`surfaces.py`, `sheets.py`; pictures `reference/cars/2101/renders/corner_*.jpg`). What the surfaces needed beyond the lines:

- The windscreen's edge lies 4 mm further in on both sides, below and above, so that its rubber finds flat metal on the A-pillar. The foot of the gutter lies 3 mm further in, on the side of the cabin like the rest of it.
- The folds of the bonnet, read through the cameras of p019 and p353: x 0.31 at the slots, 0.29 in front, fading out 30 to 100 mm behind the lip. Their height, 3.5 mm, and their radius, 6 mm, were chosen by eye beside p019.
- Beside the lamp the metal lies up to 15 mm outside of the line of the wing's edge. There the edge is no edge any more, and the line follows a gleam on a round corner.
- Guesses: the radius of that corner (100 mm), the welds between scuttle, wing and pillar, which nobody sees, and the sheet above the lamp under the bonnet's lip.

**All the metal** (`sheets.py`; pictures `reference/cars/2101/renders/sheets_*.jpg`). What the rest needed beyond the lines:

- The inner fold between shoulder and cabin lies on `window_line`: the slope of the strip is worked out so that it meets the cabin there. Before, it lay 21 to 31 mm too low.
- The front panel is one sheet: the frame of the grille, the ridge under it and the band with four slots. The ridge fades out beside the lamps.
- The rear wing is two sheets, since no press gets under the inner side of the fin. They meet on top of the fin and behind the lamp. The rear shape is the settled one, within about 2 mm at fin and slant.
- The lid stands 5.5 mm proud of the rear panel, as in the settled body, so the gap there looks wider from above than its 4 mm.
- Round the windows of the doors runs a groove 2 mm deep, 12 mm from the edge, in place of a step, so that the trims still lie on the metal.
- The press rounds a rim 1.5 mm inside the outline as seen from the press. Where the metal is seen from aside, that was up to 10 mm on the metal and left slits. `rim` in `sheets.py` makes up for it.
- The scuttle dips 0.7 mm under the foot of the A-pillar, or the two would come through each other in the tight bend.
- The sill's folds are 30 mm deep: above they reach the frame behind the doors, below the floor.
- Guesses: the turn of the rear pillar to its screen (20 mm; the photos look softer, but the rubber needs the plane), the soft edges of the raised field in the lid (8 mm) and of the sunk one in the rear panel (14 mm), and everything under the rear bumper.

**The whole body from parts** (2026-12-31, `car.py`, about 720 000 triangles, a minute to build because each press runs in a Blender of its own; pictures `reference/cars/2101/renders/0245_*.jpg`). What the owner's look at the windows changed:

- The strip on the gutter lies on the metal and stands out 6.5 mm. Above it the painted fold of the gutter rises to its edge in a hollow curve, so no channel is open behind it. Below it a dark line of 1 to 3 mm is left to the doors.
- The frames of the doors turn in 5 mm in paint, then comes a rubber of which one sees 5 mm, and the glass lies 10 mm behind the frame. The 16 mm of before were fitted from the bars alone.
- The groove round the windows is 1.6 mm deep and 10 wide, and runs out where the frame is narrower than 19 mm, beside the rear pillar.
- The upper edge of the front panel lies 5.5 mm below the bonnet, all along.
- Left over: the front end of the fold in the bonnet is ragged within a few millimetres, the sill's lower edge steps 3 mm at the front wing.
- What the checker still says and why it is right as it is: gaps between folded rims that cross out of sight (bonnet to wing and front panel, doors to the frame behind them), the scuttle that dips under the A-pillar, and the lid that stands proud of the rear panel.

## The inside

Built on 2026-12-31, in the same way: parts first, then the whole. About 220 000 triangles, each group in a file of its own in `tools/car/models/2101/`, every measure that two of them share in `cabin.py`.

**Which car it is.** Followed in every doubt: p035, a tan 21011 that nobody had rebuilt. Silver dials, a silver fluted strip, a soft top with few ribs. Of the others p193 and p203 to p206 are a rally car (clocks, red wheel cover, cage, high seats: not ours) and p225 is a replica with the dashboard of the first years. What came in which year: docs/research/car-models-2026-12.md.

**Cameras.** Seven photos solved together with `sight.py` from 60 places and the lines of the finished body (`inside_points.json`, `inside_cameras.json`): the known points are off by 2.1 mm at most, places seen on three photos agree within 3 mm.

| Group | Program | What it holds |
|---|---|---|
| dashboard | `dash.py` | soft top, pads, glovebox lid, hood, strip with keys, heater, ashtray and two vents, steel plates beneath |
| dials | `dials.py`, `prints.py` | frame, funnel, printed face, three needles, five drums, six warning lamps, pane |
| column | `column.py` | wheel in its laced cover, horn ring, three stalks, lock and key |
| on the floor | `levers.py` | gear lever with the rose, bellows, handbrake, three pedals |
| seats | `seats.py` | two in front with low backs, the bench |
| doors | `doors_in.py` | inner sheet, trim, winder, handle, pull, pin |
| the rest | `lining.py` | mats, wheel arches, headlining, pillars, shelf with loudspeakers, visors, mirror, belts, cabin lamps |

**Decided without a photo that says so:** where the radio was sits a fluted plate, and the game hangs its stereo under the dashboard, because in the slot one cannot see it while driving. The stalk for the wipers is on the right, as in later cars, because the owner asked for one that moves. No headrests: the hand goes on top of the back. The belts hang unused. The loudspeakers in the shelf are cut in by hand. The black cover in the corner of pillar, door and dashboard (`pillar_foot` in `lining.py`) goes round the folded edges of the body with 2 to 3 mm to spare.

**Easy to change if the owner wants it otherwise:** the face of the dials is a picture (`prints.py`; black dials belong to the 21011 from 1974 on, silver ones to the 2101), and the stereo's place is one line, `stereo_at` in `game/night_drive/cabin_ore.gd`.

**What is not right yet**
- Four small spots of light under the pad on the right, when a lamp stands low beside the car.
- The inner doors do not turn with the doors.
- The headlining has no seams.
- `inspect.mjs` on the whole car still names about 600 small faces and edges at the folds of the sheets that look the wrong way, two rims of the headlamps' reflectors that touch nothing, and 50 places where two surfaces share a plane. Those looked at are welded flanges and strips on the rubber they press down, where nobody sees both. No flicker showed in the pictures from the game, which is not the same as having looked in motion. Not every one of the 50 was looked at.

## Under the floor, and how it stands

Built on 2026-12-31 (`tools/car/models/2101/below.py`), because a car on its nose in a snowbank shows it: gearbox, shaft, rear axle with springs, dampers and arms, the front arms and the long way of the exhaust. It is coarse. Where things hang was read off one photo, p202, by eye; their exact shapes are guesses. The floor itself with the tunnel is in `inner.py`, the end of the exhaust in `tail.py`.

- **It stands 30 mm lower than built** ("two fingers on worn springs", picked by the owner): `LOW` in `wheels.py` puts the wheels higher in the model, and `low` in `CarKit.KINDS` lets the whole car down by as much. Change both together.
- The floor has a hump over the gearbox, so that lever and bellows stand on something from below as well.

## The grille of our make (2027-01-01)
Its slats run up to one ridge in the middle, like a roof, with our badge on it: `roof_slats` in `face.py`, slope `SLOPE` ([decision 0008](../../decisions/0008-the-face-of-ambar.md)). What is said above about the slats describes the car before that day. All else in front is as it was. The estate takes this front from here, so build and look at both after a change.

**The slats of both sides have to be laid from left to right.** Made as a mirror image, those on the left had their profile inside out and looked twisted.

Pointed fins on the front wings and upright lamps on the corners were built on the same day, and the owner took back first the fins and then the lamps. They are in the history between "Every Öre: the front of our own make" and "without fins again".
