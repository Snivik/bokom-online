# 0008: The face of Амбар, and an estate built on the saloon

**Status:** look and name Accepted by the owner (through their assistant, 2027-01-01). How it is built (point 3) is Claude's: Proposed.

## Decision
1. **All cars of our make carry one face:** round headlamps, slats in the shape of a roof with one ridge over the whole grille and our badge in the middle. All else in front is as the Öre always had it: turn lamps under the headlamps, round side lamps on the wings. The owner: «изменения в решетке переда должна перекочевать на нашу "копейку", чтобы бренд имидж совпадал» (the changes to the front's grille should move over to our "kopeyka", so that the brand image matches). **There were pointed fins on the front wings too, and they are gone.** The owner had chosen them on a flat drawing («Б пониже норм», B, the lower one, is fine). On 2027-01-01, with the cars built, they wrote: «Давай откатим плавники на капоте, оставим только решетку другую, в остальном классно» (let's take back the fins on the bonnet and keep only the other grille, otherwise great). The wings are the old ones again. **Upright lamps on the corners went the same way** a few hours later: «не, вертикальные убираем, будем надеяться, что другой зад и решетка достаточно сильно отличают машину от оригинала» (no, we take the upright ones away, and hope that another rear and the grille set the car apart from the original well enough).
2. **The estate's rear:** a lamp like a pylon on each rear pillar, never on the door, and two barn doors with a pressed cross instead of a tailgate.
3. **The estate is the saloon's program with other lines.** `tools/car/models/2102` holds only what differs: lines, surfaces, sheets, tail, glass and load space. It puts itself in the place of the saloon's `Skeleton`, `Metal` and `Sheets` before the rest is read, so floor, engine, wheels, cabin, dashboard and front doors exist once. In the game it stands beside the Öre and takes sound, electrics and cabin from it.
4. **Its name is Tvåa**, Swedish for "a two", as Russians say двойка for it and копейка for the Öre. The owner: «Tvaa норм, оставляем» (Tvaa is fine, we keep it).

## Why
- The older front followed the real 21011 closely. Our own is further away from anybody's design, which is what the owner wants for the brand.
- A copy of the saloon's 20 files would have been two cars to mend from then on.

## What it costs
- Whoever changes a shared part of the 2101 changes the estate too, and has to build and look at both.
- The Öre, №9 and №9 with the fir lost their old grille for good. It is in the history before 2027-01-01.
- The work on fins and corner lamps is only in the history now. The owner had approved a flat drawing. A rough shape in 3D, seen from a few sides, would have shown them the same before anything was finished.
