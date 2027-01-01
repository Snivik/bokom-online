"""The face of our make: slats in the shape of a roof.

    roof_slats(chart, within, paints, low, high) -> the slats of the grille

The owner drew it (docs/decisions/0008). Every measure here is ours.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
from shapes import sweep  # noqa: E402

MM = 0.001
SLOPE = math.tan(math.radians(14))  # as steep as a roof that still holds its snow


def roof_slats(chart, within, paints, low, high):
    """Slats that rise from both sides to one ridge in the middle of the grille, as the boards of a gable do."""
    section = np.array([(-0.0150, 0.0026), (-0.0060, 0.0044), (-0.0012, 0.0052), (-0.0002, 0.0046), (0.0004, 0.0010), (0.0, -0.0044), (-0.0010, -0.0050), (-0.0060, -0.0040), (-0.0150, -0.0024)])
    pitch, half, out = 0.0285, 0.57, []
    for k in range(-8, 9):
        top = (low + high) / 2 + k * pitch + 0.010
        x = np.linspace(0, half, 2281)
        z = top - x * SLOPE
        ok = within(np.c_[x, z]) < -6.5 * MM
        # one stretch of it at most lies in the opening
        runs = np.flatnonzero(np.diff(np.r_[0, ok.astype(int), 0]))
        for a, b in zip(runs[::2], runs[1::2]):
            if x[b - 1] - x[a] < 0.02:
                continue
            xs = np.linspace(x[a], x[b - 1], 9)
            if a == 0:  # from side to side over the ridge, mitred there
                xs = np.r_[-xs[:0:-1], xs]
                out.append(sweep("slat", chart(np.c_[xs, top - np.abs(xs) * SLOPE]), section, paints["chrome"], up=(0, 0.2287, 1), smooth=40))
            else:
                for one in (xs, -xs[::-1]):  # both from left to right, or the left one would show its back
                    out.append(sweep("slat", chart(np.c_[one, top - np.abs(one) * SLOPE]), section, paints["chrome"], up=(0, 0.2287, 1), smooth=40))
    return out
