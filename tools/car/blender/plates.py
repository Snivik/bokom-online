"""Number plates for the game, all invented: one picture with a plate in each row.

    blender -b --factory-startup -P tools/car/blender/plates.py -- game/car/plates.png [text region]

With a text it draws that one plate alone.

Drawn from strokes after the look of Russian plates, so that they need no font and are the same on every computer. The
fourth number of each dot says how far the metal is pressed out there, and plate.gdshader makes light and shadow of it.
"""
import os
import struct
import sys
import zlib

import numpy as np

# The first eight go round among all cars. The rest belong to one car each: see `own_pick` in plate.gdshader.
# О 001 РЕ 100 is one öre, as this car is called, and a hundred of them make a crown. There is no region 100.
# У 009 ХА is the racing one's, and "уха" is fish soup.
# The others are from region 00, which does not exist either, or one of them could be somebody's by chance.
TEXTS = [("К107ОТ", "00"), ("М624ЕХ", "00"), ("А318УР", "00"), ("Т950КС", "00"), ("Н471ВМ", "00"), ("О263СА", "00"), ("Е836НК", "00"), ("Х509РТ", "00"),
         ("О001РЕ", "100"), ("У009ХА", "00")]
WIDE, HIGH = 1024, 220  # dots for 520 x 112 mm
SCALE = WIDE / 520.0
INK, WHITE = (0.028, 0.028, 0.030), (0.86, 0.86, 0.84)


def arc(x, y, rx, ry, a, b, n=20):
    """Degrees, 0 to the right, 90 down, because y grows downwards."""
    t = np.radians(np.linspace(a, b, n))
    return list(zip(x + rx * np.cos(t), y + ry * np.sin(t)))


def signs():
    """Middle lines of the strokes. Height 1, y down, and each with its own width."""
    w = 0.50
    h = w / 2
    ring = arc(h, 0.25, h, 0.25, 180, 360) + arc(h, 0.75, h, 0.25, 0, 180) + [(0, 0.25)]
    six = arc(h, 0.70, h, 0.30, 0, 360, 40)
    return {
        "0": (w, [ring]),
        "1": (0.34, [[(0.02, 0.26), (0.30, 0.0), (0.30, 1.0)]]),
        "2": (w, [arc(h, 0.27, h, 0.27, 188, 385) + [(0.0, 1.0), (w, 1.0)]]),
        "3": (w, [arc(h, 0.245, h - 0.01, 0.245, 200, 450) + [(h - 0.07, 0.49)], [(h - 0.07, 0.49)] + arc(h, 0.745, h, 0.255, 270, 520)]),
        "4": (0.54, [[(0.33, 0.0), (0.0, 0.72), (0.54, 0.72)], [(0.41, 0.42), (0.41, 1.0)]]),
        "5": (w, [[(0.46, 0.0), (0.06, 0.0), (0.02, 0.46)] + arc(h, 0.69, h, 0.31, 235, 505)]),
        "6": (w, [six, arc(0.62, 0.72, 0.62, 0.78, 178, 242)]),
        "7": (w, [[(0.0, 0.0), (w, 0.0), (0.17, 1.0)]]),
        "8": (w, [arc(h, 0.24, h - 0.03, 0.24, 0, 360, 36), arc(h, 0.74, h, 0.26, 0, 360, 36)]),
        "9": (w, [arc(h, 0.30, h, 0.30, 0, 360, 40), arc(w - 0.62, 0.28, 0.62, 0.78, -2, 62)]),
        "А": (0.72, [[(0.0, 1.0), (0.36, 0.0), (0.72, 1.0)], [(0.13, 0.68), (0.59, 0.68)]]),
        "В": (0.62, [[(0, 0), (0, 1)], [(0, 0)] + arc(0.34, 0.235, 0.22, 0.235, 270, 450) + [(0, 0.47)], [(0, 0.47)] + arc(0.36, 0.735, 0.26, 0.265, 270, 450) + [(0, 1.0)]]),
        "Е": (0.56, [[(0.56, 0), (0, 0), (0, 1), (0.56, 1)], [(0, 0.48), (0.48, 0.48)]]),
        "К": (0.64, [[(0, 0), (0, 1)], [(0.60, 0.0), (0.02, 0.58)], [(0.20, 0.40), (0.64, 1.0)]]),
        "М": (0.76, [[(0, 1), (0, 0), (0.38, 0.62), (0.76, 0), (0.76, 1)]]),
        "Н": (0.62, [[(0, 0), (0, 1)], [(0.62, 0), (0.62, 1)], [(0, 0.48), (0.62, 0.48)]]),
        "О": (0.64, [arc(0.32, 0.32, 0.32, 0.32, 180, 360) + arc(0.32, 0.68, 0.32, 0.32, 0, 180) + [(0, 0.32)]]),
        "Р": (0.60, [[(0, 1), (0, 0)] + arc(0.32, 0.28, 0.28, 0.28, 270, 450) + [(0, 0.56)]]),
        "С": (0.62, [arc(0.32, 0.32, 0.32, 0.32, -20, -180) + arc(0.32, 0.68, 0.32, 0.32, 180, 20)]),
        "Т": (0.66, [[(0, 0), (0.66, 0)], [(0.33, 0), (0.33, 1)]]),
        "У": (0.66, [[(0, 0), (0.35, 0.64)], [(0.66, 0), (0.30, 0.86), (0.20, 1.0), (0.04, 1.0)]]),
        "Х": (0.66, [[(0, 0), (0.66, 1)], [(0.66, 0), (0, 1)]]),
        "R": (0.60, [[(0, 1), (0, 0)] + arc(0.32, 0.27, 0.28, 0.27, 270, 450) + [(0, 0.54)], [(0.28, 0.54), (0.60, 1.0)]]),
        "U": (0.62, [[(0, 0)] + arc(0.31, 0.69, 0.31, 0.31, 180, 0) + [(0.62, 0)]]),
        "S": (0.58, [arc(0.29, 0.25, 0.27, 0.25, -25, -270) + arc(0.29, 0.75, 0.29, 0.25, -90, 155)]),
    }


SIGNS = signs()


def away(x, y, line):
    """How far each dot is from a line of points."""
    best = np.full(x.shape, 1e9)
    line = np.array(line, float)
    for a, b in zip(line[:-1], line[1:]):
        d = b - a
        long = max(float(d @ d), 1e-12)
        t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / long, 0, 1)
        best = np.minimum(best, np.hypot(x - a[0] - t * d[0], y - a[1] - t * d[1]))
    return best


def box(x, y, left, top, right, low, round_):
    dx, dy = np.abs(x - (left + right) / 2) - (right - left) / 2 + round_, np.abs(y - (top + low) / 2) - (low - top) / 2 + round_
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - round_


def row(text, region):
    y, x = np.mgrid[0:HIGH, 0:WIDE]
    x, y = (x + 0.5) / SCALE, (y + 0.5) * 112.0 / HIGH
    ink = np.full(x.shape, 1e9)

    def write(sign, middle, foot, high, thick):
        nonlocal ink
        wide, lines = SIGNS[sign]
        tall = high - thick
        for line in lines:
            points = [(middle + (px - wide / 2) * tall, foot - thick / 2 - (1 - py) * tall) for px, py in line]
            ink = np.minimum(ink, away(x, y, points) - thick / 2)

    for sign, middle in zip(text, (47, 107, 160, 213, 272, 333)):
        digit = sign.isdigit()
        write(sign, middle, 95, 76 if digit else 58, 11.5 if digit else 10)
    pitch = 42 if len(region) == 2 else 37
    for i, sign in enumerate(region):
        write(sign, 451 + (i - (len(region) - 1) / 2) * pitch, 70, 56, 9)
    for i, sign in enumerate("RUS"):
        write(sign, 414 + i * 17, 98, 18, 3.0)
    ink = np.minimum(ink, np.abs(box(x, y, 4.5, 4.5, 515.5, 107.5, 7)) - 1.3)
    ink = np.minimum(ink, np.maximum(np.abs(x - 386) - 1.3, box(x, y, 4.5, 4.5, 515.5, 107.5, 7)))
    dark = np.clip(0.5 - ink * SCALE, 0, 1)[..., None]
    colour = np.array(WHITE) * (1 - dark) + np.array(INK) * dark
    for i, shade in enumerate([(0.86, 0.86, 0.84), (0.03, 0.10, 0.50), (0.62, 0.03, 0.03)]):
        inside = np.clip(0.5 - box(x, y, 467, 80 + i * 6, 497, 86 + i * 6, 0) * SCALE, 0, 1)[..., None]
        colour = colour * (1 - inside) + np.array(shade) * inside
    raised = np.clip(0.5 - ink / 2.6, 0, 1)  # the metal rises over a couple of millimetres
    return np.concatenate([colour, raised[..., None]], 2)


def save(file, picture):
    """A plain PNG of eight bits. The colours are given as the eye sees them, not as light."""
    dots = np.round(np.clip(picture, 0, 1) * 255).astype(np.uint8)
    high, wide = dots.shape[:2]
    lines = np.concatenate([np.zeros((high, 1), np.uint8), dots.reshape(high, -1)], 1).tobytes()
    piece = lambda name, data: struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))
    with open(file, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + piece(b"IHDR", struct.pack(">IIBBBBB", wide, high, 8, 6, 0, 0, 0)) + piece(b"IDAT", zlib.compress(lines, 9)) + piece(b"IEND", b""))


if __name__ == "__main__":
    file, *own = sys.argv[sys.argv.index("--") + 1:]
    save(os.path.abspath(file), np.concatenate([row(*one) for one in ([own] if own else TEXTS)], 0))
