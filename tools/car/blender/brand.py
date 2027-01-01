"""The lettering of our own brand, Амбар, in Latin letters Barn, as it sits in chrome on a boot lid.

    blender -b --factory-startup -P tools/car/blender/brand.py -- [folder]

Drawn stroke by stroke for this game. It follows no typeface and no maker's lettering: one wire, bent into
a word, whose end runs back under it. It reads along X, stands up along Z, and the sheet it sits on lies at y = 0.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

LEAN = 0.26  # how far the letters lean, per unit of height


def bend(*points):
    """A line through cubic curves: the first point, then two handles and an end for each curve."""
    out = [points[0]]
    for i in range(1, len(points), 3):
        a, (b, c, d) = out[-1], points[i:i + 3]
        for n in range(1, 15):
            t = n / 14
            out.append(tuple((1 - t) ** 3 * a[k] + 3 * (1 - t) ** 2 * t * b[k] + 3 * (1 - t) * t * t * c[k] + t ** 3 * d[k] for k in (0, 1)))
    return out


def moved(x, *lines):
    return [[(px + x, py) for px, py in line] for line in lines]


# Each letter begins at x = 0 and reaches out to the next one. A small letter is 1 high.

def small_a(x, last=False):
    leg = bend((0.80, 1.04), (0.80, 0.80), (0.78, 0.50), (0.78, 0.26), (0.78, -0.04), (0.96, -0.06), (1.10, 0.12), (1.18, 0.22), (1.22, 0.32), (1.26, 0.46))
    return moved(x, bend((0.78, 0.82), (0.68, 0.96), (0.56, 1.02), (0.42, 1.02), (0.16, 1.02), (0.00, 0.76), (0.00, 0.48), (0.00, 0.18), (0.14, 0.00), (0.32, 0.00), (0.54, 0.00), (0.70, 0.20), (0.78, 0.44)), leg)


def small_m(x):
    return moved(x,
        bend((-0.24, 0.02), (-0.06, -0.03), (0.12, 0.00), (0.20, 0.18), (0.28, 0.44), (0.34, 0.80), (0.38, 1.02)),
        bend((0.38, 1.02), (0.44, 0.70), (0.50, 0.40), (0.58, 0.24), (0.72, 0.42), (0.86, 0.72), (0.98, 1.02)),
        bend((0.98, 1.02), (0.98, 0.80), (0.96, 0.50), (0.96, 0.26), (0.96, -0.04), (1.14, -0.06), (1.28, 0.12), (1.36, 0.22), (1.40, 0.32), (1.44, 0.46)))


def small_b(x):  # б: a ring, and the flag that rises from its left side
    return moved(x,
        bend((0.42, 0.94), (0.14, 0.94), (0.00, 0.70), (0.00, 0.46), (0.00, 0.18), (0.16, 0.00), (0.38, 0.00), (0.62, 0.00), (0.80, 0.22), (0.80, 0.50), (0.80, 0.76), (0.66, 0.94), (0.42, 0.94)),
        bend((0.01, 0.52), (-0.02, 1.00), (0.12, 1.34), (0.44, 1.44), (0.62, 1.50), (0.78, 1.52), (0.94, 1.66)),
        bend((0.77, 0.34), (0.90, 0.24), (1.00, 0.28), (1.10, 0.44)))


def small_p(x):  # the Cyrillic r, whose leg ends in the line below
    return moved(x, bend((0.02, 1.04), (0.02, 0.60), (0.01, 0.00), (-0.02, -0.34)),
        bend((0.01, 0.66), (0.12, 0.90), (0.28, 1.02), (0.44, 1.02), (0.68, 1.02), (0.80, 0.80), (0.80, 0.54), (0.80, 0.22), (0.62, 0.00), (0.38, 0.00), (0.22, 0.00), (0.08, 0.08), (0.00, 0.22)))


def small_r(x):  # the Latin one
    return moved(x, bend((0.02, 1.04), (0.02, 0.70), (0.00, 0.40), (0.00, 0.00)), bend((0.01, 0.56), (0.12, 0.86), (0.30, 1.06), (0.56, 0.98)))  # ends early: joined to an n it reads as an m


def small_n(x):
    return moved(x, bend((0.02, 1.04), (0.02, 0.70), (0.00, 0.40), (0.00, 0.00)),
        bend((0.01, 0.52), (0.14, 0.84), (0.32, 1.02), (0.50, 1.02), (0.70, 1.02), (0.74, 0.84), (0.72, 0.62), (0.70, 0.48), (0.69, 0.36), (0.69, 0.24)))


def capital_b(x):  # Б: a stem, a flag on top that waves to the right, and a round belly
    return moved(x, bend((0.20, 1.52), (0.18, 1.10), (0.15, 0.50), (0.13, 0.04)),
        bend((-0.16, 1.34), (0.02, 1.60), (0.34, 1.62), (0.62, 1.56), (0.80, 1.52), (0.96, 1.52), (1.10, 1.66)),
        bend((0.17, 0.84), (0.34, 0.96), (0.58, 0.98), (0.74, 0.88), (1.06, 0.68), (0.98, 0.02), (0.54, 0.00), (0.38, -0.01), (0.24, 0.02), (0.13, 0.10)))


def small_o(x, arm=True):  # a ring, and the arm it holds out to the next letter. Not low down, or it reads as an а
    return moved(x, *[
        bend((0.42, 1.02), (0.14, 1.02), (0.00, 0.76), (0.00, 0.48), (0.00, 0.18), (0.16, 0.00), (0.38, 0.00), (0.64, 0.00), (0.80, 0.24), (0.80, 0.54), (0.80, 0.84), (0.66, 1.02), (0.42, 1.02)),
        bend((0.62, 0.93), (0.72, 0.78), (0.92, 0.74), (1.16, 0.88))][:2 if arm else 1])


def small_k(x):
    return moved(x, bend((0.04, 1.04), (0.04, 0.70), (0.02, 0.40), (0.00, 0.00)),
        bend((0.76, 1.00), (0.58, 1.04), (0.46, 0.60), (0.03, 0.50)),
        bend((0.20, 0.54), (0.46, 0.56), (0.44, 0.02), (0.72, 0.00), (0.90, -0.01), (1.02, 0.14), (1.13, 0.36)))


def floor_line(start, right, left):
    """From the last letter round and back under the word: the snow in front of the barn."""
    x, y = start
    far = right - left
    return bend(start, (x, y - 0.24), (x + 0.16, y - 0.28), (x + 0.32, y - 0.20), (x + 0.60, y - 0.06), (x + 0.66, y - 0.36), (x + 0.40, y - 0.52), (right - far * 0.12, -0.50), (right - far * 0.28, -0.42), (right - far * 0.45, -0.36), (right - far * 0.62, -0.30), (right - far * 0.80, -0.40), (left, -0.34))


def russian():
    """Амбар. The А has the roof of a barn."""
    return [
        *moved(0, bend((-0.12, 0.10), (-0.04, -0.04), (0.10, 0.00), (0.18, 0.16), (0.34, 0.50), (0.56, 1.10), (0.76, 1.60)),
            bend((0.60, 1.42), (0.72, 1.62), (0.84, 1.62), (0.90, 1.40), (1.00, 1.00), (1.06, 0.60), (1.10, 0.26), (1.14, -0.04), (1.24, -0.02), (1.32, 0.00)),
            bend((0.28, 0.54), (0.50, 0.46), (0.80, 0.62), (1.07, 0.54))),
        *small_m(1.44), *small_b(2.86), *small_a(3.94), *small_p(5.16),
        floor_line((5.955, 0.46), 6.4, 0.55)]


def latin():
    """Barn, for everybody who does not read Russian."""
    return [
        *moved(0, bend((0.16, 1.56), (0.16, 1.10), (0.14, 0.50), (0.12, 0.00)),
            bend((-0.14, 1.36), (0.10, 1.60), (0.40, 1.64), (0.62, 1.62), (0.98, 1.58), (1.04, 0.96), (0.60, 0.88), (0.44, 0.85), (0.30, 0.86), (0.15, 0.86)),
            bend((0.60, 0.88), (1.20, 0.86), (1.22, 0.02), (0.62, 0.00), (0.44, 0.00), (0.28, 0.02), (0.13, 0.08))),
        *small_a(1.24), *small_r(2.50), *small_n(3.30),
        floor_line((4.000, 0.44), 4.5, 0.40)]


def bokom():
    """Боком, sideways: the name of the game, for the end of a film."""
    m = 4.90
    end = bend((0.98, 1.02), (0.98, 0.80), (0.96, 0.50), (0.96, 0.26), (0.96, -0.06), (1.20, -0.06), (1.42, 0.12), (1.66, 0.32), (1.98, 0.26), (1.88, -0.06),
        (1.78, -0.40), (0.90, -0.50), (-0.30, -0.44), (-1.80, -0.36), (-3.20, -0.44), (0.30 - m, -0.34))  # the last leg swings round and back under the word
    return [*capital_b(0), *small_o(1.30), *small_k(2.56), *small_o(3.72, arm=False), *small_m(m)[:2], *moved(m, end)]


WORDS = {"ambar": russian, "barn": latin, "bokom": bokom}


def even(line, step):
    """The same line with its points at equal distances of about `step`."""
    along = [0.0]
    for a, b in zip(line, line[1:]):
        along.append(along[-1] + math.dist(a, b))
    many, out, i = max(4, round(along[-1] / step)), [], 0
    for n in range(many + 1):
        want = along[-1] * n / many
        while i < len(line) - 2 and along[i + 1] < want:
            i += 1
        part = min(1.0, (want - along[i]) / max(along[i + 1] - along[i], 1e-12))
        out.append(tuple(line[i][k] + (line[i + 1][k] - line[i][k]) * part for k in (0, 1)))
    return out


def lettering(chrome, word="ambar", high=0.052, name="lettering"):
    """A word of WORDS as one object, `high` metres from its lowest to its highest point."""
    lines = [[(x + y * LEAN, y) for x, y in line] for line in WORDS[word]()]
    left = min(x for line in lines for x, _ in line)
    unit = high / (max(y for line in lines for _, y in line) - min(y for line in lines for _, y in line))
    corners, faces, around = [], [], 10
    for order, line in enumerate(lines):
        # Neighbours differ in height and in how deep they sit in the sheet, so that no two faces share a
        # place where strokes cross.
        half, thick, deep, rows = 0.086 * unit, (0.110 + 0.018 * (order % 3)) * unit, 0.0005 * (1 + order % 4), []
        points = even([((x - left) * unit, y * unit) for x, y in line], unit * 0.036)
        ring = line[0] == line[-1]  # the о has no ends
        if ring:
            points.pop()
        for i, (x, z) in enumerate(points):
            a, b = points[i - 1 if ring else max(i - 1, 0)], points[(i + 1) % len(points) if ring else min(i + 1, len(points) - 1)]
            far = math.dist(a, b)
            side = (-(b[1] - a[1]) / far, (b[0] - a[0]) / far)
            end = min(1.0, (min(i, len(points) - 1 - i) + 0.12) * unit * 0.036 / half)
            slim = 1.0 if ring else math.sqrt(1 - (1 - end) ** 2)  # rounded ends
            row = []
            for k in range(around):
                turn = math.pi * k / (around - 1)
                across, up = math.cos(turn) * half * slim, math.sin(turn) ** 0.75 * thick * slim
                row.append(len(corners))
                corners.append((x + side[0] * across, deep - up - (deep if up > 1e-6 else 0), z + side[1] * across))
            rows.append(row)
        for a, b in zip(rows, [*rows[1:], rows[0]] if ring else rows[1:]):
            faces += [(a[k], a[k + 1], b[k + 1], b[k]) for k in range(around - 1)]  # no back: it is inside the sheet
        if not ring:
            faces += [tuple(reversed(rows[0])), tuple(rows[-1])]
    made = kit.thing(name, corners, faces, chrome, 35)
    mesh = kit.bmesh.new()
    mesh.from_mesh(made.data)
    kit.bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=unit * 0.006)  # folds inside tight bends
    kit.bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(made.data)
    mesh.free()
    return made


if __name__ == "__main__":
    folder, = kit.arguments("reference/cars/brand")
    os.makedirs(folder, exist_ok=True)
    kit.fresh()
    chrome, made = kit.paint("chrome", (0.80, 0.81, 0.82), 0.07, metal=1.0), {}
    for word in WORDS:
        made[word] = lettering(chrome, word)
        kit.export(os.path.join(folder, word + ".glb"), [made[word]])
    kit.stage(sun=(35, 200), strength=0.12)
    red = kit.paint("red", (0.20, 0.006, 0.006), 0.30, coat=1.0)
    kit.thing("sheet", [(-1.5, 0, 0), (1.5, 0, 0), (1.5, 0, 1.5), (-1.5, 0, 1.5)], [(0, 1, 2, 3)], red)
    for word, one in made.items():
        for other in made.values():
            other.hide_render = other is not one
        wide = one.dimensions.x
        one.location = (-wide / 2, 0, 0.85)
        kit.shoot(os.path.join(folder, word + ".png"), (0, -1.0, 0.866), (0, 0, 0.866), size=(1400, 700), flat=0.215)
