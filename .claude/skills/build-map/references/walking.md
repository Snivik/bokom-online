# The walk

Go along the route as somebody who will have to describe it over the phone to a stage builder. Contents: [before](#before-you-start), [Yandex](#yandex-maps), [Google](#google-maps-and-others), [each stretch](#for-each-stretch), [key places](#for-each-key-place), [sizes](#how-to-judge-sizes).

## Before you start

- Which browser: the one the session prefers for outside sites, in a tab of your own. Users enjoy watching this, so say that you are starting. If the browser is not connected, say so and ask; a walk from memory or from map data is not a walk.
- Accept only the necessary cookies. Never sign in. If a check for robots appears, stop and ask the user to pass it.
- `osm.py start` has written `walk.md` with a heading for each street. Keep `osm.py draw <data> <recipe> out.svg x0,z0,x1,z1` of the same stretch beside you: number of each way, lanes, arrows, what lies above (thick) and below (dashed). Street view tells you how it looks, the drawing where you are.
- Notes go into `walk.md` after every street, not from memory at the end.

## Yandex Maps

The best source for Russia. A route has a "drive video": the windscreen view, frame by frame along the whole way.

1. Open the link, wait for the route, open the details of the turn list. Check it against the user's picture first (SKILL.md, phase 1).
2. Enlarge the drive video at the bottom. Click along its progress bar to step; click, wait 2 s, take the screenshot at half scale, zoom in where something needs a closer look.
3. A step of 50 to 100 m is right on a plain street. Take every frame at junctions, ramps, key places and the first 200 m.
4. The small map shows where you are. Note metres from the start of the street.
5. Some stretches have no video. Open the ordinary panorama there and look forwards, back and to both sides.
6. The drive video may stop somewhere on a long route. Then steer the panorama by its address instead: `panorama[point]=lon,lat`, `panorama[direction]=bearing,tilt`, `panorama[span]=90,60`. Take points and bearings every 60 to 100 m from the traced route with a script; five or six of them go into one batch of browser calls. That is how 20 km were walked in an evening.
7. The date is printed in the frame. Prefer the newest, and winter ones for snow and light. Houses change, so note the date with anything that looks unfinished.

## Google Maps and others

Not tried for a map yet, so write down here what works. There is no drive video: put the figure on the street and step with the arrow on the road. "See more dates" offers other years and sometimes winter. If neither service covers a stretch, ask the user for a video through the windscreen, or for photos.

## For each stretch

A stretch ends where any of these change: width, lanes, edge, level. Write for it:

```
## Большая Декабрьская, 0 to 430 m (seen: Oct 2026)
- road: 1+1 lanes, dashed line, parking R 2.3 m, kerb to kerb 9 to 10 m. Straight, flat.
- L edge: grass 1.5 m, pavement 3 m, then 40-120 m bright green sheet fence, black posts, 2.2 m high
- R edge: ...
- houses L / R: metres, storeys, colour, roof, how far from the kerb, what the ground floor is
- lamps: R only, grey pole 9 m, one short arm, white, every 37 m
- stands there: 8 m R bin shelter, brown slats, 8 x 2 m, at the kerb. 60 m zebra, signs both sides, hump before it
- cars: parked R nose to tail from 100 to 380 m
- ahead: green dome exactly on the axis
- NOT here: no shops, no garlands, no billboards
```

**One ruler.** Write down where your metres begin. The game counts its lap from the first *stop*, which is a junction, and not from where the user's line starts: on Rublyovka the two were 160 m apart, and at the far end 166. Measure the shift at both ends and convert in one place only.

Three habits that the first walk lacked:

- **Write what is not there.** The rules fill every gap with something, so a street without shops gets shops unless you say so.
- **Write levels everywhere.** "Flat", "climbs from here, 3 in 100", "the road left of the rail lies 6 m lower". At a crossing of big roads draw a cut from the side: who is on top, who passes under whom, which ramp joins which. Follow each way of the route through it once on `osm.py draw`.
- **Look back.** The return drives along the same street with other houses in view.

## For each key place

Open the panorama and look round it from three points: where one comes from, in the middle, where one leaves. At each take ahead, left, right, behind, and once up and once down for gates, booms and kerbs. Then write in `places.md`:

- a small plan in words or SVG: what stands where, in metres from a corner you can find in the data,
- the ten things that make it *this* place, most telling first (the hatched patch on the asphalt, the green trough beside the boom, two thujas at the porch),
- the way in and out as one drives it, its width between parked cars, and what limits it,
- light: which lamps, warm or white, what glows.

If the user gave photos, find out from which side they were taken. A gate seen on leaving stands on the other hand when one comes in.

## How to judge sizes

Eyes are bad at metres and good at counting. A lane is 3 to 3.5 m in town, a parked row 2 to 2.3 m, a car 4.3 m long and 1.75 m wide, a storey 3 m (3.3 m in Stalin houses), a fence panel 2.5 m, lamps 35 to 40 m apart, a pavement slab row 0.5 m. Count, then check with the data: kerb to kerb can never exceed the distance between the houses. **The camera is wide and makes streets look wider than they are.** When unsure take the narrower value; the first street of the first map was built too wide, and its owner saw it at once.
