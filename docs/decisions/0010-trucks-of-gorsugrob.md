# 0010: One domestic truck for the whole city service, and a service of our own

**Status:** Proposed, 2027-01-01. The owner asked for the direction (below). Names, texts and how it is built were Claude's choice, and the owner has not judged them yet.

> Не, погоди, они должны сильно напоминать московские снегоуборщики и автобусы. Можно сделать пародийный раскрас какой, но надо сохранять отечественный вайб

## Decision
Snow plough, skip lorry, tipper, tented flatbed and concrete mixer are one truck with five bodies: a high orange cab over the engine whose outline stays close to the domestic trucks that clear Moscow. Whatever is a sign of somebody is ours: the make is СУГРОБ, the service ГОРСУГРОБ with its own seal, motto and fleet numbers. No maker's badge, no emblem of a city, invented plates.

## What is ours in the face
A grille shaped like a snowdrift with a white rim and bold boards in it, and lamps of two planks of light. So no panel is a copy of a real one, while the whole is recognised at once.

## What follows
- **All words stand in one place,** `WORDS` in `tools/car/street/truck.py`. Change them, build the trucks again (half a minute), done.
- **The model is for the eye only.** Length, width and blade are those the packs, the clearing and the bots were tuned with. Change them only together with the tests of ploughs and races.
- **Parts move by what the truck has rolled** (`game/town/plough_work.gd`), not by messages, so everybody sees the same and the protocol stays as it is.
