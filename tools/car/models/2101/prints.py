"""Everything printed inside the car, in one picture: the face of the dials and the numbers of the odometer.

    blender -b --factory-startup -P tools/car/models/2101/prints.py -- <folder>

writes prints.png. Drawn from strokes, like the number plates, so no font is needed. A printed place is given in
millimetres of the face, u to the right of its middle and v up from its foot; `uv` says where that is in the picture.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import plates  # noqa: E402

WIDE, HIGH, DOTS = 2048, 1024, 8.2  # the picture, and its dots per millimetre of the face
FACE = (246.0, 90.0)  # millimetres
CELL, CELLS_FROM = (108, 113), 800  # dots for one number of a drum, and the row in the picture where they start
TURNS = {0: -62.5, 20: -54.5, 40: -38.0, 60: -19.5, 80: -3.5, 100: 12.5, 120: 28.0, 140: 46.0, 160: 60.5}  # degrees of the needle
PIVOT = (0.0, 35.0)  # of the speedometer's needle
NUMBERS = [-75.0, -56.4, -37.8, -21.6, -7.4, 7.4, 25.0, 46.0, 69.0]  # their middles

BLACK, CREAM, SILVER, FIGURE, INK, RED = [np.array(one) for one in ((0.075, 0.062, 0.062), (0.70, 0.685, 0.63), (0.76, 0.765, 0.775), (0.83, 0.81, 0.77), (0.10, 0.095, 0.095), (0.72, 0.10, 0.05))]
SIGNS = {**plates.SIGNS, "Д": (0.72, [[(0.13, 0.84), (0.20, 0.0), (0.60, 0.0), (0.60, 0.84)], [(0.0, 1.05), (0.0, 0.84), (0.72, 0.84), (0.72, 1.05)]]),
         "ч": (0.50, [[(0, 0.4), (0, 0.62), (0.12, 0.74), (0.5, 0.74)], [(0.5, 0.4), (0.5, 1.0)]]), "/": (0.40, [[(0.40, 0.0), (0.0, 1.0)]]),
         "м": (0.55, [[(0, 1), (0, 0.4), (0.275, 0.8), (0.55, 0.4), (0.55, 1)]])}


def uv(u, v):
    """Shares of the picture, from its lower left corner, for a place on the face."""
    return (np.asarray(u, float) + FACE[0] / 2) * DOTS / WIDE, 1 - (FACE[1] - np.asarray(v, float)) * DOTS / HIGH


def cell(number):
    """The corners of one number for the drums, in shares of the picture: left, right, low, high."""
    x = 8 + number * (CELL[0] + 8)
    return x / WIDE, (x + CELL[0]) / WIDE, 1 - (CELLS_FROM + CELL[1]) / HIGH, 1 - CELLS_FROM / HIGH


class Sheet:
    def __init__(self):
        self.dots = np.zeros((HIGH, WIDE, 3)) + BLACK

    def near(self, u0, u1, v0, v1):
        x0, x1 = (int(np.clip((u + FACE[0] / 2) * DOTS + by, 0, WIDE)) for u, by in ((u0, -2), (u1, 3)))
        y0, y1 = (int(np.clip((FACE[1] - v) * DOTS + by, 0, HIGH)) for v, by in ((v1, -2), (v0, 3)))
        y, x = np.mgrid[y0:y1, x0:x1]
        return (slice(y0, y1), slice(x0, x1)), (x + 0.5) / DOTS - FACE[0] / 2, FACE[1] - (y + 0.5) / DOTS

    def ink(self, where, far, colour):
        much = np.clip(0.5 - far * DOTS, 0, 1)[..., None]
        self.dots[where] = self.dots[where] * (1 - much) + colour * much

    def area(self, corners, colour):
        """A filled shape with straight sides, its corners against the clock."""
        c = np.array(corners, float)
        where, u, v = self.near(c[:, 0].min(), c[:, 0].max(), c[:, 1].min(), c[:, 1].max())
        far = np.full(u.shape, -1e9)
        for a, b in zip(c, np.roll(c, -1, 0)):
            way = (b - a) / np.linalg.norm(b - a)
            far = np.maximum(far, (u - a[0]) * way[1] - (v - a[1]) * way[0])
        self.ink(where, far, colour)

    def line(self, points, wide, colour, square=False):
        p = np.array(points, float)
        if square:  # with straight ends
            way = (p[1] - p[0]) / np.linalg.norm(p[1] - p[0])
            across = np.array([-way[1], way[0]]) * wide / 2
            return self.area([p[0] - across, p[1] - across, p[1] + across, p[0] + across], colour)
        where, u, v = self.near(p[:, 0].min() - wide, p[:, 0].max() + wide, p[:, 1].min() - wide, p[:, 1].max() + wide)
        self.ink(where, plates.away(u, v, p) - wide / 2, colour)

    def text(self, text, middle, foot, high, thick, colour, narrow=1.0, gap=0.35, lean=0.0):
        """`narrow` squeezes the letters, `gap` is the room between two of them as a share of the height."""
        tall = high - thick
        wides = [SIGNS[sign][0] * tall * narrow for sign in text]
        u = middle - (sum(wides) + gap * high * (len(text) - 1)) / 2
        for sign, wide in zip(text, wides):
            for one in SIGNS[sign][1]:
                self.line([(u + x * tall * narrow + (1 - y) * tall * lean, foot + thick / 2 + (1 - y) * tall) for x, y in one], thick, colour)
            u += wide + gap * high


def draw():
    s = Sheet()
    half = FACE[0] / 2
    away = lambda angle, v: (PIVOT[0] + (v - PIVOT[1]) * np.tan(np.radians(angle)), v)
    # The panel with the lamps, brushed silver, and the ridges above it
    s.area([(-half, 0), (half, 0), (half, 30.3), (-half, 30.3)], SILVER)
    for k in range(6):
        s.area([(-half, 31.35 + k * 2.12), (half, 31.35 + k * 2.12), (half, 32.35 + k * 2.12), (-half, 32.35 + k * 2.12)], CREAM * 0.92)
    # The cream field with its three parts
    s.area([(-116.5, 40), (116.5, 40), (116.5, 71), (-116.5, 71)], CREAM)
    for u in (-71.4, 71.4):
        s.line([(u, 40), (u, 71)], 0.35, INK * 2.5, square=True)
    for speed, u in zip(TURNS, NUMBERS):
        s.text(str(speed), u, 72.6, 11.6, 1.15, FIGURE, narrow=0.66 if speed else 0.70, gap=0.125)
        s.line([away(TURNS[speed], 59.4), away(TURNS[speed], 71)], 0.75, INK, square=True)
    for a, b in zip(list(TURNS)[1:], list(TURNS)[2:]):
        angle = (TURNS[a] + TURNS[b]) / 2
        s.line([away(angle, 59.4), away(angle, 65.0)], 0.45, INK, square=True)
    for limit in (30, 50, 70, 90):  # red dashes where one had to change gear
        angle = np.interp(limit, list(TURNS), list(TURNS.values()))
        s.line([away(angle, 68.0), away(angle, 71)], 0.8, RED, square=True)
    s.text("К", 94.3, 76.6, 4.1, 0.6, FIGURE, narrow=0.95)
    s.text("м/ч", 100.2, 76.6, 4.1, 0.6, FIGURE, narrow=1.0, gap=0.24)
    # Fuel
    s.text("0", -103.6, 61.3, 5.4, 0.55, INK * 1.6, narrow=0.85)
    s.text("1/2", -92.0, 61.3, 5.4, 0.55, INK * 1.6, narrow=0.75, gap=0.17)
    s.text("4/4", -78.6, 61.3, 5.4, 0.55, INK * 1.6, narrow=0.75, gap=0.17)
    for foot, head in (((-101.8, 53.4), (-104.2, 58.2)), ((-92.0, 53.4), (-92.0, 58.2)), ((-82.4, 53.4), (-79.9, 58.2))):
        s.line([foot, head], 0.6, INK, square=True)
    # Water
    s.text("ВОДА", 94.4, 62.2, 6.6, 0.75, INK, narrow=0.78, gap=0.20)
    s.line([(85.2, 59.8), (87.4, 54.7)], 0.9, INK, square=True)
    s.line([(87.2, 54.7), (103, 54.7)], 0.45, INK, square=True)
    s.area([(101.9, 54.4), (106.4, 54.4), (110.0, 60.2), (104.0, 60.2)], RED)
    # The drums of the odometer: white on black, the last one black on white would be the tenths, which this car lacks
    for number in range(10):
        left, _, _, high = cell(number)
        u, v = left * WIDE / DOTS - half, FACE[1] - (1 - high) * HIGH / DOTS
        wide, tall = CELL[0] / DOTS, CELL[1] / DOTS
        s.area([(u, v - tall), (u + wide, v - tall), (u + wide, v), (u, v)], BLACK * 0.8)
        s.text(str(number), u + wide / 2, v - tall / 2 - 4.5, 9.0, 1.45, FIGURE, narrow=1.05)
    # Real print is never quite even
    grain = np.random.default_rng(2101).normal(0, 0.006, (HIGH, WIDE, 1))
    return np.concatenate([np.clip(s.dots + grain, 0, 1), np.ones((HIGH, WIDE, 1))], 2)


def write(folder):
    file = os.path.join(os.path.abspath(folder), "prints.png")
    os.makedirs(os.path.dirname(file), exist_ok=True)
    plates.save(file, draw())
    return file


if __name__ == "__main__":
    print(write(sys.argv[sys.argv.index("--") + 1]))
