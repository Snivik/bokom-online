"""Strips, rubbers and glass of the 21011. They hang on the lines of skeleton.py, so none of them carries a place of its own.

    make(paints) -> all of them, both sides. Nothing here needs the metal: they lie on the same surfaces it is pressed from.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import factory as f  # noqa: E402
import surfaces  # noqa: E402
from shapes import lathe, loft, outline  # noqa: E402
from skeleton import Skeleton  # noqa: E402

MM = 0.001
CAR = Skeleton()
LINES = CAR.lines()


def cabin(places):
    return places[..., 0] - CAR.cabin(places[..., 1], places[..., 2])


def flank(places):
    return places[..., 0] - CAR.flank(places[..., 1], places[..., 2])


# --- Flat drawings of what is bent on the car --------------------------------------------------------------

def side(yz, high=0.0):
    """Places on the side of the cabin, `high` metres outside of it."""
    yz, h = np.asarray(yz, float), 1e-4
    x = CAR.cabin(yz[:, 0], yz[:, 1])
    out = f.unit(np.c_[0 * x + 1, -(CAR.cabin(yz[:, 0] + h, yz[:, 1]) - CAR.cabin(yz[:, 0] - h, yz[:, 1])) / (2 * h),
                       -(CAR.cabin(yz[:, 0], yz[:, 1] + h) - CAR.cabin(yz[:, 0], yz[:, 1] - h)) / (2 * h)])
    return np.c_[x, yz] + out * np.broadcast_to(high, len(out))[:, None]


def screen(name):
    """Places on the front or rear screen, drawn flat: x from the middle, and how far up the glass."""
    n = CAR.n[name]
    foot, top = np.array(n["foot"]), np.array(n["top"])
    long = np.linalg.norm(top - foot)
    up = np.r_[0, (top - foot) / long]
    way = -1 if name == "screen" else 1

    def chart(xt, high=0.0):
        xt = np.asarray(xt, float)
        along = np.c_[0 * xt[:, 0] + 1, way * n["sweep"] * 2 * xt[:, 0], 0 * xt[:, 0]]
        out = f.unit(np.cross(along, up)) * way
        return CAR.on_screen(name, np.c_[xt[:, 0], xt[:, 1] / long]) + out * np.broadcast_to(high, len(out))[:, None]

    below, right, above = (one * [1, long] for one in CAR.screen_edge(name))
    whole = lambda half: np.r_[half[::-1] * [-1, 1], half[1:]]
    sides = [whole(below), right, whole(above[::-1])[::-1], right[::-1] * [-1, 1]]
    low, high = n["round"]
    return chart, sides, [low, high, high, low], up


# --- Side windows -----------------------------------------------------------------------------------------

DEEP = CAR.n["windows"]["glass"]  # the face of the glass lies so far behind the frames of the doors
HINGE = 1.145  # how high the hinge of the quarter window sits
RUBBER = 5.4 * MM  # what one sees of the rubber between frame and glass


def window(name):
    """Its sides, one after the other, and the radius at the end of each."""
    r = CAR.n[name]["round"]
    return list(CAR.window_edge(name)), [r[1], r[2], r[3], r[0]]


def cut(loop, line, keep):
    """The part of a closed flat line before (1) or behind (-1) the upright bar."""
    (y0, z0), (y1, z1) = line
    far = (loop[:, 0] - y0 - (y1 - y0) * (loop[:, 1] - z0) / (z1 - z0)) * keep
    out = []
    for k in range(len(loop)):
        a, b = far[k - 1], far[k]
        if (a > 0) != (b > 0):
            out.append(loop[k - 1] + (loop[k] - loop[k - 1]) * a / (a - b))
        if b > 0:
            out.append(loop[k])
    return np.array(out)


def side_window(which, paints):
    name, bar = {"f": ("window_front", "bar_front"), "b": ("window_rear", "bar_rear")}[which]
    sides, radii = window(name)
    # The painted frame turns in first, then comes the rubber: thin, and no deeper than the glass needs it (p364, p353)
    section = [(-0.5, -6), (1.4, -4.6), (3.6, -4.8), (4.8, -6.2), (5.2, -9), (5.4, -12), (5.4, -17), (-0.5, -17)]
    seal = [f.framed("channel", sides, radii, side, np.array(section) * MM, paints["rubber"], step=0.03)]

    line = LINES[bar][[0, -1], 1:]
    long = f.unit(line[1] - line[0])
    line = np.array([line[0] - long * 4 * MM, line[1] + long * 4 * MM])
    path = side(np.linspace(line[0], line[1], 9), -DEEP)
    upright = f.roll(f"bar_{which}r", path, cabin, np.array([(-7, -1), (-7, 4.6), (-5.6, 6.0), (0, 6.6), (5.6, 6.0), (7, 4.6), (7, -1)]) * MM, paints["chrome"], step=0.05)
    seal.append(f.roll("beside", path, cabin, f.bar(21 * MM, 3 * MM, 1 * MM, 4 * MM), paints["rubber"], step=0.05))

    inner, glass = f.ring(sides, radii, RUBBER - 3 * MM), []
    for part, keep in (("side", -1 if which == "f" else 1), ("quarter", 1 if which == "f" else -1)):
        apart = line + [keep * 1.0 * MM, 0]
        glass.append(f.pane(f"glass_{part}_{which}r", side(cut(inner, apart, keep), -DEEP), paints["pane"], way=(1, 0, 0), tolerance=3 * MM))  # flat glass in a frame with a little bend: the rubber takes it up
    if which == "f":
        # The quarter window opens and so has a bright frame of its own, held by a catch
        whole, y_bar = f.ring(sides, radii, 0, step=0.01), lambda z: np.interp(z, line[:, 1], line[:, 0])
        ahead = whole[whole[:, 0] > y_bar(whole[:, 1])]
        ahead = np.roll(ahead, -int(np.linalg.norm(ahead - np.roll(ahead, 1, 0), axis=1).argmax()), 0)  # begins and ends at the bar
        turn = int(np.linalg.norm(ahead - [sides[0][0, 0], sides[0][0, 1]], axis=1).argmin())
        bow = next(one for one in (ahead[turn:], ahead[:turn + 1]) if len(one) and one[:, 1].max() > 1.2)
        bow = bow if bow[0, 1] < bow[-1, 1] else bow[::-1]
        low = [y_bar(bow[0, 1]), CAR.window_z(y_bar(bow[0, 1])) + CAR.n["windows"]["lift"]]
        frame = f.framed("frame", [bow, np.array([bow[-1], low]), np.array([low, bow[0]])], [1 * MM, 1 * MM, radii[3]], side,
                         np.array([(4, -11), (4, -7), (5.5, -5.4), (10, -5.4), (11.5, -7), (11.5, -11)]) * MM, paints["chrome"])
        upright = join(upright.name, [upright, frame])
        # It turns on a pin in the front edge of that frame. All photos show the small hinge there
        at = np.array([[np.interp(HINGE, bow[:, 1], bow[:, 0]), HINGE]])
        way, off = f.unit(np.array([np.interp(HINGE + 0.02, bow[:, 1], bow[:, 0]) - at[0, 0], 0.02])), 7.5 * MM
        at = at + np.array([-way[1], way[0]]) * off * (1 if way[1] > 0 else -1)
        lug = outline(-8 * MM, 8 * MM, -5 * MM, 5 * MM, 2 * MM, 3)
        flat = at + np.outer(lug[:, 0], way) + np.outer(lug[:, 1], [-way[1], way[0]])
        hinge = [loft("lug", [side(at + (flat - at) * by, high * MM) for by, high in ((1, -7), (1, -2.8), (0.86, -1.8))], paints["chrome"], smooth=35),
                 lathe("pin", [(0.0032, 0), (0.0032, 0.0045), (0.0022, 0.0055), (0, 0.0055)], side(at, -3.8 * MM)[0], paints["chrome"], f.unit(side(at, 0)[0] - side(at, -3.8 * MM)[0]), 16)]
        glass.append(join("hinge_quarter_fr", hinge))

    # The bright strip below: it stands on the door, turns over the edge and ends on the glass
    y = np.array([sides[3][-1, 0] - 1.5 * MM, sides[3][0, 0] + 1.5 * MM])
    if which == "f":  # it runs on over the frame up to the gutter (p353, p364)
        y[0] = np.interp(CAR.window_z(y[0]), LINES["gutter"][:20, 2], LINES["gutter"][:20, 1]) - 13 * MM
    path = side(np.c_[np.linspace(*y, 24), CAR.window_z(np.linspace(*y, 24))])
    strip = [(0, -1.5), (0, 1.6), (1.4, 3.0), (6, 3.8), (11, 3.4), (15, 1.8), (17, -1.5), (17, -10.2), (15.6, -10.2), (15.0, -3), (8, -1.5)]
    belt = f.roll(f"moulding_window_{which}r", path, cabin, np.array(strip) * MM, paints["chrome"], step=0.05)
    return [join(f"seal_window_{which}r", seal), upright, *glass, belt]


def join(name, those):
    made = f.kit.join(name, those) if len(those) > 1 else those[0]
    made.name = made.data.name = name
    return made


# --- Front and rear screen --------------------------------------------------------------------------------

def windscreen(which, paints):
    """Rubber with a bright strip let into it. The glass lies level with the metal round it, as p020 and p364 show."""
    name, line = {"front": ("moulding_screen", "screen"), "rear": ("moulding_back", "back")}[which]
    chart, sides, radii, up = screen(line)
    rubber = [(0, -3), (0.4, 2.6), (2.4, 4.4), (6, 5.2), (8, 4.6), (8.4, 2), (15.2, 2), (15.6, 4.6), (18, 4.8), (21.5, 3.4), (24, 0.6), (24, -9), (12, -13), (0, -11)]
    bright = [(7.8, 1.5), (7.8, 5.6), (9.2, 7.2), (11.8, 7.8), (14.2, 7.2), (15.8, 5.4), (15.8, 1.5)]
    seal = f.framed(f"seal_{which}", sides, radii, chart, np.array(rubber) * MM, paints["rubber"], step=0.035)
    strip = f.framed(name, sides, radii, chart, np.array(bright) * MM, paints["chrome"], step=0.035)
    glass = f.pane(f"glass_{which}", chart(f.ring(sides, radii, 19 * MM, step=0.035), -1 * MM), paints["pane"], 5 * MM, bend=up, way=(0, 1 if which == "front" else -1, 0.4))
    return [seal, strip, glass]


# --- Strips on the metal ----------------------------------------------------------------------------------

def gutter_cover(metal, paints):
    """It lies against the metal: above it the painted fold of the gutter rises to its edge, below it hangs over the edge of
    the metal and leaves a thin dark line to the door. It stands out 6.5 mm (p364, p353, p020)."""
    cover = [(1.5, -0.5), (1.5, 3.8), (0.4, 5.4), (-1.6, 6.3), (-4, 6.5), (-6.4, 6.0), (-8.2, 4.7), (-9.2, 2.6), (-9.2, -0.5)]
    return f.roll("moulding_gutter_r", f.lay(metal.house, LINES["gutter"], (1, 0, 0), 0.016), metal.house, np.array(cover) * MM, paints["chrome"], step=0.016)


def sill_strip(paints):
    sill = np.array([(8.5, -2), (8.3, 3.2), (6.2, 5.6), (1.2, 6.0), (0, 5.2), (-1.2, 6.0), (-6.2, 5.6), (-8.3, 3.2), (-8.5, -2)]) - [8.5, 0]
    return f.roll("moulding_sill_r", f.dense(LINES["sill_strip"], 0.10), flank, sill * MM, paints["chrome"], step=0.10)


def strips(paints):
    metal = surfaces.Metal()
    # The strip on the pillar stands on the fold with its lower edge, 15 mm high, and ends at the rubber of the rear screen (p364, p131).
    foot = f.dense(LINES["strip_c"], 0.01) + [0, 0, 9.5 * MM]
    back = LINES["back"][LINES["back"][:, 2] > 0.95]
    foot = foot[foot[:, 1] > np.interp(foot[0, 2], back[:, 2], back[:, 1]) + 3 * MM]
    foot = f.onto(metal.outside, foot, (1, 0, 0))
    foot = f.roll("moulding_pillar_r", foot, metal.outside, [(-7.5, -2), (-7.5, 1.2), (-5.5, 3.2), (5.5, 3.2), (7.5, 1.2), (7.5, -2)] * np.array([[MM, MM]]), paints["chrome"], step=0.02)
    return [gutter_cover(metal, paints), foot, sill_strip(paints)]


def make(paints):
    out = [*side_window("f", paints), *side_window("b", paints), *strips(paints)]
    out += [f.mirrored(one) for one in out]
    return [*out, *windscreen("front", paints), *windscreen("rear", paints)]
