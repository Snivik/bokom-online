# What went wrong, and what catches it now

Add to this after each car.

## The 2101 (December 2026, steps 1 to 4)

- **The search ran off into every sister model.** Categories contain categories. Now: depth 1 and words to skip.
- **Wikimedia asked us to go away, twice.** It counts pictures. Now the tool rests as long as it is told and other sources go on. Plan with half an hour for 150 photos.
- **The best photos came last and had a plain title.** Pictures of a museum's replica, taken exactly from the side and the front, are worth more than a hundred snapshots. Look for museum and auction series early.
- **The revs in the recording were read an octave off.** A hum has lines at every multiple. Now the stretch and its range are given by hand and confirmed by the distance of the lines.
- **The first voice was all hiss.** The hiss was taken from the analyser's numbers without allowing for the width of its window. Compare the spectrum of the made voice with the recording before anybody listens.
- **Today's engine was twice as loud as the new ones in the wizard.** The louder of two always seems better. Match loudness before you ask which is nicer.
- **The first lamp check complained about good lamps**, since a large flat glass has no points in the middle of its rim. A checker needs a sound car in its tests as well as broken ones.
- **The owner chose the version that the photos were not chosen for.** The wizard offered the 21011 with one picture, and nearly all photos, the size and the facts were of the 2101. Gather for every version that the wizard offers, before it is opened.
- **The first wheel was measured on a shrunken picture** and its rim came out 5 % too big. Now sizes are read off the photo's own dots, with the wheelbase as the ruler.
- **"It matches" was said by eye first.** Measured with the same edge search on photo and render, it did match, but the search had also taken a shadow on the disc for the edge of the cap. Measure both pictures the same way, and look at what was measured.
- **The checker saw 4 722 empty triangles that were not there**: it welded corners first and measured afterwards, and fine bevels vanished. Before you mend a model, make sure that the complaint is true.
- **The real car lacked what the owner asked for**: no rev counter, no headrest for the hand, no cup holder. Compare the wishes with the photos of the inside before you write the questions.
- **A close-up may show another model.** The sharpest photo of the badge was a tapered shield, and the first design followed it. Four photos of the right version showed a straight box, and the list of differences had said so. Before a detail is drawn, look at it on two or three cars of the version that was picked.
- **A straight-on photo of a pattern beats any description.** Shops and tests said "toothy" about the tyre. One magazine photo gave the rows, the steps and the spacing within minutes.
- **When the checker complains, read what it measures.** It called strips flickering that lay side by side in one plane. The rule was wrong and not the tyre, so the rule got better and a test.
- **Outlines matched to 5 mm and the car was still not right.** An outline says nothing about creases, corners and fields. The body had a ridge that was a reflection, creases that ended too early and front corners like folded paper. After the numbers, lay the same piece of photo and render above each other, large, piece by piece: bonnet, boot, each corner.
- **One of the "cars" was a toy.** A scale model, cut out on white, sat among the photos of the right version. Its slots, lamps and strips are painted on or too thick. The watermark gave it away: look at every photo at full size before it goes into the brief.
- **The first body was slop close up**, though outlines matched to 5 mm, the checker was content and the person had said "That's my Lada" to the bare skin. A pillar had melted, a moulding snaked, a mud flap hung in the air. It had been fitted to photos as one skin and then cut. Now a car is made of parts that somebody could make ("The car is a puzzle"), `puzzle.mjs` checks them, and `corners.py` shows the car in clay and in stripes. In the stripes, all that the person marked was plain to see: **look at a car without its paint before anybody else sees it with paint.**
- **Praise for the whole is not praise for the parts.** They liked every picture sent before, small ones on a phone, and found the flaws in the first large one. Send large pictures of close places early.
- **What hangs on a missing part was reported eighty times.** The list of loose parts was so long that nobody saw the few that were really loose. The checker names the first of a chain and counts the rest.
- **The press took most of its time for places it already knew.** It asked for all of them anew in every round. Now it remembers them, and a wing takes 8 seconds in place of 54. Whatever is run a hundred times a day is worth a look with a profiler.

## The inside of the 2101 (31 December 2026)

- **Most cabin photos showed a rally car.** Clocks, covers, seats and a cage were not ours, and the panel belonged to another year. Now every photo gets a list of what is not ours before anything is measured.
- **Each photo alone gave another place for the same knob**, centimetres apart. Found together, with the finished body as the frame, seven cameras agree within 2 mm (`sight.py`).
- **Cushions had stripes of shadow in the game** that no render showed. The shadow now comes from a copy that lies a little inside.
- **Light came through the dashboard from below**, since nobody had closed it where only a lamp in the street could look in. Now steel plates lie under the pads, as in the real one. Turn the car under a lamp and look for spots.
- **Loose things were found by the machine at the very end**: sun visors, the foot of the mirror and the buckles of the belts hung 5 to 30 mm from what holds them, in a finished car that had been looked at from every side. Let `inspect.mjs` look at each group of the inside when it is built, not at the car when it is done.
- **Sun visors, odometer drums and the key were inside out**, and no render showed it, because Blender draws both sides. In the game the visors were striped by light that fell on their back. Their axes formed a left-handed frame. `placed` in `cabin.py` now refuses one. Copy that into the next car.
- **A bright strip stood over the windscreen where no lamp could reach.** Thinning a mesh out forgets which edges are sharp, so a fold was lit as if it faced the sky. Set the sharp edges again after every thinning.
- **The corner of pillar, door and dashboard was left to chance**, three parts ending there in rags. Wherever three parts meet, plan a cover, cut the body open at a few heights to see what it has to go round, and look at it in clay from the driver's eye.
- **Look up, down and to both sides in the game, under a lamp**, and not only ahead. All of these were in plain sight for hours in pictures nobody had taken.
- **Tests were tied to the old car's keys and counts.** A new key took one that a test used, and a new page changed the number of entries. Before adding a key, search the tests for it.
- **The first model stayed beside the second and broke the tests.** When something is built anew, move the old one away on the same day.

## In the game (31 December 2026)

- **A pick got lost between the steps.** The owner had chosen an engine in the wizard, and hours later the game still ran with another one. Nobody had a list. Now every pick and every wish has a line in `docs/cars/<id>/checklist.json`, `checklist.mjs` prints what is open, and that goes into every report.
- **The forecast knew no downshifts.** `feel.mjs` said how fast the car would be from a rolling start in one gear. In the game the box shifts down and it is quicker. Trust `tests/feel.gd`, and take the forecast as a comparison between cars only.
- **All forces of the snow were made for one weight.** A car 390 kg lighter was held for ever. Run `snowbank_test.gd` with every new car (`-- nose ore`) before anybody drives it.
- **Pure tones never sound like metal or rubber.** Knocks from sine waves sounded like birds, tyres like messages on a telephone. Start from noise, shape it, and listen to a sound alone for ten seconds.
- **The seat hides what a low camera shows**: missing undersides, lamps that end on the road in a line, square clouds, a glow seen from behind. Film the car from the ground early (`tools/promo.sh`).
- **A car without a driver is noticed at once** as soon as a camera stands beside it.

## The racing version (31 December 2026)

- **The first dents were paper.** Only sheets that are bent together look like metal: the panel, the wing, the housing behind them. Sheets that lie behind have to move a little further, or they poke through as black holes.
- **Without its bumpers the whole car stood 7 cm further back**, for the middle was taken from the ends of the model. A version carries the middle of the clean car with it.
- **Red could not be painted black.** The shader divided the old colour out and stopped at a limit that a red with hardly any blue in it lies below. Try a new paint in black and in white at once.
- **Stickers behind glass vanished** with smoothed edges (`alpha_to_coverage`), because they were drawn after the windows. Look at them through two panes.
- **A racing seat hid the rear window.** Sit in every version and look back before calling it done.
- **The phone was drowned in the dashboard and nobody noticed for days**, because every picture was dark and the owner's own screen was not. Things that a cabin shares have places measured for another car. Run `apart_test.gd` with every new cabin, and look at it once with a work lamp (`lamp/0.35`).
- **A check that finds nothing has to be shown a fault first.** That one was half blind: small triangles do not count for the engine in metres. The old place of the phone proved it.

## Branches on a roof (1 January 2027)

- **Needles became leaves at three metres.** Each needle was modelled, and up close the picture was fine. Seen smaller, a dense picture closes up into lobes. Leave air between the twigs, and judge from where players stand.
- **A build that failed left the old model standing**, and the pictures showed that one with new paint. Run Blender with `--python-exit-code 3` and stop there.
- **Shiny metal is black at night**, since there is little to mirror. Glass balls needed paint under the shine.

## The small things (31 December 2026)

- **A light with a picture in it stayed black.** Godot shows a `light_projector` only while the shadow of that light is on. Leave it on and let nothing cast one: that costs nothing.
- **The disc threw its light, and nobody would have seen it.** It hung so still that the spots always fell behind the seat. Stills had shown them, for there the disc was turned by hand. It took ten seconds of film to notice.
- **Coffee fogged the glass exactly behind the toy.** Compare with another toy, or take it off, before calling an effect too weak.
- **A new gadget has a side.** The list said "left hand" for the wiper stalk, but on this car it stands on the right. Look at the cabin before believing the list.

## The estate, built without the owner (1 January 2027)

The whole list is in `docs/cars/2102/skill-log.md`. What mattered most:
- **Fins were approved on a flat drawing and dropped on the car**, after they had been built in full. A rough shape in 3D first.
- **Most of the car was there already**, because it took the saloon's program and changed lines. The time went into what was new: tail, doors, load.
- **The first sack was a ball**, and nobody complained until somebody looked at the open load space. Small things in the back are looked at from 50 cm too.
- **A version with other lamps was cheap**: 0.4 MB and one small program, since lamps were a part of their own. Keep what may differ apart from the body.
