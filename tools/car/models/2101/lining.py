"""What covers the bare metal inside: floor and mats, wheel arches, headlining, pillars, shelf, visors, mirror, belts.

    make(paints) -> all but the headlining
    skins(metal, sheets, paints) -> headlining and pillars, laid 18 mm inside the finished sheets of the body
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin as c  # noqa: E402
import factory as f  # noqa: E402
import kit  # noqa: E402
from inner import floor_z  # noqa: E402
from shapes import block, curve, group, lathe, loft, sweep, unit  # noqa: E402

MM = 0.001
WALL = 0.846  # y of the wall to the engine
END = -1.42  # y of the last of the lining, by the rear screen


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def ground(x, y):
    """Height of the mat: floor, tunnel, and the slope for the feet up to the wall."""
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
    low = floor_z(y) + 9 * MM
    crest = np.interp(y, [-0.7, -0.2, 0.40, 0.566, 0.80], [0.050, 0.050, 0.062, 0.080, 0.105])
    foot = np.interp(y, [-0.7, -0.2, 0.40, 0.566, 0.80], [0.120, 0.120, 0.150, 0.190, 0.250])
    hump = low + (c.tunnel(y) - low) * (1 - smooth((np.abs(x) - crest) / (foot - crest)))
    slope = low + 1.75 * np.maximum(y - 0.665, 0) ** 2 / (np.maximum(y - 0.665, 0) + 0.035)
    rise = np.maximum(slope - low, 0)
    top = hump + rise * np.exp(-np.maximum(hump - low, 0) / 0.12)
    side = 0.030 * smooth((np.abs(x) - 0.600) / 0.045)  # it climbs a little towards the sill
    return top + side


def floor(paint):
    """Moulded rubber from the bench to the wall, in one piece."""
    x = np.unique(np.r_[np.linspace(-0.645, -0.27, 13), np.linspace(-0.25, 0.25, 41), np.linspace(0.27, 0.645, 13)])
    y = np.r_[np.linspace(-0.74, 0.62, 30), np.linspace(0.645, 0.830, 16)]
    wide = lambda one: 1 + 0.085 * smooth((one - 0.575) / 0.03) * np.clip((np.abs(x) - 0.55) / 0.095, 0, 1)  # ahead of the door it reaches the wall
    rows = [np.c_[x * wide(one), np.full(len(x), one), ground(x, one)] for one in y]
    top = rows[-1]
    x = top[:, 0]
    rows += [top + [0, WALL - 0.830 - 0.004, 0.022], np.c_[x, np.full(len(x), WALL), np.maximum(top[:, 2] + 0.06, 0.66)], np.c_[x, np.full(len(x), WALL), np.full(len(x), 0.800)], np.c_[np.clip(x, -0.64, 0.64), np.full(len(x), 0.835), np.full(len(x), 0.90)]]
    return loft("floor_mat", rows, paint, around=False, look=(0, -0.4, 1), smooth=50)


def loose_mat(name, x0, x1, y0, y1, paint):
    """A rubber tray for the snow from the boots, with a rim and ribs."""
    lift = 4 * MM
    flat = f.cornered(np.array([(x0, y0), (x1, y0), (x1, y1 - 0.05), (x1 - 0.06, y1), (x0 + 0.06, y1), (x0, y1 - 0.05)]), [0.02, 0.02, 0.02, 0.03, 0.03, 0.02], step=0.03)
    middle = flat.mean(0)
    ring = lambda by, high: (lambda p: np.c_[p, ground(p[:, 0], p[:, 1]) + high])(middle + (flat - middle) * (1 - by / np.linalg.norm(flat - middle, axis=1))[:, None])
    made = [loft("rim", [ring(0, 0), ring(0.002, lift + 9 * MM), ring(0.008, lift + 9 * MM), ring(0.012, lift)], paint, look=(0, 0, 1), caps=False, smooth=30)]
    x = np.linspace(x0 + 0.010, x1 - 0.010, 7)
    rows, ribs = [], int((y1 - y0 - 0.06) / 0.017)
    for k in range(ribs):
        y = y0 + 0.012 + k * 0.017
        for by, high in ((0, 0), (0.0035, 0), (0.005, 4 * MM), (0.010, 4 * MM), (0.0115, 0)):
            near = np.clip(x, x0 + 0.010 + max(0, y + by - (y1 - 0.055)), x1 - 0.010 - max(0, y + by - (y1 - 0.055)))
            rows.append(np.c_[near, np.full(7, y + by), ground(near, y + by) + lift + high])
    made.append(loft("ribs", rows, paint, around=False, look=(0, 0, 1), smooth=30))
    return group(name, made)


def sides(paints):
    """Beside the feet, the sills with their plates, the middle pillar, and the padded wheel arches beside the bench."""
    made = []
    y = np.linspace(0.585, WALL, 6)
    z = np.linspace(0.27, 0.900, 8)
    kick = [np.c_[0 * z + 0.688 - 0.016 * smooth((one - 0.60) / 0.2), 0 * z + one, z] for one in y]
    made.append(loft("kick_r", [kick[0] + [0.03, -0.004, 0], *kick], paints["skin_black"], around=False, look=(-1, 0, 0), smooth=40))
    for name, y0, y1 in (("sill_plate_fr", -0.195, 0.560), ("sill_plate_br", -0.800, -0.295)):
        line = [(0.6470, -0.0060), (0.6480, 0.0), (0.6500, 0.0016)]
        for k in range(7):
            x = 0.6535 + k * 0.0058
            line += [(x, 0.0016), (x + 0.0010, 0.0032), (x + 0.0024, 0.0032), (x + 0.0034, 0.0016)]
        line = np.array([*line, (0.6960, 0.0016), (0.6975, -0.004)])
        rows = [np.c_[line[:, 0], np.full(len(line), one), line[:, 1] + 0.4085 + (floor_z(one) - 0.28) * 0.12] for one in np.linspace(y0, y1, 5)]
        plate = [loft("plate", rows, paints["flute"], around=False, look=(0, 0, 1), smooth=25)]
        for one in (y0 + 0.02, (y0 + y1) / 2, y1 - 0.02):
            plate.append(lathe("screw", np.array([(3.4, 0), (3.0, 1.4), (0.02, 2.0)]) * MM, (0.6512, one, 0.4100 + (floor_z(one) - 0.28) * 0.12), paints["steel"], (0, 0, 1), 10))
        made.append(group(name, plate))
    edge = np.linspace(-0.74, 0.60, 12)
    made.append(loft("sill_side_r", [np.array([(0.643, one, float(ground(0.643, one)) - 0.004), (0.6455, one, 0.395), (0.6475, one, 0.4060), (0.700, one, 0.4040)]) for one in edge], paints["skin_black"], around=False, look=(-1, 0, 0.4), smooth=40))
    # The middle pillar, where the belt hangs
    rows = []
    for one in np.r_[0.405, np.linspace(0.43, 0.93, 6), np.linspace(0.955, 1.325, 8)]:
        out = 0.702 if one < 0.94 else float(c.CAR.cabin(-0.23, one)) - 0.027
        wide = 0.036 if one > 0.94 else np.interp(one, [0.405, 0.60, 0.94], [0.060, 0.048, 0.038])
        s = [(0.012, -1), (-0.008, -0.96), (-0.013, -0.80), (-0.014, 0), (-0.013, 0.80), (-0.008, 0.96), (0.012, 1)]
        rows.append([(out + a, -0.229 + b * wide, one) for a, b in s])
    made.append(loft("pillar_b_r", rows, paints["plastic"], around=False, look=(-1, 0, 0), smooth=45))
    # Wheel arch: the lip follows the wheel, the top is padded
    y, z, r = -1.212, 0.400, 0.352
    turn = np.radians(np.linspace(-6, 118, 22))
    rows = []
    for x, by in ((0.704, 0.0), (0.560, 0.0), (0.520, -0.004), (0.499, -0.016), (0.490, -0.040), (0.488, -0.12)):
        rows.append(np.c_[np.full(len(turn), x), y + (r + by) * np.cos(turn), z + (r + by) * np.sin(turn)])
    made.append(loft("arch_in_r", rows, paints["skin_black"], around=False, look=(0, 0.3, 1), smooth=50))
    # Beside the bench's back, from the door to the shelf
    rows = [np.array([(0.700, one, 0.60), (0.698, one, 0.80), (0.694, one, 0.93), (0.690, one, 0.962)]) - [(max(0, -1.05 - one)) * 0.16, 0, 0] for one in np.linspace(-1.035, -1.450, 6)]
    made.append(loft("quarter_r", rows, paints["skin_black"], around=False, look=(-1, 0, 0), smooth=40))
    return [*made, *[f.mirrored(one) for one in made]]


def shelf(paints):
    """Behind the bench, under the rear screen: a black board, and two loudspeakers that somebody cut into it."""
    x = np.linspace(-0.645, 0.645, 15)
    foot = lambda x: c.CAR.n["back"]["foot"][0] + c.CAR.n["back"]["sweep"] * x**2 + 0.014
    rows = [np.c_[x, 0 * x + yy, 0 * x + zz] for yy, zz in ((-1.205, 0.880), (-1.2050, 0.915), (-1.2120, 0.924))]
    rows += [np.c_[x, -1.212 + (foot(x) + 1.212) * t, 0 * x + 0.924 + 0.034 * t] for t in (0.33, 0.66, 1.0)]
    rows.append(rows[-1] + [0, -0.004, 0.02])
    made = [loft("shelf", rows, paints["skin_black"], around=False, look=(0, 0.2, 1), smooth=40)]
    for side in (-1, 1):
        at = np.array([side * 0.430, -1.318, 0.9385])
        way = unit(np.array([0, 0.13, 1]))
        ring = [(78, 0), (78, 7), (74, 11), (66, 11), (62, 8), (58, 5), (40, 9), (20, 12), (0.02, 13)]
        made.append(lathe("speaker", np.array(ring) * MM, at, paints["plastic"], way, 40))
        for r in (22, 36, 50):
            made.append(lathe("grille", np.array([(r - 2, 6 + (60 - r) * 0.16), (r - 1, 9 + (60 - r) * 0.16), (r + 1, 9 + (60 - r) * 0.16), (r + 2, 6 + (60 - r) * 0.16)]) * MM, at, paints["enamel_black"], way, 40))
    return group("shelf", made)


def cowl(paints):
    """From the soft top of the dashboard up to the rubber of the windscreen, black, so that nothing mirrors."""
    x = np.linspace(-0.685, 0.685, 25)
    near, rubber = c.dash_rear(np.clip(x, -c.END, c.END)), c.screen_foot(x)
    rows = [np.c_[x, near + [-0.004, -0.030]], np.c_[x, near + [0.004, -0.006]], np.c_[x, rubber + [-0.010, -0.004]], np.c_[x, rubber + [-0.003, -0.001]]]
    return group("cowl", [loft("strip", rows, paints["skin_black"], around=False, look=(0, -0.3, 1), smooth=40), *[pillar_foot(side, paints) for side in (-1, 1)]])


def pillar_foot(side, paints):
    """A moulded cover in the corner where pillar, door, dashboard and windscreen meet: over the lower end of the pillar's
    lining, round the end of the dashboard and down to the wall beside the feet. A guess, no photo shows this corner."""
    stations = [  # height, then from the door round to the windscreen: (out, ahead)
        (0.780, [(0.672, 0.590), (0.664, 0.592), (0.657, 0.606), (0.654, 0.630), (0.654, 0.660), (0.654, 0.690)]),
        (0.840, [(0.694, 0.590), (0.682, 0.591), (0.671, 0.606), (0.667, 0.631), (0.666, 0.661), (0.666, 0.691)]),
        (0.890, [(0.698, 0.588), (0.685, 0.590), (0.673, 0.606), (0.667, 0.632), (0.665, 0.662), (0.664, 0.692)]),
        (0.925, [(0.697, 0.590), (0.684, 0.593), (0.675, 0.606), (0.669, 0.631), (0.665, 0.663), (0.658, 0.693)]),
        (0.952, [(0.692, 0.574), (0.676, 0.576), (0.671, 0.586), (0.6705, 0.622), (0.669, 0.642), (0.664, 0.674)]),
        (0.976, [(0.690, 0.564), (0.673, 0.566), (0.668, 0.575), (0.6675, 0.612), (0.671, 0.632), (0.690, 0.650)]),  # over the folded edges of the body and behind the rubber
        (0.982, [(0.690, 0.566), (0.680, 0.568), (0.676, 0.578), (0.676, 0.610), (0.690, 0.632), (0.697, 0.650)])]
    high, across = [one for one, _ in stations], np.linspace(0, 5, 19)
    round_ = np.array([[c.soft(across, [(i, p[k]) for i, p in enumerate(line)]) for k in (0, 1)] for _, line in stations])
    rows = []
    for z in np.r_[np.linspace(0.780, 0.970, 14), 0.976, 0.980, 0.982]:
        x, y = (np.array([float(c.soft(z, list(zip(high, round_[:, k, i])))) for i in range(len(across))]) for k in (0, 1))
        rows.append(np.c_[side * x, y, np.full(len(x), z)])
    return loft("foot", rows, paints["skin_black"], around=False, look=(-side, -0.6, 0.3), smooth=60)


def visor(side, paints):
    """A soft board on a rod, folded up. It turns about its own Y, which is the rod."""
    wide, deep = 0.395, 0.138
    line = f.cornered(np.array([(-wide / 2, 0), (wide / 2, 0), (wide / 2, deep - 0.010), (-wide / 2 + 0.03, deep)]), [0.014, 0.014, 0.05, 0.05], step=0.016)
    middle = np.array([0, deep / 2])
    ring = lambda by, high: np.c_[high * np.ones(len(line)), (middle + (line - middle) * (1 - by))[:, 0], (middle + (line - middle) * (1 - by))[:, 1]]
    rows = [ring(0.9, 7 * MM), ring(0.10, 7 * MM), ring(0.035, 5.5 * MM), ring(0, 1.5 * MM), ring(0, -1.5 * MM), ring(0.035, -5.5 * MM), ring(0.10, -7 * MM), ring(0.9, -7 * MM)]
    made = [loft("board", rows, paints["lining"], smooth=50)]
    seam = np.concatenate([line, line[:1]])
    made.append(sweep("seam", np.c_[0 * seam[:, 0], seam[:, 0], seam[:, 1]][:-1], np.array([(-1.2, -1.2), (1.2, -1.2), (1.2, 1.2), (-1.2, 1.2)]) * MM, paints["lining"], up=(1, 0, 0), closed=True))
    rod = np.array([(0, -wide / 2 - 0.028, 0), (0, wide / 2 + 0.016, 0)])
    turn = np.linspace(0, 2 * np.pi, 10, endpoint=False)
    made.append(sweep("rod", rod, np.c_[np.cos(turn), np.sin(turn)] * 3 * MM, paints["chrome"], up=(1, 0, 0), smooth=80))
    for y in rod[:, 1]:
        made.append(block("clip", (0.020, 0.012, 0.018), (0.004, y, 0.003), paints["plastic"], 0.003))
        high = 0.022 if y < 0 else 0.012  # the foot of the clip goes up into the lining, which is higher towards the middle of the car
        made.append(block("foot", (high + 0.006, 0.010, 0.014), (0.004 + high / 2, y, 0.003), paints["plastic"], 0.002))
    one = group(f"visor_{'l' if side < 0 else 'r'}", made)
    if side > 0:
        one.data.transform(kit.Matrix.Diagonal((1, -1, 1, 1)))
        one.data.flip_normals()
    # Folded up it lies under the roof, its free edge towards the back
    a, b = np.radians(6), np.radians(9.5)  # and it follows the windscreen, whose upper edge is bent
    y = np.array([-np.cos(b), side * np.sin(b), 0])
    ahead = np.array([side * np.sin(b), np.cos(b), 0])
    x, z = np.array([0, 0, np.cos(a)]) + ahead * np.sin(a), np.array([0, 0, np.sin(a)]) - ahead * np.cos(a)
    return c.placed(one, (side * 0.272, 0.418, 1.359), np.array([x, y, z]))


def mirror(paints):
    """The small mirror on its stem from the edge of the roof. The glass is a face of its own, "mirror_in"."""
    line = f.cornered(np.array([(-0.082, -0.030), (0.082, -0.030), (0.069, 0.031), (-0.069, 0.031)]), [0.012, 0.012, 0.010, 0.010], step=0.004)
    ring = lambda by, y: np.c_[line[:, 0] * (1 - by / 0.08), np.full(len(line), y), line[:, 1] * (1 - by / 0.031)]
    made = [loft("case", [ring(0.0035, -0.0035), ring(0.001, -0.0050), ring(0, -0.003), ring(0, 0.004), ring(0.006, 0.011), ring(0.016, 0.015), ring(0.028, 0.016)], paints["plastic"], around=True, look=(0, 1, 0), caps=False, smooth=45)]
    made.append(kit.thing("mirror_in", ring(0.0035, -0.0036).tolist(), [tuple(range(len(line)))], paints["mirror_in"], None))
    made.append(block("tab", (0.014, 0.006, 0.026), (0, 0.004, -0.040), paints["plastic"], 0.002))
    aim = unit(np.array([-0.24, -1, -0.10]))  # it looks at the driver's eyes, half way to the rear screen
    x = unit(np.cross((0, 0, 1), aim))
    axes = np.array([x, -aim, np.cross(x, -aim)])
    face = c.placed(group("mirror_inside", made), (0.002, 0.403, 1.276), axes)
    foot = [block("plate", (0.052, 0.034, 0.012), (0.0, 0.452, 1.379), paints["plastic"], 0.003)]
    turn = np.linspace(0, 2 * np.pi, 12, endpoint=False)
    foot.append(sweep("stem", curve([(0, 0.450, 1.377), (0.001, 0.437, 1.340), (0.002, 0.421, 1.300), (0.002, 0.414, 1.280)], 0.01), np.c_[np.cos(turn), np.sin(turn)] * 4.6 * MM, paints["plastic"], up=(1, 0, 0), smooth=70))
    return [face, group("mirror_foot", foot)]


def belts(paints):
    """Belts without a reel, as they were: they hang from the middle pillar, and nobody puts them on."""
    out = []
    for side, end in ((-1, "l"), (1, "r")):
        flat = np.array([(-23, -0.7), (23, -0.7), (23, 0.7), (-23, 0.7)]) * MM
        hang = curve([(0.640, -0.229, 1.222), (0.632, -0.236, 1.150), (0.655, -0.250, 0.95), (0.664, -0.262, 0.72), (0.652, -0.268, 0.52), (0.655, -0.262, 0.44)], 0.03)
        made = [sweep("strap", hang, flat, paints["belt"], up=(-1, 0, 0), smooth=40)]
        made.append(sweep("lap", curve([(0.660, -0.255, 0.44), (0.640, -0.235, 0.58), (0.632, -0.222, 0.74), (0.640, -0.214, 0.90), (0.634, -0.222, 1.10)], 0.03), flat, paints["belt"], up=(-1, 0, 0), smooth=40))
        made.append(block("anchor", (0.010, 0.052, 0.030), (0.641, -0.229, 1.228), paints["steel"], 0.003))
        made.append(block("buckle", (0.008, 0.054, 0.034), (0.6350, -0.226, 1.070), paints["steel"], 0.002))
        made.append(lathe("bolt", np.array([(9, 0), (9, 4), (7, 6), (0.02, 6)]) * MM, (0.638, -0.229, 1.232), paints["chrome"], (-1, 0, 0), 6))
        made.append(block("foot", (0.012, 0.055, 0.035), (0.660, -0.258, 0.432), paints["steel"], 0.003))
        one = group(f"belt_{end}", made)
        if side < 0:
            one.data.transform(kit.Matrix.Diagonal((-1, 1, 1, 1)))
            one.data.flip_normals()
        out.append(one)
        # The lamp over the belt, with its switch
        lamp = [block("back", (0.008, 0.030, 0.076), (0.6325, -0.229, 1.290), paints["plastic"], 0.003), block("lens", (0.010, 0.022, 0.050), (0.6290, -0.229, 1.297), paints["lens_cabin"], 0.004)]
        lamp.append(block("switch", (0.008, 0.012, 0.012), (0.6270, -0.229, 1.262), paints["print"], 0.002))
        one = group(f"lamp_cabin_{end}", lamp)
        if side < 0:
            one.data.transform(kit.Matrix.Diagonal((-1, 1, 1, 1)))
            one.data.flip_normals()
        out.append(one)
    return out


def skins(metal, sheets, paints):
    """Headlining under the roof, and the painted or covered inner side of pillars and door frames. They follow the
    finished sheets, so they fit whatever the body does."""
    out = []
    kinds = {"headlining": (("roof",), "lining", 0.018), "pillars_in": (("side_",), "pillar", 0.007), "pillars_rear_in": (("wing_b",), "lining", 0.018),
             **{f"frame_in_{end}": ((f"door_{end}",), "red", 0.018) for end in ("fl", "fr", "bl", "br")}}
    for name, (those, paint, deep) in kinds.items():
        corners, faces = [], []
        for one in sheets:
            if not one.name.startswith(those):
                continue
            mesh = one.data
            p = np.array([v.co[:] for v in mesh.vertices]) + np.array(one.location[:])
            half = np.where(p[:, :1] < 0, [[-1, 1, 1]], [[1, 1, 1]])  # the metal is known for the right side
            light = metal.out(p * half) * half
            on = (np.abs(metal.outside(p)) < 0.6e-3) & (p[:, 2] > (0.962 if name == "pillars_in" else 0.950)) & (p[:, 1] > END)
            those_ = [tuple(face.vertices) for face in mesh.polygons if on[list(face.vertices)].all()]
            used = sorted({k for face in those_ for k in face})
            index = {k: n + len(corners) for n, k in enumerate(used)}
            corners += (p[used] - light[used] * deep).tolist()
            faces += [tuple(index[k] for k in face[::-1]) for face in those_]
        # Where the metal turns tightly, the way in from one side is the way out on the other
        within = metal.outside(np.array(corners)) < -0.004
        faces = [face for face in faces if within[list(face)].all()]
        skin = kit.thing(name, corners, faces, paints[paint], 40)
        kit.change(skin, "DECIMATE", ratio=0.35)
        kit.settle(skin)
        skin.data.set_sharp_from_angle(angle=np.radians(40))  # forgotten while it was thinned out, and then a fold catches light from behind
        high = float(metal.outside(np.array([v.co[:] for v in skin.data.vertices])).max())
        if high > -0.002:
            print(f"CANNOT {name} comes within {-high * 1000:.1f} mm of the painted side")
        out.append(skin)
    return out


def make(paints):
    made = [floor(paints["mat"]), *sides(paints), shelf(paints), cowl(paints), visor(-1, paints), visor(1, paints), *mirror(paints), *belts(paints)]
    made.append(loose_mat("mat_fl", -0.590, -0.215, 0.300, 0.655, paints["rubber"]))
    made.append(loose_mat("mat_fr", 0.215, 0.590, 0.300, 0.655, paints["rubber"]))
    return made
