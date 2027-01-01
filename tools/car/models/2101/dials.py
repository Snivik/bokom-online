"""The dials of the 21011: chromed frame, funnel, printed face, needles, odometer, six warning lamps and the pane.

    make(paints) -> all of them

All is built in the plane of the frame, which leans back by 15 degrees: `at(u, v, deep)` in millimetres.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin as c  # noqa: E402
import dash  # noqa: E402
import kit  # noqa: E402
import prints  # noqa: E402
from shapes import block, group, lathe, loft, sweep  # noqa: E402

MM = 0.001
FRAME = c.dial_frame()  # rows: right, up along the face, and out of it towards the driver
LAMPS = [("brake_warn", -105.0), ("oil", -73.5), ("battery", -42.0), ("lamps", 42.0), ("turn_warn", 73.5), ("beam", 105.0)]
WINDOW = (19.5, 9.0, 18.8)  # width, and where its foot and its head are
ODO = (-14.6, 12.8, 44.6, 51.4)
DEEP, LEDGE = 18.5, 14.0  # how deep the face lies, and the panel in front of its lower half


def at(u, v, deep=0.0):
    u, v, deep = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float), np.asarray(deep, float))
    return c.DIAL_FOOT + (u[..., None] * FRAME[0] + v[..., None] * FRAME[1] - deep[..., None] * FRAME[2]) * MM


def printed(name, quads, paint):
    """Flat pieces that show their own part of the print: (u0, u1, v0, v1, how deep)."""
    corners, faces, where = [], [], []
    for u0, u1, v0, v1, deep in quads:
        u, v = np.array([u0, u1, u1, u0]), np.array([v0, v0, v1, v1])
        faces.append(tuple(range(len(corners), len(corners) + 4)))
        corners += at(u, v, deep).tolist()
        where += np.stack(prints.uv(u, v), 1).tolist()
    made = kit.thing(name, corners, faces, paint, None)
    layer = made.data.uv_layers.new(name="print")
    layer.data.foreach_set("uv", np.array(where).ravel())
    return made


def frame(paints):
    outline = lambda half, low, side, high, r0, r1: dash.loop(half, low, side, high, r0, r1, 72)
    put = lambda line, deep: at(line[:, 0], line[:, 1], deep)
    outer, inner = outline(130.0, 0.6, 94.0, 97.6, 6.0, 9.5), outline(125.8, 4.8, 90.4, 93.8, 3.0, 6.0)
    foot = outline(122.6, 6.0, 86.3, 86.8, 0.6, 0.6)
    mix = lambda t: outer + (inner - outer) * t
    chrome = [put(mix(-0.15), 9), put(outer, 1.0), put(mix(0.12), -1.4), put(mix(0.35), -2.6), put(mix(0.6), -2.6), put(mix(0.85), -1.5), put(inner, 0.4), put(mix(1.04), 1.4)]
    made = [loft("rim", chrome, paints["chrome"], caps=False, look=(0, -1, 0.3), smooth=60)]
    made.append(loft("funnel", [put(mix(1.02), 1.2), put(foot, DEEP + 0.5)], paints["satin"], caps=False, look=FRAME[2], smooth=40))
    # Under the upper edge lies grey plastic with fine ribs, so that nothing shines into the eyes
    ribs, many = [], 122
    for k in range(many * 2 + 1):
        share = k / many - 1
        low = 0.7 if k % 2 else 0.0
        ribs.append([at(share * 124.6, 93.3 - 3.2 * share**2 - low, 1.8), at(share * 121.8, 86.2 - low, DEEP - 0.2)])
    made.append(loft("ribs", ribs, paints["plastic_light"], around=False, look=-FRAME[1], smooth=None))
    made.append(loft("wire", [at(np.array([-122.0, 122.0]), v, deep) for v, deep in ((86.4, DEEP - 0.6), (85.6, DEEP - 0.9), (85.2, DEEP))], paints["chrome"], around=False, look=FRAME[2], smooth=60))
    return group("dial_frame", made)


def face(paints):
    half = 122.6
    u0, u1, v0, v1 = ODO
    quads = [(-half, half, v1, 87.0, DEEP), (-half, u0, 42.0, v1, DEEP), (u1, half, 42.0, v1, DEEP), (u0, u1, 42.0, v0, DEEP)]
    wide, low, high = WINDOW
    quads += [(-half, half, 5.4, low, LEDGE), (-half, half, high, 43.7, LEDGE)]
    edges = [-half, *[u + side * wide / 2 for _, u in LAMPS for side in (-1, 1)], half]
    quads += [(a, b, low, high, LEDGE) for a, b in zip(edges[::2], edges[1::2])]
    made = [printed("print", quads, paints["prints"])]
    made.append(loft("ledge", [at(np.array([-half, half]), 43.7, deep) for deep in (LEDGE, DEEP)], paints["plastic"], around=False, look=FRAME[1]))
    for _, u in LAMPS:  # each lamp sits at the bottom of a small hole with a bright edge
        box = lambda by, deep: at(np.array([u - wide / 2 + by, u + wide / 2 - by, u + wide / 2 - by, u - wide / 2 + by]), np.array([low + by, low + by, high - by, high - by]), deep)
        made.append(loft("edge", [box(-0.5, LEDGE - 0.02), box(-0.2, LEDGE - 0.3), box(0.1, LEDGE)], paints["satin"], caps=False, look=FRAME[2], smooth=None))
        made.append(loft("hole", [box(0, LEDGE), box(0.4, LEDGE + 2.6)], paints["plastic"], caps=False, look=FRAME[2], smooth=None))
    # round the numbers of the odometer
    box = lambda by, deep: at(np.array([u0 + by, u1 - by, u1 - by, u0 + by]), np.array([v0 + by, v0 + by, v1 - by, v1 - by]), deep)
    made.append(loft("sill", [box(0, DEEP), box(0.2, DEEP + 2)], paints["plastic"], caps=False, look=FRAME[2], smooth=None))
    return group("dial_face", made)


def lenses(paints):
    out = []
    wide, low, high = WINDOW
    for name, u in LAMPS:
        rows = []
        for share in np.linspace(-1, 1, 7):
            v = np.linspace(low - 0.3, high + 0.3, 5)
            rows.append(at(u + share * (wide / 2 + 0.3), v, LEDGE + 2.6 - 0.9 * (1 - share**2) * np.sin(np.linspace(0, np.pi, 5))))
        out.append(loft(f"lens_{name}", rows, paints[f"lens_{name}"], around=False, look=FRAME[2]))
    return out


def needle(name, pivot, start, end, deep, paint, wide=1.35, foot=1.7):
    """A flat orange bar. The object stands in its pivot, and zero turn points straight up."""
    s = [(-foot / 2, start), (foot / 2, start), (wide / 2, end - 0.8), (wide / 4, end), (-wide / 4, end), (-wide / 2, end - 0.8)]
    s = np.array(s) * MM
    made = loft(name, [np.c_[s[:, 0], np.full(len(s), y * MM), s[:, 1]] for y in (0.35, -0.15, -0.35)], paint, smooth=30)
    return c.placed(made, at(*pivot, deep), np.array([FRAME[0], -FRAME[2], FRAME[1]]))


def drums(paints):
    """Five wheels with the numbers 0 to 9, each an object that turns about its own Y axis, which lies across the car."""
    u0, u1, v0, v1 = ODO
    wide, r = (u1 - u0 - 0.8) / 5, 8.8
    out = []
    axes = np.array([FRAME[2], FRAME[0], FRAME[1]])  # its own X looks at the driver, Y to the right, Z up
    for k in range(5):
        corners, faces, where = [], [], []
        for number in range(10):
            left, right, low, high = prints.cell(number)
            for part in range(3):
                a, b = [np.radians((number + (part + e) / 3 - 0.5) * 36) for e in (0, 1)]
                n = len(corners)
                for angle, share in ((a, part / 3), (b, (part + 1) / 3)):
                    for y, x in ((-wide / 2 + 0.12, left), (wide / 2 - 0.12, right)):
                        corners.append((r * np.cos(angle) * MM, y * MM, r * np.sin(angle) * MM))
                        where.append((x, low + (high - low) * share))
                faces.append((n, n + 1, n + 3, n + 2))
        made = kit.thing(f"drum_{k + 1}", corners, faces, paints["prints"], None)
        layer = made.data.uv_layers.new(name="print")
        layer.data.foreach_set("uv", np.array([where[i] for face_ in faces for i in face_]).ravel())
        made.data.shade_smooth()
        out.append(c.placed(made, at(u0 + 0.4 + wide * (k + 0.5), (v0 + v1) / 2, DEEP + r + 1.2), axes))
    return out


def pane(paints):
    """Clear plastic, bowed a little so that it mirrors less."""
    rows = [at(np.linspace(-126, 126, 9), v, 3.2 - 1.6 * np.sin(np.pi * (v - 5) / 90)) for v in np.linspace(5.0, 94.0, 9)]
    return loft("dial_glass", rows, paints["dial_glass"], around=False, look=FRAME[2])


def make(paints):
    made = [frame(paints), face(paints), *lenses(paints), *drums(paints), pane(paints)]
    made.append(needle("needle_speed", prints.PIVOT, 6, 34, DEEP - 2.0, paints["needle"]))
    made.append(needle("needle_fuel", (-92.0, 35.0), 5, 21.0, DEEP - 1.6, paints["needle"]))
    made.append(needle("needle_water", (95.5, 35.0), 5, 23.0, DEEP - 1.6, paints["needle"]))
    return made
