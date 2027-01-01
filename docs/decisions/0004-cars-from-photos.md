# 0004: Our own cars, built from photos

**Status:** Proposed, 2026-12-30. The owner asked for the process and for the Lada 2101 as the first car. The points marked "to agree" are Claude's.

## Decision
Cars that somebody can name are built by us, "GTA style": they resemble the real one and feel like it, and nothing in them was made by somebody else. The way of working is the skill `.claude/skills/build-car`.

1. **Photos and recordings are looked at and measured, never copied.** No photo becomes a texture, no recording is played in the game. They stay in `reference/cars/`, which git ignores. Only the list with authors, licences and links is in git.
2. **No badges, letters or model names of the maker** on the car, in the menu or in the names of files that are given out. The car gets a nickname and a badge of its own. The real names stay in our notes, where they are needed for searching. The owner picked a worn one-kopeck coin as the badge on 2026-12-30 and then made it Swedish as well: "Kopeck can become a swedish 1 cent equivalent". So it is one öre, struck by us (`tools/car/brand.mjs`, `tools/car/blender/coin.py`) with a barn where the king had his crown, and the car once called "Копейка" is the **Эре** (Öre). The logo is a parody in the manner of Lada's, as the owner wants ("we're mocking actual cars"): the wide steel-grey oval stays, and the ship becomes a barn seen from its corner, which the owner chose on 2026-12-30. The grille of the 21011 gets the same barn drawn tall, in chrome on red. Names on parts follow the same rule: the tyres after НИИШП are called НИИЧЁ, which the owner agreed to. Every shape is drawn by us and none is traced. **The closer it comes, the greater the risk if the game is ever sold or widely spread**, so that is a question for a lawyer then. They also asked for **a brand of our own in place of Lada**. After a few rivers they chose **Амбар**, in Latin letters **Barn**: "because that's Swedish translation of Lada". Its lettering is drawn by us in `tools/car/blender/brand.py`. A name is a matter of trademarks, so it must not have been on a car. No car was found under Амбар or Barn, but only the web was searched and not the trademark registers: do that before the game is ever sold. Never write it "Ambar" in Latin letters, for Amberauto and Ambertruck are real makes sold in Russia.
3. **The model is a program** that an agent writes and Blender 5.2 LTS runs without a window. The program is in git, the `.blend` is not. The owner left the choice of tool to Claude on 2026-12-30: "Whatever fits you we can install on this machine." It costs the comfort of dragging points by hand. It gives changes one can read, all versions from one source, and no large files in a public repository.
4. **One full model, and every version is cut from it**: to sit in, for traffic, parked.
5. **A car is data.** Numbers, sound, looks and places for hands belong to the car, so that anything with a seat and a steering wheel can be driven.
6. **The downloaded models leave one by one** as ours are finished. Done on 2027-01-02, all five at once: see [0009](0009-no-borrowed-cars.md).

## Why
- The downloaded cars cannot be improved to the level the owner wants, and their licences bind the whole game.
- What a court in New York said in 2020 about real vehicles in a game is encouraging: AM General lost its trademark case over the Humvees in Call of Duty, since showing them had artistic relevance and misled nobody. Leaving out badges goes one step further than that game did.

## Why Blender, and why without a window
- **Programs that turn a photo into a model** do not reach the goal. The best free one, TRELLIS.2, needs a graphics card with 24 GB and the owner's has 8. The three that were read take one photo of the object, not a set of them, and give one mesh; none describes separate doors, lamps or a cabin. One of them, Hunyuan3D, may not be used in the European Union, the United Kingdom or South Korea.
- **Steering a Blender window through a connector** (MCP) works too, but leaves a file that nobody can read or repeat. What was done has to be done again for every change. A script can be tested, compared and run by the next agent.
- **CAD programs** that agents can write for, such as CadQuery, are made for exact machined parts. Nothing was found that shows a car's body made with them, and none was tried.
- A trial proved the tools on this computer: the 2101's wheel, its sizes from one side photo. Rim, cap and tyre are within 2 % of that photo, the checker finds no fault, and building with two renders takes about ten seconds. How deep the dish is was judged by eye, and the tread is invented.
- **The open risk is the body.** Nobody was found who has shown a realistic car body made this way, only claims. So the first thing to be built is the bare skin, and the owner sees it before anything else is made. If it is not good enough after a few rounds, the way out is a body bought or drawn by a person, with everything else still made by us.

## What stays uncertain
This is caution, not legal advice, and nobody with a licence to give it has looked at it.
- That ruling is American and about trademarks. The shape of a car can also be protected as a design. For a car of 1970 that is hardly likely today, but **for a new BMW it can well be**, and since May 2025 the law of the European Union names virtual goods among what a design can cover. So change the shape of young cars noticeably, as GTA does, and ask a lawyer before the game is ever sold.
- Sources: [the research](../research/car-models-2026-12.md).
