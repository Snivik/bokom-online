class_name Quirks
## How restless an old car is: its light and the needle of its speedometer. All strengths and rates stand here, to be tuned in one
## place. 0 in BREATHES and HUMS makes the light steady, 0 in JERKS, TREMBLES, IDLES, BLIPS and JUMPS the needle. Cars without `lamps` in CarKit.KINDS have none of it.

# --- Light: dials, headlamps and whatever hangs on the same wires (electrics.gd) -------------------
# The eye: nothing here may make large light go up and down by a tenth more than three times a second (cabin_test.gd counts).
const RHYTHM := 1.9 # times a second at idle, and faster in proportion to the revs
const FASTEST := 14.0
const BREATHES := 0.110 # share of the light that comes and goes at idle, on top of HUMS
const LABOURS := 0.5 # so much more of that when fan, wipers and stereo pull at the dynamo
const HUMS := 0.035 # what is left of it while one drives
const MELTS := Vector2(2600.0, 5200.0) # between these revs that fades too
const SMOOTH := 0.25 # down to this share
const DIALS := 1.7 # the small bulbs inside follow it by this power of what a real one does: the picture is kinder to weak light than the eye
const LAMPS := 0.6 # the headlamps by this one,
const LAMPS_SHIVER := 0.4 # and flicker by this share of it: one has to see the road

# --- The needle of the speedometer (cable_needle.gd), in degrees of it; 20 km/h are 16 of them ------
# One degree is one pixel at its tip, seen from the seat at 1080p: less than two to and fro is nothing at all.
const JERKS := 3.0 # at walking pace and in town: the cable catches and lets go, once for every turn of the wheels
const TREMBLES := 1.5 # and what becomes of that when it turns fast
const CALMS := 0.70 # share of the trembling that is left at 120 km/h
const LATE := 7.5 # how stiff the spring is that the magnet pulls against, radians a second: less is later
const OVERSHOOTS := 0.55 # how well it is damped: 1 never swings past the speed
const IDLES := 2.6 # standing, in step with the engine, which shakes the whole car at idle
const BLIPS := 2.0 # more of that while the revs rush up or down
const ROLLS := 0.35 # share of the engine's shaking that one still sees from 15 km/h on
const JUMPS := 2.4 # over a hole
const MOST := 5.0 # and never further from the truth than this
const PIN := 2.5 # so far below the 0 is the pin it rests against
