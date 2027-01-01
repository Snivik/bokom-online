"""A whole person at the wheel, for cars seen from outside: a face, a knitted hat, a jacket, hands on the rim. One light model without
bones, since nobody comes closer than the window.

    blender -b --factory-startup -P tools/car/people/figure.py -- <folder> [triangles]

Writes figure.gltf and .bin. Its places are those of the Öre in the game. The surface "cloth" is white, for the game to dye.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "blender"), HERE]
import clothes  # noqa: E402
import kit  # noqa: E402
import seated  # noqa: E402
import skinned  # noqa: E402
from human import FINGERS, Human, unit  # noqa: E402
from driver import MIDDLE, bumps  # noqa: E402

PAINTS = {"skin": ((1, 1, 1), 0.6, 0.0), "cloth": ((1, 1, 1), 0.88, 0.0), "wool": ((1, 1, 1), 0.95, 0.0)}


def cut_out(points, faces, some):
    faces = faces[some]
    used, new = np.unique(faces, return_inverse=True)
    return points[used], new.reshape(faces.shape), used


def lighter(name, points, faces, most, round_=0):
    """The same surface with at most so many triangles."""
    made = kit.thing(name, points.tolist(), faces.tolist(), smooth=None)
    if round_:
        kit.change(made, "SUBSURF", levels=round_, render_levels=round_)
        kit.settle(made)
    many = sum(len(one.vertices) - 2 for one in made.data.polygons)
    if many > most:
        kit.change(made, "DECIMATE", ratio=most / many)
        kit.settle(made)
    return made


def arrays(made):
    mesh = made.data
    mesh.calc_loop_triangles()
    n = len(mesh.vertices)
    p, out, faces = np.empty(n * 3), np.empty(n * 3), np.empty(len(mesh.loop_triangles) * 3, np.int32)
    mesh.vertices.foreach_get("co", p)
    mesh.vertices.foreach_get("normal", out)
    mesh.loop_triangles.foreach_get("vertices", faces)
    return p.reshape(-1, 3), out.reshape(-1, 3), faces.reshape(-1, 3)


def rings(name, rows, shades, closed):
    """A skin over rings of the same number of points, closed at the last one if asked."""
    n = len(rows[0])
    faces = [[k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i] for k in range(len(rows) - 1) for i in range(n)]
    points, colours = np.concatenate(rows), np.concatenate(shades)
    if closed:
        points, colours = np.r_[points, [rows[-1].mean(0)]], np.r_[colours, [shades[-1][0]]]
        faces += [[(len(rows) - 1) * n + i, (len(rows) - 1) * n + (i + 1) % n, len(points) - 1] for i in range(n)]
    p, out, tri = arrays(kit.thing(name, points.tolist(), faces, smooth=None))
    if ((p - p.mean(0)) * out).sum() < 0:
        out, tri = -out, tri[:, ::-1]
    return p, out, tri, colours


def dressed(pose, most, folder=seated.KEPT, standing=False, padded=None):
    """Everything there is to see of somebody in a pose: [paint, points, normals, faces, colours], and the middle between their eyes.
    `padded` may change the points of a garment, told its name, its points and its faces."""
    h, now = pose.h, pose.points()
    pieces = []  # paint, points, normals, faces, colours

    # The head in its own axes: across, ahead, up, from the middle between the eyes
    eyes = {side: np.unique(h.faces[h.groups[f"helper-{side}-eye"]]) for side in "lr"}
    middle = (now[eyes["l"]].mean(0) + now[eyes["r"]].mean(0)) / 2
    axes = np.stack([pose.turn["head"] @ np.eye(3)[k] for k in range(3)])
    own = lambda p: (p - middle) @ axes.T

    faces = h.faces[h.groups["body"]]
    hand = sum(share for name, share in h.weights.items() if name[:-2] == "hand" or name.split("_")[0] in FINGERS)
    head = h.weights["head"] + h.weights["neck_01"]
    arm = np.zeros(len(now), bool)
    for side, start in (("l", 0.6), ("r", 0.8)):
        a, b = pose.head["lowerarm_" + side], pose.head["hand_" + side]
        arm |= (h.weights["lowerarm_" + side] > 0.3) & ((now - a) @ (b - a) / ((b - a) @ (b - a)) > start)
    q = own(now)
    under = (h.weights["head"] > 0.9) & (q[:, 2] > 0.062 + 0.12 * q[:, 1])  # what the hat covers

    # Hands and face
    for name, some, much, round_ in (("face", (head[faces] > 0.35).all(1) & ~under[faces].all(1), 0.36, 1), ("hands", ((hand[faces] > 0.02).any(1) | arm[faces].all(1)), 0.20, 0)):
        points, made_of, _ = cut_out(now, faces, some)
        made = lighter(name, points, made_of, int(most * much), round_)
        p, out, tri = arrays(made)
        colour = np.tile([0.500, 0.272, 0.182], (len(p), 1)) * (1 + 0.06 * bumps(p, 0.05, 3))[:, None]
        if name == "face":
            at = own(p)
            spot = lambda x, z, wide, high, ahead=0.0: np.exp(-((np.abs(at[:, 0]) - x) / wide)**2 - ((at[:, 2] - z) / high)**2) * (at[:, 1] > ahead)
            red = np.clip(0.8 * spot(0.045, -0.045, 0.022, 0.018) + 0.9 * spot(0.0, -0.045, 0.013, 0.012, 0.01), 0, 1)[:, None]  # cheeks and nose, from the frost
            colour *= 1 + red * np.array([0.08, -0.22, -0.20])
            beard = (np.clip((-at[:, 2] - 0.058) / 0.02, 0, 1) * np.clip((at[:, 2] + 0.150) / 0.02, 0, 1) * np.clip((at[:, 1] + 0.055) / 0.03, 0, 1))[:, None]
            colour = colour * (1 - 0.52 * beard) + np.array([0.05, 0.040, 0.034]) * 0.52 * beard
            brow = np.clip(1.5 * spot(0.033, 0.021, 0.017, 0.0045), 0, 1)[:, None]
            colour = colour * (1 - brow) + np.array([0.030, 0.020, 0.014]) * brow
            lips = np.clip(1.4 * spot(0.0, -0.073, 0.021, 0.006), 0, 1)[:, None]
            colour = colour * (1 - 0.7 * lips) + np.array([0.33, 0.115, 0.085]) * 0.7 * lips
        pieces.append(("skin", p, out, tri, colour))
    for side in "lr":
        points, made_of, _ = cut_out(now, h.faces, np.isin(np.arange(len(h.faces)), h.groups[f"helper-{side}-eye"]))
        p, out, tri = arrays(lighter("eye", points, made_of, 160))
        at = (p - points.mean(0)) @ axes.T
        far = np.hypot(at[:, 0], at[:, 2])
        colour = np.where((at[:, 1] > 0)[:, None] & (far < 0.0065)[:, None], [0.035, 0.030, 0.026], [0.42, 0.40, 0.38])
        pieces.append(("skin", p, out, tri, colour))

    # The hat: rings round the skull, a finger thicker than it, with a turned-up edge
    skull = own(now[np.unique(faces[(h.weights["head"][faces] > 0.6).all(1)])])
    skull = skull[(np.abs(skull[:, 0]) < 0.080) & (skull[:, 2] > -0.02)]
    centre = np.array([0, -0.078, 0.030])
    around, up = np.linspace(0, 2 * np.pi, 64, endpoint=False), [0.0, 0.0, 0.012, 0.030, 0.040, 0.044, 0.060, 0.075, 0.095, 0.115, 0.135]
    rows, shades = [], []
    for k, rise in enumerate(up):
        ahead = np.stack([np.sin(around), np.cos(around), np.zeros(64)], 1)
        lean = np.arctan2(rise + 0.004 - 0.022 * (1 - np.cos(around)) / 2, 0.095) if k < 10 else np.full(64, 1.45)
        way = ahead * np.cos(lean)[:, None] + np.array([0, 0, 1.0]) * np.sin(lean)[:, None] * 1.0
        far = np.linalg.norm(skull - centre, axis=1)
        near = np.exp(-(np.arccos(np.clip(way @ (unit(skull - centre)).T, -1, 1)) / 0.16)**2)
        thick = 0.002 if k == 0 else 0.015 if k < 5 else 0.010 + 0.10 * max(rise - 0.05, 0)
        rib = 0.0012 * np.sign(np.sin(around * 32)) if 0 < k < 5 else 0
        rows.append(centre + way * ((near @ far) / near.sum(1) + thick + rib)[:, None])
        shades.append(np.tile([0.42, 0.40, 0.36] if k in (7,) else [0.030, 0.032, 0.036] if k > 4 else [0.046, 0.049, 0.055], (64, 1)))
    pieces.append(("wool", *rings("hat", [middle + row @ axes for row in rows], shades, True)))

    # The collar stands up round the neck, zipped to the chin
    a, b = pose.head["neck_01"], pose.head["head"]
    way = unit(b - a)
    across = unit(np.cross([0, 1.0, 0], way))
    front = np.cross(way, across)
    neck = now[np.unique(faces[(h.weights["neck_01"][faces] > 0.5).all(1)])] - a
    round_, high = np.hypot(neck @ across, neck @ front), np.arctan2(neck @ across, neck @ front)
    rows = []
    for rise, out_ in ((-0.065, 0.046), (-0.020, 0.024), (0.010, 0.016), (0.034, 0.014), (0.040, 0.011), (0.036, 0.006), (0.0, 0.004)):
        near = np.exp(-(np.angle(np.exp(1j * (around[:, None] - high[None]))) / 0.35)**2)
        r = (near @ round_) / near.sum(1) + (out_ if out_ < 0.02 else 0.016 + (out_ - 0.016) * (0.5 + 0.5 * np.cos(around)))  # wide in front, close on the back
        rows.append(a + way * (rise - 0.022 * np.cos(around))[:, None] + (across * np.sin(around)[:, None] + front * np.cos(around)[:, None]) * r[:, None])
    pieces.append(("cloth", *rings("collar", rows, [np.full((64, 3), 0.8)] * len(rows), False)))

    # Jacket and trousers as the player wears them. What is below the seat cushion nobody sees
    for name, much in (("jacket", 0.26), ("trousers", 0.09)):
        one = clothes.kept(pose, name, 1, folder)
        points, made_of = np.asarray(one.points), np.asarray(one.faces)
        if name == "trousers" and not standing:
            points, made_of, _ = cut_out(points, made_of, (points[made_of][:, :, 2] > 0.40).all(1))
        if padded:
            points = padded(name, points, made_of)
        p, out, tri = arrays(lighter(name, points, made_of, int(most * much)))
        pieces.append(("cloth", p, out, tri, np.full((len(p), 3), 1.0 if name == "jacket" else 0.55)))

    return pieces, middle


def write(pieces, folder, name, ahead):
    """One model of them, a surface for each paint. `ahead`: what lies at the middle of the game's model. Returns how many triangles."""
    file, surfaces, many = skinned.File(), [], 0
    for paint in PAINTS:
        those = [one for one in pieces if one[0] == paint]
        starts = np.cumsum([0] + [len(one[1]) for one in those])
        p, out, colour = (np.concatenate([one[k] for one in those]) for k in (1, 2, 4))
        tri = np.concatenate([one[3] + start for one, start in zip(those, starts)])
        many += len(tri)
        surfaces.append(file.surface(skinned.to_game(p, ahead), skinned.to_game(out), tri, file.material(paint, *PAINTS[paint]), None, np.clip(colour if colour.shape[1] == 4 else np.c_[colour, np.ones(len(p))], 0, 1)))
    os.makedirs(folder, exist_ok=True)
    file.write(os.path.join(folder, name + ".gltf"), [file.node(name, mesh=surfaces)])
    return many


if __name__ == "__main__":
    folder, most = kit.arguments("game/car/models/people", "9000")
    kit.fresh()
    pieces, middle = dressed(seated.drive(), int(most))
    many = write(pieces, folder, "figure", MIDDLE)
    print("FIGURE", many, "triangles, eyes at", np.round(skinned.to_game(middle, MIDDLE), 3))
