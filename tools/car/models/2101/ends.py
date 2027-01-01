"""What hangs at both ends of the 21011: a bumper with its rubber, and a number plate.

Everything is built as if it were in front. tail.py turns its own round.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "blender"))
import kit  # noqa: E402
from shapes import curve, lathe, loft, outline, spread, unit  # noqa: E402

STRIP = 0.0170  # how far the rubber stands out from the blade


def face(path, step=0.012):
    """The face of the blade seen from above, from the middle to the end on the right, out of a line along the rubber."""
    line = curve(path, 0.004)
    way = unit(np.gradient(line, axis=0))
    fine = spread(line + np.stack([way[:, 1], -way[:, 0]], 1) * STRIP, step)
    # Where the bumper is nearly straight it can do with fewer points. Towards its end they stay close together.
    keep, last = [0], len(fine) - 1
    for k in range(1, last + 1):
        chord = fine[k] - fine[keep[-1]]
        between = fine[keep[-1]:k + 1] - fine[keep[-1]]
        off = np.abs(between[:, 0] * chord[1] - between[:, 1] * chord[0]).max() / np.linalg.norm(chord)
        if off > 0.00016 or k > last - 0.13 / step or np.linalg.norm(chord) > 0.090:
            keep.append(k - 1 if off > 0.00016 and k - 1 > keep[-1] else k)
    return fine[sorted({*keep, last})]


def swept(name, line, sections, paint, smooth=35.0):
    """Sections are (out, height) with `out` away from the car."""
    way = unit(np.gradient(line, axis=0))
    out = np.stack([-way[:, 1], way[:, 0]], 1)
    sections = np.broadcast_to(np.asarray(sections, float), (len(line), *np.asarray(sections).shape[-2:]))
    rows = np.stack([line[:, None, 0] + out[:, None, 0] * sections[..., 0], line[:, None, 1] + out[:, None, 1] * sections[..., 0], sections[..., 1]], 2)
    return loft(name, rows, paint, smooth=smooth)


def bar(half, section, rubber, middle, paints, reach=0.105, end=0.034):
    """Blade, rubber and its two caps. `middle` is the height towards which the ends of the blade get lower,
    `reach` and `end` how far from the end the cap of the rubber begins and stops."""
    line = np.r_[half[:0:-1] * [-1, 1], half]
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    left = np.minimum(far, far[-1] - far)  # how far it still is to the end
    front = np.array(kit.rounded(section, 0.006, 2))
    normal = unit(np.gradient(front, axis=0))
    inner = (front - np.stack([-normal[:, 1], normal[:, 0]], 1) * -0.0022)[::-1]

    def spoon(section, d):
        """At its ends the blade gets lower and turns in, round as the end of a spoon. `d` is how far it is to the end."""
        round_ = math.sqrt(max(0.0, 1 - (1 - min(1.0, d / 0.050))**2))
        out, high = section[:, 0], section[:, 1]
        return np.stack([out * (0.35 + 0.65 * round_) - 0.020 * (1 - round_), middle + (high - middle) * (0.42 + 0.58 * round_)], 1)
    blade = swept("blade", line, [spoon(np.r_[front, inner], d) for d in left], paints["chrome"], 40)
    # The rubber: flat in front, a slope along its upper edge. It ends in a cap before the end of the blade.
    rubber = np.array(kit.rounded(rubber, 0.0016, 2))
    strip = swept("strip", line[left > reach - 0.02], rubber, paints["rubber"], 30)
    turn = spread(half, 0.005)
    far = np.r_[np.linalg.norm(np.diff(turn, axis=0), axis=1)[::-1].cumsum()[::-1], 0]
    some = (far < reach) & (far > end)
    last, heart, fat = turn[some], rubber.mean(0), []
    for k in range(len(last)):
        t = min(1.0, (len(last) - 1 - k) * 0.005 / 0.022)
        s = (rubber - heart) * [1.0, 1.05] + heart + [0.0010, 0]
        s[s[:, 0] < 0.0005, 0] = -0.0045
        s[:, 0] = np.where(s[:, 0] > 0, s[:, 0] * (0.25 + 0.75 * math.sqrt(max(0, 1 - (1 - t)**2))), s[:, 0])
        fat.append(spoon(s, far[some][k]))
    return [blade, strip, swept("cap", last, fat, paints["rubber"], 30), swept("cap", last[::-1] * [-1, 1], fat[::-1], paints["rubber"], 30)]


def number_plate(paints, top, low, side=1, deep=0.0):
    """A blank plate, 520 x 112 mm, in a thin frame. `top` and `low` are the places of its upper and lower edge, `deep`
    is how far its bolts reach back."""
    top, low = np.array(top, float), np.array(low, float)
    up = unit(top - low)
    out = np.cross((1.0, 0, 0), up) * -1
    out = out if out[1] * side > 0 else -out
    mid = (top + low) / 2
    place = lambda line, by: mid + np.outer(line[:, 0], (1.0, 0, 0)) + np.outer(line[:, 1], up) + out * by
    rows = [(0.2630, 0.0590, 0.008, -0.0040), (0.2630, 0.0590, 0.008, 0.0012), (0.2622, 0.0582, 0.007, 0.0021), (0.2596, 0.0556, 0.005, 0.0021), (0.2588, 0.0548, 0.005, 0.0012), (0.2580, 0.0540, 0.004, -0.0024)]
    frame = loft("frame", [place(outline(-a, a, -b, b, r, 4), y) for a, b, r, y in rows], paints["rubber"])
    sheet = loft("sheet", [place(outline(-0.2585, 0.2585, -0.0545, 0.0545, 0.006, 4), 0.0002), place(outline(-0.2585, 0.2585, -0.0545, 0.0545, 0.006, 4), 0.0017),
                           place(outline(-0.2560, 0.2560, -0.0520, 0.0520, 0.005, 4), 0.0021), place(outline(-0.2535, 0.2535, -0.0495, 0.0495, 0.005, 4), 0.0021), place(outline(-0.2525, 0.2525, -0.0485, 0.0485, 0.005, 4), 0.0015)], paints["plate"], smooth=20)
    heads = [lathe("bolt", [(0.0052, 0.0008 - deep), (0.0052, 0.0040), (0.0040, 0.0056), (0.0, 0.0060)], mid + np.array([s * 0.243, 0, 0]), paints["alloy"], out, 6, smooth=20) for s in (1, -1)]
    return [frame, sheet, *heads], mid, up, out
