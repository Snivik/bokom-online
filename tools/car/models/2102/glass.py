"""Glass and strips of the estate. The doors, the windscreen, gutter and sill are the saloon's; its own are the long window
beside the load space and one window in each rear door. Both are fixed panes in a rubber with a bright strip let into it.

    make(paints) -> all of them, both sides
"""
import body  # noqa: F401  before the saloon's

import factory as f
import numpy as np
import surfaces
import trim
from shapes import loft
from trim import CAR, MM, cabin, join, side

RUBBER = np.array([(0.7, -3), (0.7, 0.6), (0.4, 2.2), (2.2, 3.8), (4.4, 4.2), (4.8, 1.8), (9.4, 1.8), (9.8, 4.0), (12.0, 3.4), (14.4, 0.6), (14.4, -7), (8, -10), (0.7, -9)]) * MM
BRIGHT = np.array([(4.3, 1.4), (4.3, 4.4), (5.3, 5.5), (7.1, 5.9), (8.9, 5.5), (9.9, 4.4), (9.9, 1.4)]) * MM


def tail(xz, high=0.0):
    """Places on the tail, `high` metres behind it."""
    xz = np.asarray(xz, float)
    places = CAR.on_tail(xz)
    slope = CAR.tail_y(xz[:, 0], xz[:, 1])[1]
    out = f.unit(np.c_[2 * CAR.n["tail"]["sweep"] * xz[:, 0], 0 * slope - 1, slope])
    return places + out * np.broadcast_to(high, len(out))[:, None]


def bent(name, line, chart, paint, thick=4.0 * MM):
    """Glass that follows its place on the car in both directions: the long side of the estate is round along and across."""
    middle = (line.min(0) + line.max(0)) / 2
    rings = [(middle + (line - middle) * by, high) for high, those in ((0, (0.02, 0.2, 0.4, 0.6, 0.8, 1.0)), (-thick, (1.0, 0.8, 0.6, 0.4, 0.2, 0.02))) for by in those]
    return loft(name, [chart(flat, high - 2 * MM) for flat, high in rings], paint, smooth=40)


def fixed(name, sides, radii, chart, paints, way=None, bend=None):
    seal = f.framed("rubber", sides, radii, chart, RUBBER, paints["rubber"], step=0.03)
    strip = f.framed(f"moulding_{name}", sides, radii, chart, BRIGHT, paints["chrome"], step=0.03)
    seal.name = seal.data.name = f"seal_{name}"
    if bend is None:
        return [seal, strip, bent(f"glass_{name}", f.ring(sides, radii, 11 * MM, step=0.03), chart, paints["pane"])]
    return [seal, strip, f.pane(f"glass_{name}", chart(f.ring(sides, radii, 11 * MM, step=0.03), -2 * MM), paints["pane"], 4 * MM, bend=bend, way=way)]


def side_pane(paints):
    sides, r = list(CAR.window_edge("window_side")), CAR.n["window_side"]["round"]
    made = fixed("quarter_r", sides, [r[1], r[2], r[3], r[0]], side, paints)
    # The bright strip of the doors runs on below it to the pillar with the lamp.
    y = np.linspace(sides[3][-1, 0] + 8 * MM, sides[3][0, 0] - 16 * MM, 24)
    section = [(0, -1.5), (0, 1.6), (1.4, 3.0), (6, 3.8), (8.4, 3.4), (9.4, 1.8), (9.6, -1.5)]
    low = side(np.c_[y, CAR.window_z(y)])
    return [*made, f.roll("moulding_belt_r", low, cabin, np.array(section) * MM, paints["chrome"], step=0.05)]


def gate_pane(paints):
    sides = CAR.gate_window
    slope = float(CAR.tail_y(0.25, 1.15)[1])
    return fixed("gate_r", sides, [CAR.n["window_gate"]["round"]] * 4, tail, paints, (0, -1, 0.2), f.unit([0, slope, 1.0]))


def make(paints):
    metal = surfaces.Metal()
    out = [*trim.side_window("f", paints), *trim.side_window("b", paints), trim.gutter_cover(metal, paints), trim.sill_strip(paints), *side_pane(paints), *gate_pane(paints)]
    return [*out, *[f.mirrored(one) for one in out], *trim.windscreen("front", paints)]
