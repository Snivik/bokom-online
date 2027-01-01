# What the skill build-car did not know

Kept while the estate was built on 2027-01-01, a run of the skill without the owner. **Mended** says what was changed in the skill or its tools, **open** what was not.

## The way of working
1. **The owner approved pointed fins on a flat drawing, they were built in full detail on two cars and three versions, and the owner dropped them on seeing the car.** Upright corner lamps went the same way a few hours later. A drawing shows a shape from its best side. A rough one in 3D on the finished body, a few sheets thrown on and seen from four sides and in the game's light, would have asked the same question before the seams, the press, the mesh in the intake, the bent tip on number 9 and the tests were made. *Mended: "A shape of our own" in modelling.md.*
2. "One subagent builds, not you" cannot be followed by a session that may not start any. *Mended: SKILL.md, step 5.*
3. Nothing was said about a car that shares most of its metal with one we have. *Mended: "A sister of a car we have" in modelling.md.*
4. The wizard had no way for "nobody to ask". *Mended: wizard.md.*
5. Nobody had written down what a version has to touch: a dead lamp is in the model, in what others see, in the driver's lights and in the glare. *Mended: the table in versions.md.*
6. Tests and `test.sh` name the cars by hand in many places. *Mended as a list in versions.md; open: one list for all.*
7. Before searching the web, search `docs/`: the wish for НИИШП tyres had been looked up for number 9. *Mended: research.md.*
8. Numbers of decisions collide between branches that are not merged. *Open: whoever merges second renumbers.*

## The tools
9. `gather.mjs` fell over when Wikimedia asked it to rest. *Mended: it keeps what it has and says so.*
10. Photos of earlier cars are on the owner's computer only, in the main folder's `reference/`. *Mended: research.md.*
11. Sorting 211 photos by hand took long. *Open.*
12. Building everything for one part is slow: `PARTS=<folder>` keeps finished parts, and one throws away only the file of the part one works on. 16 seconds in place of some minutes. *Mended: modelling.md.*
13. A sheet that fails to be pressed leaves one line, `CANNOT`, in a long log. *Mended: modelling.md says to search for it.*
14. `inspect.mjs` cannot tell that a sheet can be seen through the gap beside its neighbour. Opening the doors in a render showed a slot that no check had found. *Mended: checking.md; open: a check.*
15. Conditions of the owner's own (lamp not on the door, nothing past the body) are worth a small `check.py` with the car. *Mended: checking.md.*
16. Nothing compared a rebuilt model with the last one. *Mended: `tools/car/same.py`.*

## What went wrong in the metal and in the game
17. Deep dents fold the metal over, and folded triangles are black spots. `damage.py` turns them round now. Look along the side, and measure the wheel at full lock. *Mended: versions.md.*
18. A panel sprayed again (`REPAINTED`) was mixed for red only. *Mended: a car brings its own, versions.md.*
19. A lamp on an upright tail lights the haze in front of the doors. *Mended: versions.md, `haze`.*
20. 15 chases are few: the estate won 6 of these and 11 of 45 others. *Mended: versions.md.*
21. Frame rates on a computer that others use: take turns between two cars, several rounds. *Mended: versions.md.*
22. A lathe makes no sack. The first potato sack was a smooth ball with a funnel. Soft things need what is inside them (potatoes), what pulls at them (a string) and their weight. *Mended: modelling.md.*
23. Taking a part out is work too: lamps, screws, bulbs, the metal made wider for them, the racer's dent that was shaped around them, tests, puzzle, checklist, notes. Comparing with the model from before they came (`same.py`) shows what was forgotten. *Mended: "A shape of our own" in modelling.md.*
24. Mirrored strips had their profile inside out, and no check saw it. Only a picture from straight ahead did. *Open: a check.*
25. A bashed corner was tuned for one shape of metal. On another one the same blow folded it over 455 times. `damage.py` counts such folds now (`FOLDED` in the log). *Mended: versions.md.*
