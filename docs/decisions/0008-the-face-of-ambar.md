# 0008: The face of Амбар, and an estate built on the saloon

**Status:** the look is the owner's (drawn and chosen through their assistant, 2027-01-01). How it is built is Claude's: Proposed.

## Decision
1. **All cars of our make carry one face:** round headlamps, slats in the shape of a roof with one ridge over the whole grille and our badge in the middle, an upright lamp on each corner (white side light above, amber turn signal below), and front wings that grow into pointed fins with an air intake in each. The owner: «изменения в решетке переда должна перекочевать на нашу "копейку", чтобы бренд имидж совпадал» (the changes to the front's grille should move over to our "kopeyka", so that the brand image matches). The lower of the two drawings, about 15 cm over the wing: «Б пониже норм» (B, the lower one, is fine).
2. **The estate's rear:** a lamp like a pylon on each rear pillar, never on the door, and two barn doors with a pressed cross instead of a tailgate.
3. **The estate is the saloon's program with other lines.** `tools/car/models/2102` holds only what differs: lines, surfaces, sheets, tail, glass and load space. It puts itself in the place of the saloon's `Skeleton`, `Metal` and `Sheets` before the rest is read, so floor, engine, wheels, cabin, dashboard and front doors exist once. In the game it stands beside the Öre and takes sound, electrics and cabin from it.
4. **Its name is Tvåa**, Swedish for "a two", as Russians say двойка for it and копейка for the Öre. This is a proposal, the owner has not seen it.

## Why
- The older front followed the real 21011 closely. Our own is further away from anybody's design, which is what the owner wants for the brand.
- A copy of the saloon's 20 files would have been two cars to mend from then on.

## What it costs
- Whoever changes a shared part of the 2101 changes the estate too, and has to build and look at both.
- The Öre, №9 and №9 with the fir lost their old front for good. It is in the history before 2027-01-01.
- The fins are seen from the driver's seat. They were checked not to hide the road.
