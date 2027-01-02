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

## What it costs
Measured on 2027-01-02 on a quiet machine (RTX 3060 Ti, 1920×1080, cats map), close behind a full pack of five ploughs, three runs each in turns:

| | `main` | with the street cars | with these trucks |
|---|---|---|---|
| graphics card, typical picture | 12.3 ms | 12.1 ms | 13.0 ms |
| graphics card, 95% within | 12.9 ms | 12.8 ms | 13.9 ms |
| drawing on the processor | 4.5 ms | 4.5 ms | 4.7 ms |
| 95% of pictures ready within | 16.9 ms | 16.8 ms | 17.0 ms |

So a full pack costs the graphics card 0.7 ms more than in `main`, and the picture still holds 60 a second. It was 1.5 ms while every truck had two turning lights and a work lamp of its own; now only the nearest light the street. Normal driving was level with the street cars before that change and was not measured again. Weaker graphics cards were not measured.

**If one of them needs it, cut in this order:** the street lit by the nearest two trucks instead of three (`most` in `game/town/plough_work.gd`), then the thin cloud behind the brush (`_wave()` in `game/night_drive/snow_spray.gd`). Both make the pack look less at work. Measure with `game/tests/film_pack.gd`, `--measure` and `--costs`.
