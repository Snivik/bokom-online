"""The wheels of wheel.py, light enough for the game: the same drawing with a coarser pencil.

Every outline keeps its shape to about half a millimetre with as few points as that takes, circles get fewer steps,
the blocks of the tread are whole instead of sawn by slits, and the paints are flat, because clouds do not survive in a glb.
wheel.py and tyres.py stay as they are. Only one wheel is stored: the four hubs share its mesh.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import kit  # noqa: E402
import tyres  # noqa: E402
import wheel  # noqa: E402

AXLES = {"f": 1.212, "b": -1.212}
# The owner picked "a little lower: same wheels, two fingers less air". So the wheels sit that much deeper in their arches than in the side
# view p196, where their middles are at 279 on wheels of 566 mm. The body keeps its measures, and the ground is at LOW. The game puts the
# whole car down by it, see `low` in CarKit.KINDS.
LOW = 0.030
TRACKS, MIDDLE = {"f": 1.349, "b": 1.305}, 0.279 + LOW
OFF = 0.0003  # how far a coarse outline may miss the fine one


def fewer(line, off=OFF):
    """The same line without the points it can do without."""
    p = np.array(line, float)
    keep, left = {0, len(p) - 1}, [(0, len(p) - 1)]
    while left:
        a, b = left.pop()
        if b - a < 2:
            continue
        way = p[b] - p[a]
        t = np.clip((p[a + 1:b] - p[a]) @ way / max(way @ way, 1e-12), 0, 1)
        gap = np.linalg.norm(p[a + 1:b] - p[a] - t[:, None] * way, axis=1)
        if gap.max() > off:
            middle = a + 1 + int(gap.argmax())
            keep.add(middle)
            left += [(a, middle), (middle, b)]
    return [tuple(p[k]) for k in sorted(keep)]


class Pencil:
    """kit.py as the drawings of wheel.py and tyres.py see it, only coarser."""
    ROUND = {"carcass": 88, "barrel": 80, "disc": 96, "whole": 96, "drum": 32, "shield": 32, "grease_cap": 24, "seat": 12, "bolt": 6, "valve": 8}

    def __init__(self, paints):
        self.paints = {"tyre": paints["tyre"], "wheel_steel": paints["steel"], "rust_iron": paints["iron"]}

    def __getattr__(self, name):
        return getattr(kit, name)

    def paint(self, name, *_, **__):
        return self.paints[name]

    def turned(self, name, line, paint=None, steps=128, closed=False, smooth=35.0):
        return kit.turned(name, fewer(line, 0.0006 if name in ("barrel", "carcass") else OFF), paint, self.ROUND.get(name, steps), closed, smooth)

    def rounded(self, line, by, steps=4):
        return kit.rounded(line, by, min(steps, 2))

    def change(self, made, how, **values):
        if how != "BEVEL":  # the edge of a slot is a matter of half a millimetre
            kit.change(made, how, **values)

    def settle(self, made):
        return kit.settle(made)

    def plate(self, name, lines, paint=None, high=1.0, edge=0.2):
        """Raised letters with plain upright walls that reach a little into the rubber."""
        made = kit.plate(name, lines, paint, high, 0.0)
        for v in made.data.vertices:
            v.co.z = v.co.z if v.co.z > 1e-6 else -0.0005
        return made


def whole_block(corners, faces, left, right, long, drop, sway, spine, outer, place):
    """tyres.block without its slits: the ends still step down, and the near half still stands a little aside."""
    first, wide = len(corners), right - left
    for end, aside in ((-0.5, 0.5), (0.5, -0.5)):
        for depth in (0.0, tyres.BLOCK):
            for u, step in tyres.STAIRS:
                x = left + wide * u + (0.0 if outer and u == 1 else sway * aside)
                along = end * long - (step - 0.5) * drop
                corners.append(place(x, along, tyres.top(x) - depth))
    m = len(tyres.STAIRS)
    a, a_low, b, b_low = (first + k * m for k in range(4))
    for k in range(m - 1):
        faces += [(a + k, a + k + 1, b + k + 1, b + k), (a + k, a_low + k, a_low + k + 1, a + k + 1), (b + k, b_low + k, b_low + k + 1, b + k + 1)]
    faces.append((a, b, b_low, a_low))
    if not outer:
        faces.append((a + m - 1, a_low + m - 1, b_low + m - 1, b + m - 1))
        return
    tooth = len(corners)
    for end in (-0.5, 0.5):
        along = end * long - 0.5 * drop
        corners += [place(0.0797, along, 0.2712), place(0.0788, along, 0.2630)]
    faces += [(a + m - 1, tooth, tooth + 2, b + m - 1), (tooth, tooth + 1, tooth + 3, tooth + 2),
        (a + m - 1, a_low + m - 1, tooth + 1, tooth), (b + m - 1, tooth + 2, tooth + 3, b_low + m - 1)]


def ribs(rubber):
    """The band of ribs on the outer side. The inner side is only seen from under the car."""
    corners, faces, heights, many = [], [], (0.2145, 0.2180, 0.2330, 0.2450, 0.2490), 140
    for i in range(many):
        turn, first = math.tau * i / many, len(corners)
        for n, r in enumerate(heights):
            for aside, up in ((-0.0012, -0.0003), (0.0, 0.0 if n in (0, len(heights) - 1) else 0.0006), (0.0012, -0.0003)):
                t = turn + aside / r
                corners.append((tyres.side(r) + up, r * math.sin(t), r * math.cos(t)))
        faces += [(first + n * 3 + k, first + n * 3 + k + 1, first + n * 3 + k + 4, first + n * 3 + k + 3) for n in range(len(heights) - 1) for k in range(2)]
    return kit.thing("trimmings", corners, faces, rubber, 25)


def make(paints):
    """All four, on their hubs. They share one mesh."""
    was = wheel.kit, tyres.kit, tyres.block, tyres.trimmings
    wheel.kit = tyres.kit = Pencil(paints)
    tyres.block, tyres.trimmings = whole_block, ribs
    try:
        first = wheel.wheel()
    finally:
        wheel.kit, tyres.kit, tyres.block, tyres.trimmings = was
    out = []
    for axle, y in AXLES.items():
        for side in (1, -1):
            one = first.copy()
            kit.bpy.context.collection.objects.link(one)
            one.name = f"wheel_{axle}{'r' if side > 0 else 'l'}"
            one.location, one.rotation_euler = (side * TRACKS[axle] / 2, y, MIDDLE), (0, 0, 0 if side > 0 else math.pi)
            out.append(one)
    kit.bpy.data.objects.remove(first)
    return out
