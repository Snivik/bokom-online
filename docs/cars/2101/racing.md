# The racing version

The owner races a car like this one on snow. On 2026-12-30 they sent ten photos of it and asked for one such "skin", with its battle scars. It is an extra version. The clean red car stays the main one.

**It is in the game since 2026-12-31**, as the kind `ore9`: Pause > Car > "Амбар Öre №9". It is the clean car with things taken off, bent and painted over, so whatever gets better on the clean car gets better on this one too, once it is built again.

The photos are in `reference/cars/2101/racing/` on the owner's computer (43 to 52). They stay there, because they show people and private places. None of that goes into the repository.

## Decided

- **Sponsor stickers are invented**: «выдуманные лучше, спасибо» (invented ones are better, thanks), 2026-12-30.
- **Start number 9**, the same day.
- Before changing this car or publishing a picture of it, read `notes.md` beside the photos.

## What the photos show

Photos 47 to 52 count, since the owner calls 47 more or less the present state. 43 to 46 show the car earlier, in races.

| Where | What | Photos |
|---|---|---|
| Bonnet | Matt black, the rest of the car red | 47 |
| Front | No bumper, holes where the indicators were, a dark gap between grille and right headlamp, dull grey grille, a tow strap on a bracket under the panel | 47 |
| Windscreen | A sun strip in white and yellow with waves, the start number in yellow at the upper corner on the passenger's side | 47, 45 |
| Doors | The start number in black on a white field, on the front doors | 43, 44, 46 |
| Sides | Stickers and lettering on front wing, rear door, rear wing and rear side windows | 43, 46, 51 |
| Inside | Roll cage | 45, 46, 50 |
| Boot | Stands a little open at the front edge, held by two black rubber latches | 48, 50, 51 |
| Rear | No bumper, tow straps on both sides, the right tail lamp gone with rust round its hole, an arrow in yellow that points to the right towing eye | 50 |
| Rear corner, right | Pushed in deeply below the shoulder, sharp folds, bare filler and rust along them | 48, 49, 52 |
| Rear corner, left | Many shallow dents, wide scrapes down to filler and rust from the wheel arch to the lamp | 51 |
| Wheels | Bare steel, the right one brown with rust, the left one grey. Chalk marks on the tyres | 48, 51, 52 |
| Mud flaps | Thin, bent, behind the rear wheels | 48, 51 |

## How it is built

```
blender -b --factory-startup -P tools/car/models/2101/car.py  -- <folder>                      # the clean car, about a minute
blender -b --factory-startup -P tools/car/models/2101/race.py -- <folder>/car.glb <race.glb>   # about 20 seconds
blender -b --factory-startup -P tools/car/into_game.py -- <race.glb> game/car/models/ore9 0    # 0: no wheel, it is the clean car's
```

- **Dents are bent metal** (`tools/car/blender/damage.py`). The finished sheets are cut finer where something hits them and pushed along fields: `Push` for a blow, `Crease` for a fold, `Scrape` for what only took the paint. Flat paint cannot do it: headlamps of other cars would run over a smooth wing. The lists `BLOWS` and `SCRAPES` in `race.py` say what hit this car.
- **Rust, filler and scrapes are paint** on top. The tool writes into the metal how bare each corner of it is, from how far it was stretched there, and `car_skin.gdshader` makes a line of primer, old filler and rust out of that.
- **The fin has to be hurt too.** Our car has a fin with a lamp in it that the real one lacks, so the bent fin is ours to invent.
- **The front is our make's** since 2027-01-01, with a fin on each wing and a lamp on each corner. The glass of the left corner lamp is broken and its bulbs are left, the tip of the right fin is bent and bare. The holes for the indicators under the headlamps went with the lamps that had sat there.
- **Stickers** are thin films pressed on to the bent metal or on to the glass from inside (`stick` in `damage.py`), with pictures drawn in `race/stickers.svg` and `race/strip.svg`. `car_sticker.gdshader` wears them. From inside, a street lamp shines through them.
- **Inside** (`race_gear.py`): cage, two bucket seats, red belts, bare wires. The bench, the visors and the usual belts are gone. A bucket seat hides the rear window, so the driver leans over when looking back (`past_seat` in `CarKit.KINDS`).
- **It drives** like the clean car with 45 kg less. The engine is the same one.
- **At night** it has one tail lamp, on the left, and everybody who drives behind it sees that.

## Invented here

The plate, the race on the sun strip («Долгая ночь») and all sponsors: Боком Автоспорт, garages «За углом», motor oil «Авось», tea «Термос на всех», towing «Дёрнем. Буксир 24», and НИИЧЁ, whose tyres it has anyway. On 2026-12-31 a web search found no oil, towing firm or race of these names. The registers of trademarks were not searched.

## With fir branches

Since 2027-01-01 there is a winter version with a load on its roof: [fir.md](fir.md).

## Left out or not decided

- The latches of the boot and the chalk marks on the tyres are simple or missing. The seats are a little angular at the shoulders.
- Decided: it stays in the car menu as a choice beside the ordinary Öre («Оставить в меню машин как вариант, да», 2026-12-31).
- The same damage on cars in traffic (step 11). `damage.py` knows nothing of this car, so it can serve there.
