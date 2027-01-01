# How detailed cars are made, checked 2026-12-30

For the skill `.claude/skills/build-car`. What is known about single cars is in their folders in `docs/cars/`.

## Modelling a car
- Studios begin with the overall size, boxes and wheel cylinders, match cameras to photos, start the surface at the wheel arches, finish the body **without gaps**, and only then cut doors and bonnet into it. The cut version takes its normals from the uncut one, so that reflections flow across the gaps ([80.lv on vehicles for big games](https://80.lv/articles/modeling-vehicles-for-aaa-games/), [polycount thread](https://polycount.com/discussion/222893/car-modelling-workflow)).
- For the lighter stages: take out edges that only support a bevel first, keep detail at the back of the car, and take care of normals on paint and chrome, where every error shows ([Simplygon article on Microsoft's site](https://developer.microsoft.com/en-us/games/articles/2025/12/level-of-detail-vehicle-models-simplygon/)).
- Two published sets of Blender instructions for Claude were read, not installed: [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) and [roble3/cc-blender-skill](https://github.com/roble3/cc-blender-skill), both MIT. Taken from them: large shapes first against front, side and corner with one known length; keep the file that builds the thing; check outline, then forms, then details; check the finished mesh and not the recipe.

## How many triangles
Players' and modders' figures. No official document by the makers of Assetto Corsa was found.
- An Assetto Corsa mod: about 191 000 triangles in 105 objects at the nearest stage, 75 000 at the second, 18 000 in 3 objects at the third. The cockpit has a version of its own for when one sits in it ([GTPlanet thread on AC mods](https://www.gtplanet.net/forum/threads/assetto-corsa-pc-mods-general-discussion.307899/page-4477), [polycount](https://polycount.com/discussion/239498/polygon-count-in-games)).
- Forza Horizon 5 is said to use about 250 000 in a race.

## Real cars and the law
Not legal advice, and read from news and law firms' pages, not from the rulings and laws themselves.
- April 2020, federal court in New York, case 17-8644: Activision may show Humvees in Call of Duty without a licence. The use has "artistic relevance" and is not "explicitly misleading" ([AIPLA](https://www.aipla.org/detail/news/2020/04/08/activision-beats-humvee-trademark-claims-over-call-of-duty), [Hollywood Reporter](https://www.hollywoodreporter.com/thr-esq/call-duty-wins-first-amendment-victory-use-humvees-1287882)).
- European Union: since 1 May 2025 a protected design can also be a virtual thing ([Jones Day](https://www.jonesday.com/en/insights/2025/05/revolutionizing-eu-design-protection_key-changes-under-new-designs-and-models-regulation), [Pinsent Masons](https://www.pinsentmasons.com/out-law/analysis/eu-design-law-reform-explained-for-businesses)).
- **Not verified:** how long such a design lasts (25 years is the figure usually named), and what courts outside the United States say about cars in games.

## Tools
- Blender 5.2.6 LTS (15 December 2026, 384 MB) was fetched from [download.blender.org](https://download.blender.org/release/Blender5.2/) on 2026-12-30 with the owner's yes, matched its published checksum, and lies in `~/.local/opt/blender-5.2.6-linux-x64` with a link in `~/.local/bin`. The long-supported version was preferred over 5.3.
- **Agents that write programs for Blender** were measured by [3DCodeBench](https://arxiv.org/html/2606.01057v1) (2026, 12 models, Blender 5.0). With the error text handed back and two more tries, programs that run rose from 70 % to 97 %. About 90 % of the first failures in its baseline came from names that differ between Blender 4 and 5. Pieces that hang loose are named as the main fault in what did run. More than one or two pictures of the object gave no steady gain there, and letting the model judge its own renders gave little. Part of the paper was read as a summary only, and it tests simple untextured things, not cars.
- **From photo to model**, by their own pages: [TRELLIS.2](https://github.com/microsoft/TRELLIS.2) (MIT, at least 24 GB, one picture), [Hunyuan3D 2.1](https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1) (10 GB for the shape, one picture, licence leaves out the EU, the UK and South Korea), [TripoSG](https://github.com/VAST-AI-Research/TripoSG) (MIT, 8 GB, one picture, no colours). None was tried here.
- **Connectors for an open Blender window**: Blender Lab's own, and several free ones, listed by [Keyframes](https://getkeyframes.com/blogs/guides/claude-blender-skills), which sells a video pack. No independent test of realistic cars was found.
- Our checker `tools/car/inspect.mjs` needs no Blender. On the downloaded cars, which the game had until 2027-01-02, it found what one sees in the game: seats and signs that hover, lamps with gaps, surfaces in the same place.

## The 21011, and names for a brand of our own (checked 2026-12-30)
- **What sets the 21011 apart from the 2101**, by [Kolesa.ru](https://www.kolesa.ru/article/najdite-11-otlichij-kak-na-vaze-modernizirovali-vaz-2101): no fangs on the bumpers, 19 upright bars in the grille instead of 9, a square badge, four slots in the panel under the grille, orange indicators below with the side light moved into the headlamp, vents in the rear pillars, tail lamps that carry the reflectors and wrap round in a U, a reversing lamp where the right reflector was, another mirror. Parts fit both cars, so mixed ones are common.
- **Size**: a drawing in the workshop manual at [vazbook.ru](https://www.vazbook.ru/en/01/21011/main/tech/osnovnye-gabaritnye-razmery-avtomobilya-vaz-21011) gives 588 + 2424 + 1031 = 4043 mm, 1611 mm wide, tracks of 1349 and 1305 mm, 1440 mm high without a load. It is looked at and measured, not in the repository.
- **The name Амбар / Barn**: Swedish *lada* is "an unheated building used for storage of hay and similar", a barn ([Wiktionary](https://en.wiktionary.org/wiki/lada)). No make of car called Амбар or Barn was found. Close to it are [Амбар Авто](https://auto.drom.ru/ambarauto/), a dealer in used cars in Samara, and the makes [Amberauto](https://autospot.ru/brands/amberavto/) and [Ambertruck](https://auto.drom.ru/ambertruck/), which are sold in Russia. That is a web search and no more: no register of trademarks was searched.
- **The real one öre coin** of 1952 to 1971 was bronze, 16 mm across, 1.24 mm thick, with a crown on it, and stopped being money in 1972 ([uCoin](https://en.ucoin.net/coin/sweden-1-ore-1952-1971/?tid=11409), [Numista](https://en.numista.com/1033), as the search summed them up). Ours takes the size and the metal and nothing of the picture.
- **No make of car with a barn as its emblem** was found in general lists of car logos.
- **The Lada logo**, looked at on [Wikipedia](https://ru.wikipedia.org/wiki/Файл:Lada_Logo.jpeg): one flat steel grey; an oval about two and a half times as wide as high, its ring thick at the sides and thin above and below; a sail and a hull with a raised prow, leaning, grown into the ring; wide plain capitals. Before that the same ship in chrome, and in the seventies on an upright red plate.
- **The badge of the 21011** is an upright box with straight sides, on four cars alike (p019, p092, p187, p353). By the number plate on p092, 520 mm wide, it measures 50 x 82 mm, and by the slats of the grille, 25 mm apart, the same on p353. It stands out by nearly 3 cm. The tapered shield on p231 belongs to another model.

## Dashboards of the 2101 and 21011 (checked 2026-12-31)
From [vaz2101.spb.ru, "Торпедо ВАЗ 2101 и их различия"](https://vaz2101.spb.ru), a club's page and not the maker's:
- 1970 to 1974: a soft top with many ribs, a silver dial with narrow windows for the lamps. Vents with ears until 1976.
- 1974 to 1983: a soft top with fewer ribs, shared with 21011 and 21013. The 2101 of 1974 to 1978 has a silver dial with larger windows.
- 21011 and 21013 from 1974: a strip that looks like wood, and black dials with pictograms.
- The hole for the button of the washer went in 1980.
- **So a tan 21011 with silver dials, as on our photo p035, is either early or mixed.** Parts fit all of them, and owners did mix. Ours follows the photo.
- Single parts were looked at in the shops retrozakaz.ru and avtoromny.com.ua and in sellers' notices on drive2.ru. No picture from there is kept.

## A rattling gear lever (checked 2026-12-31)
- Owners of later VAZ cars (Kalina, the 2110 family) on drive2.ru blame worn bushes and the play they leave, and a resonance: one hears it at 3000 turns, others "at certain revs" (for example [drive2.ru/l/5805725](https://www.drive2.ru/l/5805725/), [drive2.ru/l/7460961](https://www.drive2.ru/l/7460961/)). Read as a search summary only, not page by page.
- **Not found:** at which revs the lever of a 2101 to 2107 buzzes, or by how much. The 2350 and 4300 turns and the few millimetres in `loose_lever.gd` are our guess, for the owner to judge.

## Rally tyres of НИИШП (checked 2026-12-30)
- НИИШП is the research institute of the tyre industry in Moscow. Its soft rally tyre proved itself on the Снежинка rally of 1976, first as 165R13, then as 175/70R13. НР2 and НР5 are 175/70R14. The **НР-2000** of 1996 is the winter tyre for everybody made from it, in 13, 14 and 15 inches ([Za Rulyom, "История одной шины"](https://www.zr.ru/content/articles/5701-istorija_odnoj_shiny/), with a photo of the tread taken straight on).
- 175/70 R13 is **582 mm** across, for rims of 4.5 to 5.5 inches. No studs are listed for that size, while the 14 and 15 inch ones take 108 to 132 ([avtomsport.ru](https://avtomsport.ru/autosport/autoshini/model-niishp-ralli-2000/)). [drom.ru](https://www.drom.ru/shina/niishp/ralli-2000/) calls it a tyre without studs too, as the search summed it up.
- Read off the photos: five rows of blocks, 41 mm from one to the next, so 44 round the tyre.
- **Not verified:** how deep the tread is (9.5 mm is a guess). That this is the model used in marathon rallies was confirmed by the owner, who runs it.
- **Rivers were looked at first**, and several already were vehicles: Volga and Oka, and Kama as the first name of the Oka ([Kolesa.ru](https://www.kolesa.ru/article/malolitrazhnaya-malotirazhnaya-i-ne-vozrozhdennaya-istoriya-sozdaniya-oki)); Yauza and Istra, both prototypes ([Za Rulyom](https://www.zr.ru/content/articles/969437-nazvaniya-sovetskih-avto/), as the search summed it up); Vetluga, a fire engine ([Wikipedia](https://en.wikipedia.org/wiki/GAZ-5903V_Vetluga)); Ugra, a tracked robot ([www1.ru](https://www1.ru/news/2024/08/24/v-rossii-razrabotali-distancionno-upravliaemyi-gusenicnyi-vezdexod-ugra.html)).
