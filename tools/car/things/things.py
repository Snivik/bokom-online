"""The things people put into any car: what hangs from the mirror, what stands on the dashboard, and what is in the cup holder.

    blender -b --factory-startup -P tools/car/things/things.py -- <folder> [names...]

writes things.gltf, things.bin and labels.png. Each thing is one object. Those that hang have their origin at the top of the
thread, those that stand at the middle of their foot, both facing whoever sits in the car. The game loads them in
game/night_drive/trinkets.gd, which also dresses the materials: they are named after what they are made of.
"""
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import kit  # noqa: E402
from shapes import block, curve, group, lathe, loft, outline, spread, sweep, unit  # noqa: E402

bpy = kit.bpy
MM = 0.001
SHEET = 1024.0  # dots of labels.png
AROUND = np.linspace(0, 2 * np.pi, 10, endpoint=False)
ROUND = np.stack([np.cos(AROUND), np.sin(AROUND)], 1)
dice_ = np.random.default_rng(7)


def paints(folder):
    made = {
        "felt_green": kit.paint("felt_green", (0.018, 0.115, 0.040), 0.95),
        "felt_grey": kit.paint("felt_grey", (0.215, 0.200, 0.185), 0.98),
        "felt_red": kit.paint("felt_red", (0.42, 0.020, 0.018), 0.95),
        "thread": kit.paint("thread", (0.62, 0.57, 0.46), 0.9),
        "fur": kit.paint("fur", (0.80, 0.78, 0.73), 1.0),
        "fur_black": kit.paint("fur_black", (0.012, 0.012, 0.013), 1.0),
        "flock_brown": kit.paint("flock_brown", (0.225, 0.100, 0.038), 1.0),
        "flock_dark": kit.paint("flock_dark", (0.040, 0.018, 0.010), 1.0),
        "leather_red": kit.paint("leather_red", (0.40, 0.014, 0.012), 0.36, coat=0.3),
        "leather_white": kit.paint("leather_white", (0.70, 0.68, 0.62), 0.45),
        "duck": kit.paint("duck", (0.86, 0.50, 0.012), 0.30, coat=0.3),
        "beak": kit.paint("beak", (0.80, 0.135, 0.008), 0.32, coat=0.3),
        "black": kit.paint("black", (0.010, 0.010, 0.011), 0.30),
        "white": kit.paint("white", (0.80, 0.79, 0.75), 0.4),
        "gold": kit.paint("gold", (0.70, 0.42, 0.10), 0.25, metal=1.0),
        "tin": kit.paint("tin", (0.66, 0.66, 0.67), 0.30, metal=1.0),
        "tube": kit.paint("tube", (0.72, 0.62, 0.30), 0.12, coat=0.5),
        "tube_red": kit.paint("tube_red", (0.62, 0.030, 0.022), 0.12, coat=0.5),
        "plastic": kit.paint("plastic", (0.016, 0.016, 0.017), 0.42),
        "clock_case": kit.paint("clock_case", (0.27, 0.275, 0.285), 0.38, metal=0.3),
        "lid": kit.paint("lid", (0.55, 0.56, 0.57), 0.22),
        "straw": kit.paint("straw", (0.70, 0.04, 0.035), 0.35),
        "paper": kit.paint("paper", (0.74, 0.71, 0.64), 0.8),
        "seed": kit.paint("seed", (0.020, 0.018, 0.017), 0.55),
        "seed_line": kit.paint("seed_line", (0.40, 0.38, 0.34), 0.6),
        "bead_blue": kit.paint("bead_blue", (0.02, 0.06, 0.42), 0.2, coat=0.6),
        "disc": kit.paint("disc", (0.75, 0.76, 0.78), 0.12, metal=1.0),
        "lcd": kit.paint("lcd", (0.22, 0.27, 0.20), 0.25),
        "labels": kit.paint("labels", (1, 1, 1), 0.55),
        "labels_tin": kit.paint("labels_tin", (1, 1, 1), 0.28, metal=0.55),
    }
    file = os.path.join(folder, "labels.png")
    os.makedirs(folder, exist_ok=True)
    subprocess.run(["magick", "-background", "none", os.path.join(HERE, "labels.svg"), "-resize", "1024x1024", "PNG24:" + file], check=True)
    for name in ("labels", "labels_tin"):
        nodes, links = made[name].node_tree.nodes, made[name].node_tree.links
        picture = nodes.new("ShaderNodeTexImage")
        picture.image = bpy.data.images.load(file, check_existing=True)
        links.new(picture.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    return made


# --- Ways of shaping --------------------------------------------------------------

def ball(at, radii, paint, turn=None, steps=16, name="ball"):
    """A stretched ball. `turn` has as rows where its own three directions point."""
    radii = np.broadcast_to(np.asarray(radii, float), 3) * MM
    a = np.linspace(0, np.pi, steps + 1)
    made = lathe(name, np.stack([np.sin(a), -np.cos(a)], 1), (0, 0, 0), paint, (0, 0, 1), steps * 2)
    places = np.array([v.co[:] for v in made.data.vertices]) * radii
    if turn is not None:
        places = places @ np.asarray(turn, float)
    made.data.vertices.foreach_set("co", (places + np.asarray(at, float) * MM).ravel())
    made.data.update()
    return made


def limb(points, radii, paint, step=2.0, name="limb"):
    """A round arm through some places, thicker and thinner, with round ends."""
    path = curve(np.asarray(points, float), step)
    far = np.linspace(0, 1, len(path))
    radii = np.interp(far, np.linspace(0, 1, len(radii)), radii)
    made = sweep(name, path * MM, [ROUND * r * MM for r in radii], paint, up=(0.31, 0.23, 0.92))
    return [made, ball(path[0], radii[0], paint, steps=8), ball(path[-1], radii[-1], paint, steps=8)]


def clay(name, lumps, paint, fine=0.9, smooth=6, most=5000):
    """Lumps pressed into one skin, as something moulded or stuffed has it."""
    made = kit.join(name, lumps)
    made.name = made.data.name = name
    kit.change(made, "REMESH", mode="VOXEL", voxel_size=fine * MM)
    kit.change(made, "SMOOTH", factor=0.5, iterations=smooth)
    kit.settle(made)
    many = sum(len(p.vertices) - 2 for p in made.data.polygons)
    if many > most:
        kit.change(made, "DECIMATE", ratio=most / many)
        kit.settle(made)
    made.data.materials.clear()
    made.data.materials.append(paint)
    for face in made.data.polygons:
        face.use_smooth = True
        face.material_index = 0
    return made


def fluffy(made, deep):
    """Short pile: every point a little in or out, so that the edge is not a line."""
    mesh = made.data
    places = np.array([v.co[:] for v in mesh.vertices])
    out = np.array([v.normal[:] for v in mesh.vertices])
    mesh.vertices.foreach_set("co", (places + out * dice_.uniform(-0.35, 1.0, (len(places), 1)) * deep * MM).ravel())
    mesh.update()
    return made


def cord(points, paint, thick=0.8, step=3.0):
    path = curve(np.asarray(points, float), step) if len(points) > 2 else spread(np.asarray(points, float), step * 3)
    return sweep("cord", path * MM, ROUND[::2] * thick * MM, paint, up=(0.31, 0.92, 0.23))


def printed(made, box, place, seam=False):
    """Lays a part of the sheet, (left, top, right, bottom) in dots, on to a thing. `place` gives shares of it, from the
    lower left corner, for places in millimetres. With a `seam` the picture goes all the way round."""
    mesh = made.data
    layer = mesh.uv_layers.new(name="UVMap") if not mesh.uv_layers else mesh.uv_layers[0]
    places = np.array([v.co[:] for v in mesh.vertices]) / MM
    corner = np.empty(len(mesh.loops), int)
    mesh.loops.foreach_get("vertex_index", corner)
    share = np.asarray(place(places), float)[corner]
    for face in mesh.polygons if seam else ():  # the face across it must not run back over the whole picture
        those = list(face.loop_indices)
        if np.ptp(share[those, 0]) > 0.5:
            share[those, 0] += share[those, 0] < 0.5
    u = (box[0] + share[:, 0] * (box[2] - box[0])) / SHEET
    v = 1 - (box[3] - share[:, 1] * (box[3] - box[1])) / SHEET
    layer.data.foreach_set("uv", np.stack([u, v], 1).ravel())
    return made


def around(low, high, turned=0.25):
    """Round a cup or can: the middle of the left half of its label looks at the driver."""
    def place(p):
        a = np.arctan2(p[:, 0], -p[:, 1]) / (2 * np.pi)
        return np.stack([(a + turned) % 1.0, (p[:, 2] - low) / (high - low)], 1)
    return place


# --- What hangs from the mirror ------------------------------------------------------

def tree(p):
    """Two sheets of green felt sewn together, with a red star. Somebody made it at school."""
    half = [(0, 0), (9, -15), (5.5, -14), (16, -31), (10.5, -30), (23, -51), (15, -50), (29, -73), (4.5, -72), (4.5, -82), (0, -82)]
    line = np.array(half + [(-x, z) for x, z in half[-2:0:-1]], float)[::-1]
    top = np.array([0, 0, -52.0])
    made = []
    corners = np.array([[x, y, z] for y in (-1.8, 1.8) for x, z in line]) + top
    n = len(line)
    body = kit.thing("felt", (corners * MM).tolist(), [tuple(range(n))[::-1], tuple(range(n, 2 * n)), *[(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]], p["felt_green"], None)
    kit.change(body, "BEVEL", width=0.0012, segments=2, limit_method="ANGLE")
    kit.settle(body)
    made.append(body)
    inner = line * 0.86 + [0, -6.0]
    for side in (-1, 1):
        for a, b in zip(inner, np.roll(inner, -1, 0)):  # stitches
            if np.linalg.norm(b - a) < 6:
                continue
            path = spread(np.array([a, b]), 4.0)
            for k in range(len(path) - 1):
                c, d = path[k] * 0.8 + path[k + 1] * 0.2, path[k] * 0.2 + path[k + 1] * 0.8
                made.append(sweep("stitch", (np.array([[c[0], side * 1.9, c[1]], [d[0], side * 1.9, d[1]]]) + top) * MM, ROUND[::2] * 0.42 * MM, p["thread"], up=(0, 1, 0)))
        for x, z, paint in ((-4, -24, "gold"), (6, -40, "leather_red"), (-9, -45, "bead_blue"), (-15, -64, "leather_red"), (3, -61, "gold"), (17, -66, "bead_blue")):
            made.append(ball((x, side * 2.6, z + top[2]), 2.1, p[paint], steps=8))
    a = np.radians(90 + 36 * np.arange(10))
    r = np.where(np.arange(10) % 2, 3.4, 8.0)
    star = np.stack([r * np.cos(a), r * np.sin(a)], 1)
    tips = np.r_[[[x, 0, z] for x, z in star], [[0, -2.4, 0], [0, 2.4, 0]]] + top + [0, 0, 3]
    made.append(kit.thing("star", (tips * MM).tolist(), [f for k in range(10) for f in ((k, 10, (k + 1) % 10), ((k + 1) % 10, 11, k))], p["leather_red"], None))
    made.append(cord([(0, 0, 0), (0, 0, -44)], p["thread"], 0.6))
    return group("toy_tree", made)


def furry_dice(p):
    """Two cubes of plush on one cord, one lower than the other."""
    made = []
    for at, turn, numbers in (((-17, 4, -88), (0.35, 0.25, 0.5), (5, 3, 1)), ((19, -3, -122), (-0.3, 0.2, -0.45), (6, 2, 4))):
        a, b, c = turn
        z = unit([a * 0.4, b * 0.4, 1.0])
        x = unit(np.cross([np.sin(c), np.cos(c), 0], z))
        axes = np.array([x, np.cross(z, x), z])
        size = 36.0
        one = block("die", np.array([size] * 3) * MM, (0, 0, 0), p["fur"], 6 * MM, 4)
        kit.change(one, "SUBSURF", levels=3, render_levels=3, subdivision_type="SIMPLE")
        kit.settle(one)
        kit.change(one, "REMESH", mode="VOXEL", voxel_size=1.45 * MM)
        kit.settle(one)
        fluffy(one, 1.5)
        for face in one.data.polygons:
            face.use_smooth = True
        parts = [one]
        spots = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, 1), (-1, 1), (1, -1)], 5: [(-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)], 6: [(-1, -1), (1, 1), (-1, 1), (1, -1), (-1, 0), (1, 0)]}
        for axis, sign, number in ((1, -1, numbers[0]), (1, 1, 7 - numbers[0]), (0, 1, numbers[1]), (0, -1, 7 - numbers[1]), (2, 1, numbers[2]), (2, -1, 7 - numbers[2])):
            way = np.zeros(3)
            way[axis] = sign
            u = np.roll(np.abs(way), 1)
            v = np.cross(way, u)
            for s, t in spots[number]:
                dot = ball((0, 0, 0), (4.0, 4.0, 2.6), p["fur_black"], np.array([u, v, way]), 8)
                fluffy(dot, 0.4)
                dot.location = (way * (size / 2 + 1.1) + (u * s + v * t) * 9.0) * MM
                kit.settle(dot)
                parts.append(dot)
        die = group("die", parts)
        places = np.array([v.co[:] for v in die.data.vertices]) @ axes + np.array(at) * MM
        die.data.vertices.foreach_set("co", places.ravel())
        die.data.update()
        made.append(die)
        top = np.array(at) + z * (size / 2 + 1)
        made.append(cord([(0, 0, -30), (0, 0, -44) if at[0] < 0 else (2, 0, -60), top + [0, 0, 6], top], p["thread"], 1.0))
    made.append(cord([(0, 0, 0), (0, 0, -30)], p["thread"], 1.0))
    made.append(ball((0, 0, -30), 2.4, p["thread"], steps=8))
    return group("toy_dice", made)


def disc(p):
    """A small one, eight centimetres. Printed on one side, and the other throws the street lamps about."""
    middle = -40.0 - 34.0
    made = []
    r = np.array([7.5, 12, 18, 25, 32, 39.4])
    for side, paint in ((1, "labels"), (-1, "disc")):  # what is printed goes first, or joining would lose where
        a = np.linspace(0, 2 * np.pi, 72, endpoint=False)
        rows = np.stack([np.stack([np.cos(a) * far, np.full(72, side * 0.6), middle + np.sin(a) * far], 1) for far in r]) * MM
        one = loft("face", rows, p[paint], caps=False, look=(0, side, 0), smooth=None)
        if paint == "labels":  # read from the other side
            printed(one, (512, 700, 824, 1012), lambda q: np.stack([0.5 - q[:, 0] / 80, 0.5 + (q[:, 2] - middle) / 80], 1))
        made.append(one)
    for rim in (7.5, 39.4):
        made.append(lathe("rim", np.array([(rim - 0.3, -0.6), (rim + 0.3, -0.6), (rim + 0.3, 0.6), (rim - 0.3, 0.6)]) * MM, (0, 0, middle * MM), p["lid"], (0, 1, 0), 72, closed=True))
    made.append(cord([(0, 0, 0), (0, 0, middle + 41)], p["thread"], 0.6))
    made.append(sweep("loop", np.array([(0, -1.4, middle + 41), (0, -1.5, middle + 24), (0, -1.2, middle + 7.4), (0, 1.2, middle + 7.4), (0, 1.5, middle + 24), (0, 1.4, middle + 41)]) * MM, ROUND[::2] * 0.6 * MM, p["thread"], up=(1, 0, 0), closed=True, caps=False))
    return group("toy_disc", made)


def gloves(p):
    """A pair of little boxing gloves, tied together by their laces."""
    made = []
    for side in (-1, 1):
        at = np.array([side * 13.0, side * 2.0, -98.0 - 6 * (side > 0)])
        lean = side * 0.16
        turn = np.array([[np.cos(lean), 0, np.sin(lean)], [0, 1, 0], [-np.sin(lean), 0, np.cos(lean)]])
        lumps = [ball((0, 0, -8), (12.5, 10.5, 14), p["leather_red"]), ball((0, -2.5, -15), (12, 10, 9.5), p["leather_red"]), *limb([(0, 0, 14), (0, 0, 2)], (8.4, 10), p["leather_red"]),
                 *limb([(-side * 9, -4, 2), (-side * 12.5, -6, -6), (-side * 9.5, -8, -14)], (4.6, 5.0, 4.4), p["leather_red"])]
        parts = [clay("mitt", lumps, p["leather_red"], 0.9, 5, 3200)]
        parts.append(lathe("cuff", np.array([(8.6, 9), (9.6, 10), (9.9, 14), (9.6, 21), (8.6, 22), (7.0, 21), (7.0, 12)]) * MM, (0, 0, 0), p["leather_white"], (0, 0, 1), 28, closed=True))
        for k in range(3):
            parts.append(cord([(-4, -9.6 - 0.2 * k, 11 + 3.5 * k), (0, -10.6, 12.6 + 3.5 * k), (4, -9.6 - 0.2 * k, 14 + 3.5 * k)], p["thread"], 0.6))
        one = group("glove", parts)
        places = np.array([v.co[:] for v in one.data.vertices]) @ turn + at * MM
        one.data.vertices.foreach_set("co", places.ravel())
        one.data.update()
        made.append(one)
        made.append(cord([(0, 0, -42), (side * 4, 0, -60), at + [0, -4, 22]], p["leather_white"], 0.9))
    made += [cord([(0, 0, 0), (0, 0, -42)], p["leather_white"], 0.9), ball((0, 0, -42), (3.2, 2.6, 2.6), p["leather_white"], steps=8)]
    return group("toy_gloves", made)


def boots(p):
    """Two felt boots, as grandmothers knit and sell them, with a red stripe."""
    made = []
    for side in (-1, 1):
        at = np.array([side * 11.0, -side * 3.0, -100.0 - 9 * (side < 0)])
        a = side * 0.5
        turn = np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1]])
        lumps = [*limb([(0, 3, 40), (0, 3, 24), (0, 3, 8)], (9.2, 8.4, 9.4), p["felt_grey"]), ball((0, 3, 7), (9.6, 10.4, 8), p["felt_grey"]), *limb([(0, 2, 7.6), (0, -8, 7.0), (0, -15, 6.6)], (8.2, 7.4, 6.8), p["felt_grey"])]
        shell = clay("boot", lumps, p["felt_grey"], 0.9, 7, 3000)
        places = np.array([v.co[:] for v in shell.data.vertices])
        places[:, 2] = np.clip(places[:, 2], 0.4 * MM, 41.0 * MM)  # flat soles, and cut off straight at the top
        shell.data.vertices.foreach_set("co", places.ravel())
        fluffy(shell, 0.35)
        parts = [shell, lathe("hollow", np.array([(6.9, 41.3), (6.6, 40.6), (0.02, 40.4)]) * MM, (0, 3 * MM, 0), p["black"], (0, 0, 1), 24)]
        for z, r in ((37, 9.5), (33.5, 9.3)):
            parts.append(lathe("stripe", np.array([(r - 1, z - 1.0), (r + 0.5, z - 0.9), (r + 0.8, z), (r + 0.5, z + 0.9), (r - 1, z + 1.0)]) * MM, (0, 3 * MM, 0), p["felt_red"], (0, 0, 1), 28))
        for k in range(3):  # a snowflake in three stitches
            b = k * np.pi / 3
            parts.append(cord([(np.cos(b) * 3.4, -5.9 - 0.2, 21 + np.sin(b) * 3.4), (0, -6.3, 21), (-np.cos(b) * 3.4, -5.9 - 0.2, 21 - np.sin(b) * 3.4)], p["leather_white"], 0.5))
        one = group("boot", parts)
        places = np.array([v.co[:] for v in one.data.vertices]) @ turn + at * MM
        one.data.vertices.foreach_set("co", places.ravel())
        one.data.update()
        made.append(one)
        made.append(cord([(0, 0, -38), (side * 3, 0, -48), at + np.array([0, 9, 44]) @ turn, at + np.array([0, 10, 38]) @ turn], p["felt_red"], 1.0))
    made += [cord([(0, 0, 0), (0, 0, -38)], p["felt_red"], 1.0), ball((0, 0, -38), 2.6, p["felt_red"], steps=8)]
    return group("toy_boots", made)


def devil(p):
    """Woven from the tubes of drips, as people do in hospital to pass the time."""
    TUBE = 1.75
    made = []

    def tube(points, paint="tube", step=1.6, r=TUBE):
        made.append(sweep("tube", curve(np.asarray(points, float), step) * MM, ROUND * r * MM, p[paint], up=(0.31, 0.62, 0.72)))

    def wound(at, radii, turns, paint="tube"):
        """One tube wound round a ball, from the top down."""
        t = np.linspace(0.05, 0.95, int(turns * 18))
        high = np.cos(np.pi * t)
        out = np.sin(np.pi * t)
        a = 2 * np.pi * turns * t
        path = np.stack([np.cos(a) * out * radii[0], np.sin(a) * out * radii[1], high * radii[2]], 1) + at
        made.append(sweep("coil", path * MM, ROUND * TUBE * MM, p[paint], up=(0, 0, 1)))

    def twisted(points, turns, ends=True):
        """Two tubes round each other."""
        path = curve(np.asarray(points, float), 1.6)
        t = np.linspace(0, 1, len(path))
        way = unit(np.gradient(path, axis=0))
        one = unit(np.cross(way, (0.1, 1, 0.05)))
        two = np.cross(way, one)
        for half in (0, np.pi):
            a = 2 * np.pi * turns * t + half
            made.append(sweep("strand", (path + (one * np.cos(a)[:, None] + two * np.sin(a)[:, None]) * TUBE * 0.95) * MM, ROUND * TUBE * MM, p["tube"], up=(0.31, 0.62, 0.72)))
        if ends:
            made.append(ball(path[-1], (3.6, 3.6, 3.2), p["tube_red"], steps=8))

    wound(np.array([0, 0, -56.0]), (8.6, 8.0, 9.6), 5.5)
    wound(np.array([0, 0, -81.0]), (7.4, 6.6, 14.5), 8)
    made.append(ball((0, 0, -56), (8.0, 7.4, 9), p["tube"], steps=10))
    made.append(ball((0, 0, -81), (6.8, 6.0, 14), p["tube"], steps=10))
    for side in (-1, 1):
        twisted([(side * 6, 0, -72), (side * 13, -1, -74), (side * 17, -4, -83), (side * 14, -9, -90)], 3)
        twisted([(side * 4, 0, -92), (side * 7, -1, -102), (side * 6, 0, -114), (side * 9, -5, -117)], 3.5)
        tube([(side * 4, 0, -50), (side * 7, 0, -43), (side * 11.5, -1, -39), (side * 12.5, -2, -33)], "tube_red")
        made.append(ball((side * 12.5, -2, -33), TUBE, p["tube_red"], steps=6))
        made.append(ball((side * 3.7, -8.4, -53.5), 2.6, p["white"], steps=10))
        made.append(ball((side * 3.4, -10.4, -53.7), 1.3, p["black"], steps=8))
    made.append(ball((0, -10.6, -57.5), (1.9, 2.4, 1.9), p["tube_red"], steps=8))
    tube([(-5, -8.6, -60.5), (-2, -10.0, -62.6), (2, -10.0, -62.6), (5, -8.6, -60.5)], "tube_red", r=0.9)
    tube([(0, 5, -91), (2, 13, -97), (12, 18, -102), (20, 13, -99), (22, 9, -89)], "tube_red")
    tip = np.array([(22, 9, -80), (18.4, 9, -90.5), (22, 9, -88.4), (25.6, 9, -90.5)])
    made.append(kit.thing("tip", (np.r_[tip + [0, -0.9, 0], tip + [0, 0.9, 0]] * MM).tolist(), [(0, 1, 2), (0, 2, 3), (6, 5, 4), (7, 6, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], p["tube_red"], None))
    made.append(cord([(0, 0, 0), (0, 0, -47)], p["thread"], 0.6))
    return group("toy_devil", made)


# --- What stands on the dashboard ------------------------------------------------------

def duck(p):
    lumps = [ball((0, 3, 17), (19, 25, 16), p["duck"]), ball((0, -9, 20), (15.5, 15, 14.5), p["duck"]), *limb([(0, 20, 21), (0, 28, 27), (0, 32, 34)], (10, 6.5, 2.6), p["duck"]),
             ball((0, -10, 31), (10, 10, 10), p["duck"]), ball((0, -13, 43), (13.2, 13.6, 13), p["duck"])]
    for side in (-1, 1):
        lumps.append(ball((side * 15.6, 7, 19), (4.4, 14.0, 8.2), p["duck"], np.array([[1, 0, 0], [0, 0.94, 0.34], [0, -0.34, 0.94]])))
    body = clay("body", lumps, p["duck"], 0.9, 6, 6000)
    places = np.array([v.co[:] for v in body.data.vertices])
    places[:, 2] = np.maximum(places[:, 2], 1.0 * MM)  # it stands on a flat foot
    body.data.vertices.foreach_set("co", places.ravel())
    beak = clay("beak", [ball((0, -27.5, 41.5), (7.6, 8.4, 2.3), p["beak"], np.array([[1, 0, 0], [0, 0.97, -0.24], [0, 0.24, 0.97]])), ball((0, -26, 39.0), (6.4, 6.6, 1.9), p["beak"]), ball((0, -24, 40.6), (6.2, 5, 3.6), p["beak"])], p["beak"], 0.5, 2, 1400)
    made = [body, beak]
    for side in (-1, 1):
        way = unit([side * 0.52, -0.80, 0.30])
        made.append(ball(np.array([0, -13, 43]) + way * 12.4, (2.7, 2.7, 2.7), p["black"], steps=10))
        made.append(ball(np.array([0, -13, 43]) + way * 14.4 + [side * 0.7, -0.6, 1.1], 0.8, p["white"], steps=6))
    made.append(lathe("pad", np.array([(0.01, 0), (13, 0), (13, 1.2), (0.01, 1.2)]) * MM, (0, 2 * MM, 0), p["black"], (0, 0, 1), 24))
    return group("dash_duck", made)


NECK = np.array([0.0, -13.0, 47.0])  # the dog's head hangs here on a wire hook


def dog(p):
    """A sitting dog covered in flock. Its head is a thing of its own, hung in the neck, so that it nods."""
    coat = p["flock_brown"]
    lumps = [*limb([(0, 14, 14), (0, 4, 24), (0, -8, 38)], (15, 13.5, 10.5), coat)]
    for side in (-1, 1):
        lumps += [ball((side * 11, 12, 11), (8, 13, 11), coat), *limb([(side * 13, 4, 4.4), (side * 14, -10, 4)], (4.6, 4.2), coat), *limb([(side * 7.5, -9, 32), (side * 7.5, -14, 16), (side * 7.5, -15, 5)], (6.0, 4.6, 4.2), coat), ball((side * 7.5, -18, 3.8), (4.8, 7, 3.6), coat)]
    lumps += limb([(0, 26, 6), (10, 33, 5), (20, 29, 5)], (4.2, 3.6, 2.6), coat)
    body = clay("coat", lumps, coat, 1.0, 5, 6000)
    places = np.array([v.co[:] for v in body.data.vertices])
    places[:, 2] = np.maximum(places[:, 2], 0.6 * MM)
    body.data.vertices.foreach_set("co", places.ravel())
    fluffy(body, 0.25)
    made = [body, ball((0, -16.6, 27), (5.6, 3.6, 8.4), p["leather_white"], np.array([[1, 0, 0], [0, 0.88, 0.47], [0, -0.47, 0.88]]))]
    way = unit([0, -0.42, 0.9])
    made.append(lathe("collar", np.array([(10.2, -2), (12.2, -2), (12.7, 0), (12.2, 2), (10.2, 2)]) * MM, np.array([0, -8.4, 39.5]) * MM, p["leather_red"], way, 28, closed=True))
    made.append(ball((0, -20.8, 33.6), 3.0, p["gold"], steps=10))
    body = group("dash_dog", made)

    lumps = [ball((0, -4, 8), (13.2, 14.5, 12.4), coat), *limb([(0, -12, 5), (0, -24, 2)], (9.4, 7.4), coat), ball((0, -22, -2.4), (6.4, 7.6, 4), coat)]
    skull = fluffy(clay("skull", lumps, coat, 0.9, 5, 3600), 0.25)
    made = [skull, ball((0, -31, 5.6), (4.2, 3.2, 3.2), p["black"], steps=10), *limb([(0, 0, 6), (0, 0, -4)], (4, 4), p["black"])]
    for side in (-1, 1):
        ear = clay("ear", [ball((side * 14.2, -1, 2), (2.8, 8, 12.5), p["flock_dark"], np.array([[0.97, 0, side * 0.24], [0, 1, 0], [-side * 0.24, 0, 0.97]])), ball((side * 11, -1, 14), (4, 6, 3.6), p["flock_dark"])], p["flock_dark"], 0.8, 4, 900)
        made += [ear, ball((side * 5.8, -16.0, 12.2), 2.5, p["black"], steps=10), ball((side * 5.6 + 0.8, -18.2, 13.0), 0.7, p["white"], steps=6)]
    made.append(cord([(-5.5, -28.0, -0.6), (0, -31.0, 0.2), (5.5, -28.0, -0.6)], p["flock_dark"], 0.6))
    head = group("dash_dog_head", made)
    head.location = NECK * MM
    return [body, head]


def clock(p):
    """The time and the cold outside, from the same market as everything else. The game writes on the glass."""
    lean = np.radians(20)
    up = np.array([0, np.sin(lean), np.cos(lean)])
    out = np.array([0, -np.cos(lean), np.sin(lean)])
    axes = np.array([(1, 0, 0), -out, up])
    middle = up * 17 + [0, 0, 1.5]
    case = block("case", np.array([66, 11, 34]) * MM, middle * MM, p["clock_case"], 3 * MM, 3, axes)
    line = outline(-28, 28, -9, 12, 1.5)
    ring = np.array([middle + out * 5.6 + np.array([1, 0, 0]) * x + up * z for x, z in line])
    glass = kit.thing("glass", (ring * MM).tolist(), [tuple(range(len(ring)))], p["lcd"], None)
    if glass.data.polygons[0].normal @ __import__("mathutils").Vector(out) < 0:
        glass.data.flip_normals()
    printed(glass, (0, 0, SHEET, SHEET), lambda q: np.stack([(q[:, 0] + 28) / 56, ((q - middle) @ up + 9) / 21], 1))
    made = [glass, case]
    frame = np.array([middle + out * 5.6 + np.array([1, 0, 0]) * x + up * z for x, z in outline(-28.8, 28.8, -9.8, 12.8, 2)])
    made.append(sweep("frame", frame * MM, ROUND * 0.9 * MM, p["plastic"], up=out, closed=True, caps=False))
    for x in (-18, 0, 18):
        made.append(block("key", np.array([9, 2, 2.6]) * MM, (middle + out * 5.6 + np.array([x, 0, 0]) - up * 12.8) * MM, p["plastic"], 0.6 * MM, 2, axes))
    made.append(block("foot", np.array([50, 17, 3]) * MM, np.array([0, 3, 1.5]) * MM, p["plastic"], 0.8 * MM, 2))
    return group("dash_clock", made)


# --- The holder and what is in it --------------------------------------------------------

RING = 41.0  # inside of the ring
SHELF, TOP = 4.0, 74.0  # heights of its floor and of the ring's upper edge
BALL = 28.0  # from the glass of the phone back to the ball of its holder, and from the dashboard up to the other one


def holder(p):
    made = [lathe("tray", np.array([(RING - 6, 0), (RING + 1, 0), (RING + 2, 2), (RING + 0.5, 7), (RING - 1.0, 7), (RING - 2.5, 4), (0.02, 4)]) * MM, (0, 0, 0), p["plastic"], (0, 0, 1), 48)]
    made.append(lathe("ring", np.array([(RING, 60), (RING + 2.4, 60), (RING + 3.4, 62), (RING + 3.4, 72), (RING + 2.4, 74), (RING, 74), (RING - 0.6, 72), (RING - 0.6, 62)]) * MM, (0, 0, 0), p["plastic"], (0, 0, 1), 48, closed=True))
    for a in (0.0, np.pi * 0.5, np.pi):
        out = np.array([np.cos(a), np.sin(a), 0])
        made.append(block("leg", np.array([3, 13, 58]) * MM, (out * (RING + 1.6) + [0, 0, 32]) * MM, p["plastic"], 1.1 * MM, 2, np.array([out, np.cross((0, 0, 1), out), (0, 0, 1)])))
    return group("holder", made)


def strap(p):
    """What holds it on the Öre: up over the lip of the dashboard and into the air vent. Places on that dashboard, measured
    from the foot of the holder: forward and up."""
    line = curve(np.array([(0, 45.6, 60), (0, 46.2, 84), (0, 50.5, 94), (0, 77, 105.5), (0, 106, 126.5), (0, 136, 141.0), (0, 156, 148.0)], float), 4.0)
    flat = outline(-10, 10, -1.3, 1.3, 1.2, 3)
    made = [sweep("strap", line * MM, flat * MM, p["plastic"], up=np.cross(unit(np.gradient(line, axis=0)), (-1, 0, 0)))]
    made.append(block("clip", np.array([24, 12, 9]) * MM, np.array([0, 160, 147]) * MM, p["plastic"], 2 * MM, 3))
    return group("holder_strap", made)


def ribbon(line, thick, many=4):
    """A strip of sheet seen from its edge, as a closed line with round ends."""
    line = np.asarray(line, float)
    way = unit(np.gradient(line, axis=0))
    side = np.stack([-way[:, 1], way[:, 0]], 1) * thick / 2
    out = [line + side]
    for at, a, sign in ((line[-1], side[-1], 1), (line[0], -side[0], -1)):
        turn = np.pi * np.arange(1, many) / many
        ahead = np.array([a[1], -a[0]])
        out.append(at + np.cos(turn)[:, None] * a + np.sin(turn)[:, None] * ahead)
        if sign > 0:
            out.append((line - side)[::-1])
    return np.concatenate(out)


def cradle(p):
    """What holds a phone of 72 by 136 by 9 mm, whose glass is at 0 and looks at the driver: a plate behind it, two jaws
    that a spring pulls together, a ledge below, and the socket of a ball joint at the back. Only its rubber touches it."""
    made = [sweep("plate", np.array([(0, 13.7, z) for z in (-40.0, -39.2, -38, 26, 27.2, 28.0)]) * MM,
                  [outline(-24 + i, 24 - i, -2.2 + i * 0.6, 2.2 - i * 0.6, 1.4 - i * 0.5) * MM for i in (1.4, 0.4, 0, 0, 0.4, 1.4)], p["plastic"], up=(0, 1, 0))]
    made.append(block("cushion", np.array([36, 1.2, 52]) * MM, np.array([0, 11.1, -6]) * MM, p["black"], 0.5 * MM, 2))
    clasp = curve(np.array([(18, 14.4), (34, 14.4), (38.0, 12.6), (39.2, 9), (39.2, 2.0), (38.3, -0.6), (35.6, -1.5)]), 1.5)
    for s in (-1, 1):
        ends = [(-10.0, 0.62), (-9.4, 0.88), (-8.4, 1.0), (16.4, 1.0), (17.4, 0.88), (18.0, 0.62)]
        made.append(sweep("jaw", np.array([(0, 0, z) for z, _ in ends]) * MM, [ribbon(clasp * [s, 1], 2.8 * k) * MM for _, k in ends], p["plastic"], up=(0, 1, 0)))
        made.append(block("grip", np.array([1.75, 7.0, 24]) * MM, np.array([s * 36.95, 6.0, 4]) * MM, p["black"], 0.6 * MM, 2))
        foot = curve(np.array([(14.4, -34), (14.4, -62), (12.9, -69.2), (9, -71.4), (2.0, -71.4), (-0.9, -70.2), (-1.6, -67.2)]), 1.5)
        across = [(-6.0, 0.62), (-5.4, 0.88), (-4.6, 1.0), (4.6, 1.0), (5.4, 0.88), (6.0, 0.62)]
        made.append(sweep("ledge", np.array([(s * 15 + x, 0, 0) for x, _ in across]) * MM, [ribbon(foot * [1, 1], 2.8 * k) * MM for _, k in across], p["plastic"], up=(0, 0, 1)))
        made.append(block("rest", np.array([10.4, 7.0, 1.75]) * MM, np.array([s * 15, 6.0, -69.0]) * MM, p["black"], 0.6 * MM, 2))
    made.append(lathe("neck", np.array([(0.02, 15), (15, 15), (15, 17.4), (14, 18.4), (8.4, 19.4), (6.4, 21.5), (6.0, 25), (0.02, 25)]) * MM, (0, 0, 0), p["plastic"], (0, 1, 0), 40))
    made.append(ball((0, BALL, 0), 8, p["black"], steps=14))
    return group("phone_cradle", made)


def sucker(p):
    """The foot it stands on: a cup of soft rubber, a hard cap over it with the lever that pulls it tight, and a ball."""
    made = [lathe("cup", np.array([(0.02, 0.2), (20.5, 0.2), (22.6, 0.4), (23.0, 1.1), (21.6, 2.2), (18.6, 3.6), (0.02, 3.6)]) * MM, (0, 0, 0), p["black"], (0, 0, 1), 56)]
    made.append(lathe("cap", np.array([(0.02, 3.4), (18.4, 3.4), (19.2, 4.2), (19.2, 9.6), (18.2, 11.0), (15.6, 11.8), (8.6, 12.6), (6.6, 14.4), (6.0, 18), (6.0, 24), (0.02, 24)]) * MM, (0, 0, 0), p["plastic"], (0, 0, 1), 56))
    lever = curve(np.array([(15.0, 7.4), (21.0, 7.4), (24.5, 8.4), (27.5, 10.6)]), 1.5)
    ends = [(-7.0, 0.6), (-6.4, 0.88), (-5.6, 1.0), (5.6, 1.0), (6.4, 0.88), (7.0, 0.6)]
    made.append(sweep("lever", np.array([(x, 0, 0) for x, _ in ends]) * MM, [ribbon(lever * [-1, 1], 2.4 * k) * MM for _, k in ends], p["plastic"], up=(0, 0, 1)))
    made.append(ball((0, 0, BALL), 8, p["black"], steps=14))
    return group("phone_foot", made)


def coins(p):
    """A shallow bowl that hangs in the ring. The game puts the coins in: they slide."""
    made = [lathe("bowl", np.array([(0.02, 66), (33, 66), (35.5, 67), (36.6, 71), (37.0, 75.2), (43.4, 75.2), (43.8, 74.4), (39.6, 74.2), (38.4, 64), (0.02, 64)]) * MM, (0, 0, 0), p["plastic"], (0, 0, 1), 56)]
    return group("cup_change", made)


def can(p):
    r, high = 26.4, 128.0
    side = lathe("side", np.array([(r, 8), (r, 40), (r, 80), (r, high - 12)]) * MM, (0, 0, SHELF * MM), p["labels_tin"], (0, 0, 1), 64)
    printed(side, (0, 0, 1024, 400), around(SHELF + 8, SHELF + high - 12), True)
    made = [side, lathe("foot", np.array([(0.02, 5), (14, 3.4), (20, 0.4), (21.4, 0), (23, 0.6), (r, 8)]) * MM, (0, 0, SHELF * MM), p["tin"], (0, 0, 1), 64)]
    made.append(lathe("shoulder", np.array([(r, high - 12), (25.4, high - 7), (23.4, high - 2.4), (23.6, high - 1), (24.2, high), (23.4, high + 0.6), (22.4, high - 0.4), (21.8, high - 4.6), (0.02, high - 4.2)]) * MM, (0, 0, SHELF * MM), p["tin"], (0, 0, 1), 64))
    top = SHELF + high - 4.0
    hole = np.stack([np.cos(AROUND) * 6.4, -11 + np.sin(AROUND) * 8.0], 1)
    made.append(loft("hole", [np.c_[hole, np.full(10, top + 0.25)] * MM, np.c_[hole * 0.02 + [0, -11], np.full(10, top + 0.25)] * MM], p["black"], look=(0, 0, 1), caps=False))
    loop = [(0, -5, top + 1.4), (6, 0, top + 1.8), (6.6, 8, top + 2.6), (0, 13, top + 3.0), (-6.6, 8, top + 2.6), (-6, 0, top + 1.8)]
    ring = curve(np.array([*loop, loop[0]], float), 2.0)[:-1]
    made.append(sweep("pull", ring * MM, ROUND * [1.8 * MM, 0.8 * MM], p["tin"], up=(0, 0, 1), closed=True, caps=False))
    made.append(ball((0, 1, top + 1.2), (3, 3, 1.2), p["tin"], steps=8))
    return group("cup_can", made)


def paper_cup(p, foot, top, high, box, low=None, up=None):
    """The wall of a paper cup, with what is printed on it."""
    wide = lambda z: foot + (top - foot) * z / high
    made = [lathe("inside", np.array([(0.02, 3), (foot - 1, 3), (top - 0.6, high)]) * MM, (0, 0, SHELF * MM), p["paper"], (0, 0, 1), 56)]
    if low is None:
        low, up = 0, high
    else:
        made.append(lathe("wall", np.array([(wide(z), z) for z in (0, high)]) * MM, (0, 0, SHELF * MM), p["paper"], (0, 0, 1), 56))
    out = 0.0 if low == 0 else 0.8
    sleeve = lathe("print", np.array([(wide(z) + out, z) for z in np.linspace(low, up, 4)]) * MM, (0, 0, SHELF * MM), p["labels"], (0, 0, 1), 56)
    printed(sleeve, box, around(SHELF + low, SHELF + up, 0.25 if box[2] > 600 else 0.5), True)
    if out:
        for z in (low, up):
            made.append(lathe("edge", np.array([(wide(z) - 0.2, z), (wide(z) + out, z)]) * MM, (0, 0, SHELF * MM), p["paper"], (0, 0, 1), 56))
    return [sleeve, *made]  # first, or joining would lose where the print goes


def cola(p):
    high = 118.0
    made = paper_cup(p, 30, 43, high, (0, 400, 1024, 700))
    lid = np.array([(43, high - 5), (45, high - 5), (45.6, high - 1), (45.2, high + 3), (43.6, high + 3.4), (41.0, high + 1.4), (38, high + 1.0), (36, high + 4.6), (0.02, high + 4.8)])
    made.append(lathe("lid", lid * MM, (0, 0, SHELF * MM), p["lid"], (0, 0, 1), 56))
    top = SHELF + high + 4.8
    straw = spread(np.array([(2, 2, 40), (6, 6, top + 38)], float), 6)
    bent = curve(np.array([(6, 6, top + 38), (5.6, 5.0, top + 44), (1.0, -2.0, top + 50), (-7, -12, top + 54)], float), 2.0)
    path = np.r_[straw, bent[1:]]
    made.append(sweep("straw", path * MM, ROUND * 3.2 * MM, p["straw"], up=(0.9, -0.3, 0.1), caps=False))
    for k in range(5):
        c = straw[-1] + (straw[-1] - straw[-2]) / 6 * (-k * 1.6)
        made.append(lathe("fold", np.array([(3.2, -0.5), (3.8, 0), (3.2, 0.5)]) * MM, c * MM, p["straw"], straw[-1] - straw[-2], 14))
    return group("cup_cola", made)


def coffee(p):
    high = 108.0
    made = paper_cup(p, 28.5, 39.5, high, (0, 700, 512, 860), 50, 98)
    lid = np.array([(39.5, high - 5), (41.6, high - 5), (42.0, high - 1), (41.2, high + 1.4), (38.6, high + 1.8), (37.4, high + 10), (36.4, high + 11.4), (34.6, high + 11), (33.6, high + 6.4), (0.02, high + 6.2)])
    made.append(lathe("lid", lid * MM, (0, 0, SHELF * MM), p["plastic"], (0, 0, 1), 56))
    made.append(ball((0, -28.5, SHELF + high + 6.4), (5.5, 2.0, 0.6), p["black"], steps=8))
    return group("cup_coffee", made)


def seeds(p):
    """Half a page of the evening paper rolled into a cone, and black seeds."""
    foot, top = 6.0, 116.0
    a = np.linspace(-0.4, 2 * np.pi + 0.5, 60)
    rows = []
    for t in np.linspace(0, 1, 14):
        high = foot + (top - foot + 10 * np.cos(a - np.pi)) * t  # the back of it stands higher
        r = 1.2 + 40.0 * (high - foot) / (top - foot) + (a > np.pi) * 0.5 + 0.5 * np.sin(a * 7 + t * 9) * t
        rows.append(np.stack([np.sin(a) * r, -np.cos(a) * r, high], 1))
    rows = np.array(rows) * MM
    cone = loft("cone", rows, p["labels"], around=False, look=(0, -1, 0), smooth=60)
    printed(cone, (0, 860, 512, 1024), lambda q: np.stack([np.clip((np.repeat(a[None], 14, 0).ravel()[: len(q)] + 0.4) / (2 * np.pi + 0.9), 0, 1), np.clip((q[:, 2] - foot) / (top - foot + 10), 0, 1)], 1))
    kit.change(cone, "SOLIDIFY", thickness=0.0004, offset=0)
    kit.settle(cone)
    made = [cone]
    heap = lathe("heap", np.array([(37.6, 102), (30, 107), (18, 111.5), (0.02, 113)]) * MM, (0, 0, 0), p["seed"], (0, 0, 1), 28)
    made.append(heap)
    for k in range(190):
        r, turn = 36.0 * np.sqrt(dice_.uniform()), dice_.uniform(0, 2 * np.pi)
        z = np.interp(r, [0, 18, 30, 37.6], [113, 111.5, 107, 102]) + dice_.uniform(0.2, 1.8)
        lies = dice_.uniform(0, 2 * np.pi)
        x = unit([np.cos(lies), np.sin(lies), dice_.uniform(-0.35, 0.35)])
        n = unit(np.cross(x, np.cross([dice_.uniform(-0.4, 0.4), dice_.uniform(-0.4, 0.4), 1], x)))
        made.append(ball((np.cos(turn) * r, np.sin(turn) * r, z), (5.4, 2.9, 1.5), p["seed" if k % 4 else "seed_line"], np.array([x, np.cross(n, x), n]), 4))
    return group("cup_seeds", made)


ALL = {"tree": tree, "dice": furry_dice, "disc": disc, "gloves": gloves, "boots": boots, "devil": devil, "duck": duck, "dog": dog, "clock": clock, "holder": holder, "strap": strap, "cradle": cradle, "sucker": sucker, "change": coins, "can": can, "cola": cola, "coffee": coffee, "seeds": seeds}

if __name__ == "__main__":
    folder, *names = kit.arguments("/tmp/things")
    kit.fresh()
    p = paints(folder)
    made = []
    for name in names or ALL:
        one = ALL[name](p)
        made += one if isinstance(one, list) else [one]
    bpy.ops.object.select_all(action="DESELECT")
    for one in made:
        one.select_set(True)
        print("THING", one.name, sum(len(f.vertices) - 2 for f in one.data.polygons), "triangles", [round(v / MM) for v in one.dimensions], "mm")
    bpy.ops.export_scene.gltf(filepath=os.path.join(os.path.abspath(folder), "things.gltf"), export_format="GLTF_SEPARATE", use_selection=True, export_apply=True, export_yup=True)
    kit.stamp(os.path.join(os.path.abspath(folder), "things.gltf"))
