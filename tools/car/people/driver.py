"""The driver, as whoever plays sees their own body: a tracksuit, bare hands, a watch.

    blender -b --factory-startup -P tools/car/people/driver.py -- <folder> [level of the cloth: 1 quick, 2 fine]

Writes driver.gltf and .bin, and driver_holds.gd with what the hands hold. There is no head: the eyes are there. The model sits at the
wheel of the Öre, in the places of the game's car, and its skeleton rests in that pose (see skinned.py).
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
from human import DATA, FINGERS, about, unit  # noqa: E402
from shapes import block, lathe, loft, sweep  # noqa: E402

bpy = kit.bpy
MM = 0.001
MIDDLE = -0.224  # y of the game's origin in the model
AROUND = 264
PAINTS = {"skin": ((1, 1, 1), 0.52, 0.0), "cloth": ((1, 1, 1), 0.85, 0.0), "rib": ((0.010, 0.014, 0.046), 0.92, 0.0), "shirt": ((0.012, 0.015, 0.032), 0.95, 0.0),
          "zip": ((0.62, 0.62, 0.64), 0.30, 1.0), "tape": ((0.008, 0.010, 0.028), 0.8, 0.0), "shoe": ((0.020, 0.020, 0.022), 0.45, 0.0), "sole": ((0.62, 0.60, 0.55), 0.7, 0.0),
          "steel": ((0.66, 0.66, 0.67), 0.24, 1.0), "strap": ((0.085, 0.034, 0.016), 0.55, 0.0), "dial": ((0.74, 0.72, 0.64), 0.5, 0.0), "ink": ((0.010, 0.010, 0.012), 0.4, 0.0), "second": ((0.45, 0.03, 0.02), 0.4, 0.0)}


class Body:
    """Collects the pieces: triangles by paint, each point with its bones."""

    def __init__(self, pose):
        self.pose, self.h = pose, pose.h
        self.order = [*self.h.order(), "twist_l", "twist_r"]
        self.parents = {**self.h.parents, "twist_l": "lowerarm_l", "twist_r": "lowerarm_r"}
        self.heads = {**pose.head, "twist_l": pose.head["hand_l"], "twist_r": pose.head["hand_r"]}
        self.pieces = []

    def along(self, side, points):
        a, b = self.pose.head["lowerarm_" + side], self.pose.head["hand_" + side]
        return (points - a) @ (b - a) / ((b - a) @ (b - a))

    def shared(self, weights, points):
        """Shares for four bones at most. The forearm hands over to the bone that turns with the wrist."""
        weights = dict(weights)
        for side in "lr":
            low = weights.get("lowerarm_" + side)
            if low is not None:
                t = np.clip(self.along(side, points), 0, 1)
                t = t * t * (3 - 2 * t)
                weights["twist_" + side], weights["lowerarm_" + side] = low * t, low * (1 - t)
        table = np.stack([np.broadcast_to(weights.get(one, 0.0), len(points)) for one in self.order], 1)
        best = np.argsort(-table, axis=1)[:, :4]
        share = np.take_along_axis(table, best, 1)
        return best, share / np.maximum(share.sum(1, keepdims=True), 1e-9)

    def add(self, made, paint, weights, flat=None, colours=None):
        """An object, whose points follow `weights`: the name of a bone, or shares for each point by bone."""
        mesh = made.data
        mesh.calc_loop_triangles()
        many, loops_ = len(mesh.loop_triangles), len(mesh.loops)
        loops, index, light, places = np.empty(many * 3, np.int32), np.empty(loops_, np.int32), np.empty(loops_ * 3, np.float32), np.empty(len(mesh.vertices) * 3, np.float32)
        mesh.loop_triangles.foreach_get("loops", loops)
        mesh.loops.foreach_get("vertex_index", index)
        mesh.corner_normals.foreach_get("vector", light)
        mesh.vertices.foreach_get("co", places)
        m = np.array(made.matrix_world)
        places = places.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        light = unit(light.reshape(-1, 3) @ np.linalg.inv(m[:3, :3]))
        joints, share = self.shared({weights: 1.0} if isinstance(weights, str) else weights, places)
        flat = np.zeros((loops_, 2)) if flat is None else flat
        key = np.c_[index, np.round(light * 100), np.round(flat * 4000)].astype(np.int64)
        _, first, new = np.unique(key[loops], axis=0, return_index=True, return_inverse=True)
        corner = loops[first]
        v = index[corner]
        colours = np.ones((len(places), 3)) if colours is None else colours
        self.pieces.append((paint, places[v], light[corner], new.reshape(-1, 3), flat[corner], np.c_[colours[v], np.ones(len(v))], joints[v], share[v]))
        bpy.data.objects.remove(made)

    def write(self, folder, apart):
        file, game = skinned.File(), lambda p: skinned.to_game(p, MIDDLE)
        numbers, surfaces, triangles = {}, [], 0
        for paint in dict.fromkeys(one[0] for one in self.pieces):
            own = [one for one in self.pieces if one[0] == paint]
            numbers[paint] = file.material(paint, *PAINTS[paint])
            starts = np.cumsum([0] + [len(one[1]) for one in own])
            points, normals, flat, colours, joints, share = (np.concatenate([one[k] for one in own]) for k in (1, 2, 4, 5, 6, 7))
            faces = np.concatenate([one[3] + start for one, start in zip(own, starts)])
            triangles += len(faces)
            surfaces.append(file.surface(game(points), skinned.to_game(normals), faces, numbers[paint], flat, colours, joints, share))
        skin, root = file.skeleton(self.order, self.parents, {one: game(at) for one, at in self.heads.items()})
        body = file.node("body", mesh=surfaces, skin=skin)
        top = file.node("driver", children=[root, body])
        roots = [top]
        for name, (at, turn, pieces) in apart.items():  # the hands of the watch, each about its own zero, with 12 o'clock along -Z and its face to +Y
            parts = []
            for made, paint in pieces:
                if paint not in numbers:
                    numbers[paint] = file.material(paint, *PAINTS[paint])
                mesh = made.data
                mesh.calc_loop_triangles()
                corners = np.array([[mesh.loops[k].vertex_index for k in one.loops] for one in mesh.loop_triangles])
                places = np.array([v.co[:] for v in mesh.vertices])[corners.ravel()]
                normals = np.repeat([one.normal[:] for one in mesh.loop_triangles], 3, axis=0)
                parts.append(file.surface(skinned.to_game(places), skinned.to_game(normals), np.arange(len(places)), numbers[paint]))
                bpy.data.objects.remove(made)
            roots.append(file.node(name, mesh=parts))
        os.makedirs(folder, exist_ok=True)
        file.write(os.path.join(folder, "driver.gltf"), roots)
        print("DRIVER", triangles, "triangles in", len(self.pieces), "pieces,", len(self.order), "bones")


# --- Skin ---------------------------------------------------------------------------------------------------

def finer(points, faces, values, flat, level, by_corner=False):
    """A rounder surface. `values` for each point are shared out between them, `flat` belongs to the corners, and comes back
    for each point unless it is asked for `by_corner`."""
    made = kit.thing("skin", points.tolist(), faces.tolist(), smooth=None)
    layer = made.data.uv_layers.new(name="flat")
    layer.data.foreach_set("uv", flat.reshape(-1).astype(np.float32))
    for k in range(values.shape[1]):
        made.data.attributes.new(f"v{k}", "FLOAT", "POINT").data.foreach_set("value", values[:, k].astype(np.float32))
    if level:
        kit.change(made, "SUBSURF", levels=level, render_levels=level)
        kit.settle(made)
    mesh, n = made.data, len(made.data.vertices)
    out = np.empty((n, values.shape[1]), np.float32)
    for k in range(values.shape[1]):
        column = np.empty(n, np.float32)
        mesh.attributes[f"v{k}"].data.foreach_get("value", column)
        out[:, k] = column
    where, index = np.empty(len(mesh.loops) * 2, np.float32), np.empty(len(mesh.loops), np.int32)
    mesh.uv_layers[0].data.foreach_get("uv", where)
    mesh.loops.foreach_get("vertex_index", index)
    if by_corner:
        return made, out, where.reshape(-1, 2)
    at = np.zeros((n, 2))
    at[index] = where.reshape(-1, 2)
    return made, out, at


def read(name):
    """A picture of the body's data as shares from 0 to 1, the first row below."""
    image = bpy.data.images.load(os.path.join(DATA, "textures", name))
    dots = np.empty(len(image.pixels), np.float32)
    image.pixels.foreach_get(dots)
    return dots.reshape(image.size[1], image.size[0], -1)[:, :, 0]


def ridge(points, line, wide):
    """1 on a line through the given places, and less beside it."""
    line = np.asarray(line, float)
    best = np.full(len(points), np.inf)
    for a, b in zip(line, line[1:]):
        t = np.clip((points - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        best = np.minimum(best, np.linalg.norm(points - a - t[:, None] * (b - a), axis=1))
    return np.exp(-(best / wide)**2)


def bumps(points, size, seed):
    """Smooth, uneven blotches between -1 and 1."""
    dice, out = np.random.default_rng(seed), np.zeros(len(points))
    for _ in range(9):
        out += np.sin(points @ (unit(dice.normal(size=3)) * 2 * np.pi / size / dice.uniform(0.6, 1.6)) + dice.uniform(0, 7))
    return out / 4.5


def skin(body):
    pose, h = body.pose, body.h
    all_faces = h.groups["body"]
    faces, flat = h.faces[all_faces], h.flat[h.flat_faces[all_faces]]
    hand = sum(share for name, share in h.weights.items() if name[:-2] == "hand" or name.split("_")[0] in FINGERS)
    now = pose.points()
    arm = np.zeros(len(now), bool)
    for side, start in (("l", 0.52), ("r", 0.72)):
        arm |= (h.weights["lowerarm_" + side] > 0.3) & (body.along(side, now) > start)
    some = (hand[faces] > 0.02).any(1) | arm[faces].all(1)  # nobody sees the rest under the clothes
    faces, flat = faces[some], flat[some]
    used, new = np.unique(faces, return_inverse=True)
    names = [name for name in h.weights if h.weights[name][used].max() > 0]
    made, shares, at = finer(now[used], new.reshape(faces.shape), np.stack([h.weights[name][used] for name in names], 1), flat, 2)
    mesh, n = made.data, len(made.data.vertices)
    p, out = np.empty(n * 3), np.empty(n * 3)
    mesh.vertices.foreach_get("co", p)
    mesh.vertices.foreach_get("normal", out)
    p, out = p.reshape(-1, 3), out.reshape(-1, 3)
    share = dict(zip(names, shares.T))
    nails = read("mpfb_fingernails.jpg")
    high, wide = nails.shape
    nail = nails[np.clip((at[:, 1] * high).astype(int), 0, high - 1), np.clip((at[:, 0] * wide).astype(int), 0, wide - 1)]
    colour = np.tile([0.500, 0.272, 0.182], (n, 1)) * (1 + 0.05 * bumps(p, 0.022, 1) + 0.04 * bumps(p, 0.007, 2))[:, None]
    red, push = np.zeros(n), np.zeros(n)
    for side in "lr":
        axes = pose.hands[side]["axes"] @ pose.turn["hand_" + side].T
        ahead, palm, thumb = axes
        for name in FINGERS:
            for k in (1, 2, 3):
                bone = f"{name}_0{k}_{side}"
                joint = pose.head[bone]
                near = np.exp(-(np.linalg.norm(p - joint, axis=1) / 0.011)**2)
                before = pose.head[f"{name}_0{k - 1}_{side}"] if k > 1 else pose.head["hand_" + side]
                after = pose.head[f"{name}_0{k + 1}_{side}"] if k < 3 else pose.place(bone, h.joints[bone][1])
                way = unit(unit(after - joint) + unit(joint - before))
                back = -pose.turn[bone] @ (pose.hands[side]["axes"][1])
                if name == "thumb":
                    back = -pose.turn[bone] @ unit(pose.hands[side]["axes"][1] - 0.9 * pose.hands[side]["axes"][2])
                over = np.clip(out @ back, 0, 1)
                own = sum(share.get(f"{name}_0{i}_{side}", 0) for i in (k - 1, k)) if k > 1 else near * (share.get(f"{name}_01_{side}", 0) + share.get("hand_" + side, 0))
                red += near * over * (0.9 if k == 2 else 0.6)
                if k > 1:  # the skin over a joint lies in folds, more where it is straighter
                    s = (p - joint) @ way
                    fold = sum(np.exp(-((s - by) / 0.00075)**2) for by in (-0.0034, -0.0012, 0.0011, 0.0031))
                    push -= 0.00042 * fold * over * own * np.exp(-(s / 0.006)**4)
                    push -= 0.00075 * np.exp(-(s / 0.0011)**2) * np.clip(out @ -back, 0, 1) * own
                if k == 3:
                    red += 0.75 * np.exp(-(np.linalg.norm(p - after, axis=1) / 0.010)**2)
                if k == 1 and name != "thumb":  # sinews from the wrist to the knuckles
                    wrist = pose.head["hand_" + side] - palm * 0.018 + thumb * (joint - pose.head["hand_" + side]) @ thumb * 0.35
                    back_hand = np.clip(out @ -palm, 0, 1)
                    push += 0.0007 * ridge(p, [wrist + (joint - palm * 0.012 - wrist) * q for q in (0.25, 1.0)], 0.0032) * back_hand * share.get("hand_" + side, 0)
        wrist, far = pose.head["hand_" + side], np.linalg.norm(pose.head["middle_01_" + side] - pose.head["hand_" + side])
        for line in ([(1.0, 0.40), (0.78, 0.28), (0.45, 0.30), (0.05, 0.12), (-0.5, 0.20)], [(1.0, -0.10), (0.72, 0.02), (0.45, 0.30)], [(1.0, -0.62), (0.66, -0.44), (0.32, -0.30), (-0.1, -0.34), (-0.6, -0.2)]):
            line = clothes_curve(np.array([wrist + ahead * a * far + thumb * t * 0.040 - palm * 0.016 for a, t in line]))
            flat_ = lambda q: q - np.outer(q @ palm, palm)
            vein = ridge(flat_(p), flat_(line), 0.0019) * np.clip(out @ -palm, 0, 1)**2 * np.clip(share.get("hand_" + side, 0) + share.get("lowerarm_" + side, 0), 0, 1)
            push += 0.00055 * vein
            colour *= 1 - vein[:, None] * np.array([0.13, 0.05, 0.03])
        pale = np.clip(out @ palm, 0, 1) * share.get("hand_" + side, 0)
        colour *= 1 + pale[:, None] * np.array([0.10, 0.12, 0.13])
    red = np.clip(red, 0, 1)[:, None]
    colour *= 1 + red * np.array([0.06, -0.20, -0.20])
    nail = np.clip(nail * 1.4 - 0.2, 0, 1)[:, None]
    colour = colour * (1 - nail) + np.array([0.600, 0.360, 0.300]) * nail
    push *= 1 - nail[:, 0]
    mesh.vertices.foreach_set("co", (p + out * push[:, None]).ravel())
    mesh.update()
    print("SKIN", n, "points, nails", int((nail > 0.5).sum()))
    body.add(made, "skin", share, colours=np.clip(colour, 0, 1))


def clothes_curve(line, many=24):
    """A smooth line through some places."""
    from shapes import curve
    far = np.linalg.norm(np.diff(line, axis=0), axis=1).sum()
    return curve(line, far / many)


# --- Round a limb ------------------------------------------------------------------------------------------

class Limb:
    """Measures the skin round an axis: how far out it is at every height and angle."""

    def __init__(self, points, a, b, up):
        self.a, self.way = a, unit(b - a)
        self.x = unit(up - self.way * (up @ self.way))
        self.y = np.cross(self.way, self.x)
        self.points = self.of(points)

    def of(self, p):
        far = p - self.a
        x, y = far @ self.x, far @ self.y
        return np.stack([far @ self.way, np.arctan2(y, x), np.hypot(x, y)], -1)

    def at(self, high, angle, out):
        high, angle, out = np.broadcast_arrays(*(np.asarray(one, float) for one in (high, angle, out)))
        return self.a + high[..., None] * self.way + (out * np.cos(angle))[..., None] * self.x + (out * np.sin(angle))[..., None] * self.y

    def radius(self, high, angle, over=0.009, round_=0.22):
        high, angle = np.broadcast_arrays(np.asarray(high, float), np.asarray(angle, float))
        out = np.empty(high.shape)
        for k in np.ndindex(high.shape):
            turn = (self.points[:, 1] - angle[k] + np.pi) % (2 * np.pi) - np.pi
            much = np.exp(-((self.points[:, 0] - high[k]) / over)**2 - (turn / round_)**2) + 1e-12
            out[k] = (much * self.points[:, 2]).sum() / much.sum()
        return out

    def ring(self, points):
        """The edge of a sleeve as height and radius by angle, for AROUND angles."""
        p = self.of(points)
        p = p[np.argsort(p[:, 1])]
        turn = np.linspace(-np.pi, np.pi, AROUND, endpoint=False)
        far = np.r_[p[-1:, 1] - 2 * np.pi, p[:, 1], p[:1, 1] + 2 * np.pi]
        return turn, np.interp(turn, far, np.r_[p[-1:, 0], p[:, 0], p[:1, 0]]), np.interp(turn, far, np.r_[p[-1:, 2], p[:, 2], p[:1, 2]])


def ribbed(name, limb, edge, stations, ribs, deep):
    """Knitted ribs that go on from an edge. A station is how far along, whether measured from the edge (0) or from a straight
    line at `level` (1), how much of the way from the edge's radius to the skin's, and how far off the skin."""
    turn, high, out = edge
    level = high.mean()
    rows = []
    close = limb.radius(level + 0.03, turn[::8])
    close = np.interp(turn, np.r_[turn[::8], np.pi], np.r_[close, close[0]])
    for along, straight, tight, off, rib in stations:
        h = high * (1 - straight) + level * straight + along
        r = out * (1 - tight) + close * tight + off + rib * deep * np.cos(ribs * turn)
        rows.append(limb.at(h, turn, r))
    return loft(name, rows, kit.paint("rib", (0, 0, 0)), caps=False, smooth=None)


def ironed(garment, times=12):
    """Cloth that was crushed in an armpit has folds sharper than it can show. Those are rounded, the others stay as they fell."""
    points, faces = garment.points.copy(), garment.faces
    a = np.r_[faces, np.roll(faces, -1, 1)].ravel()
    b = np.r_[np.roll(faces, -1, 1), faces].ravel()
    many = np.bincount(a, minlength=len(points))[:, None]
    fixed = np.zeros(len(points), bool)
    fixed[border(garment)] = True
    for _ in range(times):
        middle = np.stack([np.bincount(a, points[b, k], len(points)) for k in range(3)], 1) / many
        long = np.bincount(a, np.linalg.norm(points[a] - points[b], axis=1), len(points)) / many[:, 0]
        much = np.clip((np.linalg.norm(middle - points, axis=1) / long - 0.15) / 0.25, 0, 1) * 0.7
        much[fixed] = 0
        points += (middle - points) * much[:, None]
    return points


def border(garment):
    return np.flatnonzero(clothes._borders(garment.faces, len(garment.points)))


def collar_edge(body, jacket):
    edge = border(jacket)
    own = edge[jacket.rest[edge, 2] > body.h.joints["neck_01"][0][2] - 0.10]
    return own[np.abs(jacket.rest[own, 0]) < 0.14]


def cuffs_and_collar(body, jacket):
    pose, h = body.pose, body.h
    now, edge = pose.points(), border(jacket)
    for side, long in (("l", 0.030), ("r", 0.052)):
        a, b = pose.head["lowerarm_" + side], pose.head["hand_" + side]
        arm = h.weights["lowerarm_" + side] + h.weights["hand_" + side] > 0.6
        limb = Limb(now[arm], a, b, np.array([0, 0, 1.0]))
        own = edge[(jacket.weights["lowerarm_" + side] + jacket.weights["twist_" + side] if "twist_" + side in jacket.weights else jacket.weights["lowerarm_" + side])[edge] > 0.5]
        ring = limb.ring(jacket.points[own])
        off = 0.0042
        stations = [(-0.006, 0, 0, -0.0012, 0), (0.0, 0, 0, -0.0002, 0), (0.004, 0.3, 0.25, off, 0.2), (0.009, 0.8, 0.8, off, 0.8), (0.013, 1, 1, off, 1), (0.013 + long * 0.5, 1, 1, off - 0.0004, 1), (0.013 + long - 0.003, 1, 1, off - 0.0003, 1),
                    (0.013 + long, 1, 1, off - 0.0012, 0.6), (0.013 + long - 0.0005, 1, 1, off - 0.0026, 0), (0.013 + long - 0.008, 1, 1, off - 0.0034, 0)]
        made = ribbed("cuff_" + side, limb, ring, stations, 44, 0.0008)
        body.add(made, "rib", {"lowerarm_" + side: 1.0})
    neck = (h.weights["neck_01"] > 0.35) & (h.weights["head"] < 0.4)
    limb = Limb(now[neck], pose.head["neck_01"], pose.head["head"], np.array([0, 1.0, 0]))
    ring = limb.ring(jacket.points[collar_edge(body, jacket)])
    stations = [(-0.014, 0, 0, -0.0010, 0), (-0.013, 0, 0, 0.0026, 0.3), (-0.004, 0, 0, 0.0034, 0.6), (0.005, 0.0, 0.10, 0.004, 0.5), (0.013, 0.1, 0.30, 0.007, 1), (0.028, 0.25, 0.55, 0.009, 1), (0.038, 0.35, 0.62, 0.009, 1), (0.0405, 0.35, 0.62, 0.0078, 0.5), (0.0400, 0.35, 0.62, 0.0052, 0), (0.028, 0.25, 0.55, 0.0050, 0), (0.008, 0.1, 0.3, 0.002, 0)]
    made = ribbed("collar", limb, ring, stations, 72, 0.0007)
    body.add(made, "rib", {"neck_01": 0.35, "spine_03": 0.65})
    turn, high, out = ring
    lid = loft("shirt", [limb.at(high + 0.010 + 0.004 * k, turn, out * q) for k, q in enumerate((0.93, 0.7, 0.35, 0.02))], kit.paint("shirt", (0, 0, 0)), caps=False, look=(0, 0, 1), smooth=None)
    body.add(lid, "shirt", {"neck_01": 0.35, "spine_03": 0.65})


def zip_(body, jacket):
    """Two tapes and a row of teeth down the front, following every fold of the cloth."""
    front = np.flatnonzero((np.abs(jacket.rest[:, 0]) < 1e-4) & (jacket.rest[:, 1] > body.h.joints["spine_02"][0][1]))
    front = front[np.argsort(jacket.rest[front, 2])]
    line = jacket.points[front]
    for _ in range(6):
        line[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4
    path = clothes_curve(line, int(np.linalg.norm(np.diff(line, axis=0), axis=1).sum() / 0.0021))
    way = unit(np.gradient(path, axis=0))
    out = np.cross(np.array([-1.0, 0, 0]), way)
    out = unit(np.where((out[:, 1] < 0)[:, None], -out, out))
    side = np.cross(way, out)
    near = lambda p: front[np.argmin(np.linalg.norm(jacket.points[front][None] - p[:, None], axis=2), axis=1)]
    follow = lambda p: {name: share[near(p)] for name, share in jacket.weights.items()}
    rows = [np.stack([path[k] + side[k] * x * MM + out[k] * y * MM for x, y in ((-7.5, 0.1), (-6.5, 1.3), (-2.4, 1.6), (0, 1.2), (2.4, 1.6), (6.5, 1.3), (7.5, 0.1))]) for k in range(0, len(path), 3)]
    tape = loft("tape", rows, kit.paint("tape", (0, 0, 0)), around=False, look=(0, 1, 0.3), smooth=None)
    points = np.array([v.co[:] for v in tape.data.vertices])
    body.add(tape, "tape", follow(points))
    corners, faces = [], []
    box = np.array([(x, y, z) for z in (-0.55, 0.55) for x, y in ((-2.3, 1.2), (2.3, 1.2), (1.9, 3.0), (-1.9, 3.0))]) * MM
    for k in range(len(path)):
        start = len(corners)
        shift = 0.35 * MM * (1 if k % 2 else -1)
        corners += [path[k] + side[k] * (x + shift) + out[k] * y + way[k] * z for x, y, z in box]
        faces += [tuple(start + i for i in face) for face in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7))]
    teeth = kit.thing("teeth", corners, faces, smooth=None)
    from shapes import solid
    solid(teeth)
    for polygon in teeth.data.polygons:
        polygon.use_smooth = False
    body.add(teeth, "zip", follow(np.array(corners)))
    k = len(path) - 6
    slider = block("slider", (7 * MM, 9 * MM, 4.4 * MM), path[k] + out[k] * 2.6 * MM, None, 1.4 * MM, 2, np.array([side[k], way[k], out[k]]))
    body.add(slider, "zip", "spine_03")
    pull = block("pull", (5 * MM, 19 * MM, 1.3 * MM), path[k] + out[k] * 5.0 * MM - way[k] * 9 * MM, None, 0.6 * MM, 2, np.array([side[k], way[k], out[k]]))
    body.add(pull, "zip", "spine_03")


def shoes(body):
    """Black sneakers on a white sole, over a last of their own: nobody's toes show."""
    pose, h = body.pose, body.h
    turn_ = np.linspace(0, 2 * np.pi, 56, endpoint=False)
    for side, inner in (("l", 1.0), ("r", -1.0)):
        own = np.flatnonzero((h.weights["foot_" + side] + h.weights["ball_" + side] > 0.5) & (h.points[:, 2] < 0.03))
        sole_ = h.points[own]
        back, front = sole_[:, 1].min() - 0.010, sole_[:, 1].max() + 0.014
        heel, toe = sole_[sole_[:, 1] < back + 0.05, 0].mean(), sole_[sole_[:, 1] > front - 0.07, 0].mean()
        to = lambda points: (points - h.joints["foot_" + side][0]) @ pose.turn["foot_" + side].T + pose.head["foot_" + side]

        def section(t, low, wide, high, lean=0.0):
            """Across the shoe: flat below, round above, the big toe's side a little higher."""
            c, s = np.cos(turn_), np.sin(turn_)
            x = wide * np.sign(c) * np.abs(c)**0.72
            z = np.where(s > 0, low + (high - low) * np.abs(s)**0.80 * (1 + 0.10 * inner * c * (t > 0.6)), low - 0.004 * np.abs(s)**0.5)
            return to(np.c_[heel + (toe - heel) * t + 0.006 * inner * np.sin(np.pi * t) + x, np.full(56, back + (front - back) * t) + lean * (z - low), z])
        t = np.array([0.0, 0.012, 0.05, 0.12, 0.22, 0.32, 0.42, 0.52, 0.62, 0.72, 0.82, 0.90, 0.955, 0.988, 1.0])
        wide = np.interp(t, [0, 0.012, 0.05, 0.12, 0.3, 0.5, 0.7, 0.82, 0.92, 0.97, 1.0], [0.010, 0.022, 0.032, 0.0365, 0.0365, 0.041, 0.0485, 0.047, 0.037, 0.026, 0.010])
        high = np.interp(t, [0, 0.012, 0.05, 0.12, 0.30, 0.42, 0.52, 0.65, 0.80, 0.90, 0.97, 1.0], [0.060, 0.090, 0.104, 0.108, 0.104, 0.092, 0.080, 0.066, 0.055, 0.050, 0.040, 0.028])
        made = loft("shoe", [section(a, 0.016, b, c) for a, b, c in zip(t, wide, high)], None, smooth=None)
        kit.change(made, "SUBSURF", levels=1, render_levels=1)
        kit.settle(made)
        body.add(made, "shoe", "foot_" + side)
        rows = []
        outline = np.concatenate([np.c_[wide, t], np.c_[-wide[::-1], t[::-1]]])
        for up, grow in ((0.0, 0.0), (0.003, 0.0035), (0.024, 0.0045), (0.027, 0.003), (0.027, -0.004)):
            x = outline[:, 0] + np.sign(outline[:, 0]) * grow
            y = back + (front - back) * outline[:, 1] + (outline[:, 1] - 0.5) * 2 * grow
            rows.append(to(np.c_[heel + (toe - heel) * outline[:, 1] + 0.006 * inner * np.sin(np.pi * outline[:, 1]) + x, y, np.full(len(x), up)]))
        body.add(loft("sole", rows, None, smooth=50), "sole", "foot_" + side)
        laces = []
        for k in range(5):
            q = 0.50 + 0.065 * k
            top, half = np.interp(q, t, high), 0.019 - 0.0012 * k
            line = np.array([(-half, q, top - 0.0045), (-half * 0.5, q + 0.004, top + 0.0012), (0, q + 0.006, top + 0.0024), (half * 0.5, q + 0.004, top + 0.0012), (half, q, top - 0.0045)])
            path = to(np.c_[heel + (toe - heel) * line[:, 1] + 0.006 * inner * np.sin(np.pi * line[:, 1]) + line[:, 0], back + (front - back) * line[:, 1], line[:, 2]])
            laces.append(sweep("lace", clothes_curve(path, 8), np.array([(-2.6, 0), (0, 1.3), (2.6, 0), (0, -1.3)]) * MM, None, up=pose.turn["foot_" + side][:, 2]))
        for lace in laces:
            body.add(lace, "sole", "foot_" + side)


# --- Watch -------------------------------------------------------------------------------------------------

def watch(body):
    """An old round watch on the left wrist. Its three hands are objects of their own, for the game to turn."""
    pose, h = body.pose, body.h
    a, b = pose.head["lowerarm_l"], pose.head["hand_l"]
    now = pose.points()
    arm = (h.weights["lowerarm_l"] + h.weights["hand_l"] > 0.6)
    back = -pose.turn["hand_l"] @ pose.hands["l"]["axes"][1]
    # Turned on the wrist by a third of the way towards the eye, or whoever wears it could not read it at the wheel
    way, look = unit(b - a), unit(seated.EYE - b)
    look = unit(look - way * (look @ way))
    back = unit(back - way * (back @ way))
    back = about(np.cross(back, look), 0.42 * np.arccos(np.clip(back @ look, -1, 1))) @ back
    limb = Limb(now[arm], a, b, back)
    high = np.linalg.norm(b - a) - 0.012
    turn = np.linspace(-np.pi, np.pi, 72, endpoint=False)
    close = limb.radius(high, turn, over=0.007)
    face = close[36] + 0.0012
    rows = []
    for along, off in ((-9, 0.4), (-9, 2.2), (-7.8, 2.8), (7.8, 2.8), (9, 2.2), (9, 0.4)):
        slim = 1 - 0.18 * np.clip(np.abs(turn) / np.pi, 0, 1)
        rows.append(limb.at(high + along * slim * MM, turn, close + off * MM))
    body.add(loft("strap", rows, kit.paint("strap", (0, 0, 0)), caps=False, closed=True, smooth=40), "strap", "twist_l")
    out, ahead = limb.x, limb.way
    twelve = unit(np.cross(ahead, out))  # read by whoever wears it: 12 lies across the arm, away from the body
    towards = pose.turn["hand_l"] @ pose.hands["l"]["axes"][2]
    if twelve @ towards < 0:
        twelve = -twelve
    middle = limb.at(high, 0.0, face)
    line = [(0.02, 0.6), (15.5, 0.6), (17.2, 2.0), (17.4, 5.2), (16.6, 7.0), (15.2, 7.9), (14.6, 7.7), (14.4, 6.2)]  # its lid stays under the dial: in one plane the two flicker
    body.add(lathe("case", np.array(line) * MM, middle, kit.paint("steel", (0, 0, 0)), out, 72, smooth=40), "steel", "twist_l")
    body.add(lathe("dial", np.array([(14.6, 6.4), (14.5, 6.6), (0.02, 6.6)]) * MM, middle, kit.paint("dial", (0, 0, 0)), out, 48, smooth=40), "dial", "twist_l")
    right = np.cross(twelve, out)
    body.add(lathe("crown", np.array([(0.02, 21.0), (2.3, 21.0), (2.5, 20.6), (2.5, 18.2), (1.2, 18.0), (1.2, 16.5)]) * MM, middle + out * 4.2 * MM, kit.paint("steel", (0, 0, 0)), right, 20, smooth=40), "steel", "twist_l")
    for end in (-1, 1):
        for beside in (-1, 1):
            at = middle + twelve * 0 + unit(np.cross(out, ahead)) * end * 17.5 * MM + ahead * beside * 8.6 * MM + out * 2.6 * MM
            body.add(block("lug", (6 * MM, 2.4 * MM, 3.4 * MM), at, None, 0.8 * MM, 2, np.array([unit(np.cross(out, ahead)), ahead, out])), "steel", "twist_l")
    for k in range(60):
        q = 2 * np.pi * k / 60
        way = twelve * np.cos(q) + right * np.sin(q)
        long, wide = (2.6, 0.75) if k % 15 == 0 else (2.0, 0.55) if k % 5 == 0 else (0.7, 0.22)
        body.add(block("mark", (wide * MM, long * MM, 0.16 * MM), middle + way * (13.6 - long / 2) * MM + out * 6.66 * MM, None, 0.05 * MM, 1, np.array([np.cross(way, out), way, out])), "ink", "twist_l")
    needle = lambda name, long, tail, wide, high_, paint: (np.zeros(3), np.eye(3), [(block(name, (wide * MM, (long + tail) * MM, 0.22 * MM), np.array([0, (long - tail) / 2 * MM, high_ * MM]), None, 0.07 * MM, 1), paint)])
    apart = {"watch_hour": needle("hour", 7.6, 1.8, 1.05, 6.95, "ink"), "watch_minute": needle("minute", 11.8, 2.2, 0.75, 7.20, "ink"), "watch_second": needle("second", 12.6, 3.6, 0.26, 7.42, "second")}
    return apart, {"at": middle, "axes": np.array([right, twelve, out])}


# --- Holds ------------------------------------------------------------------------------------------------

def quaternion(m):
    w = np.sqrt(max(1 + m[0, 0] + m[1, 1] + m[2, 2], 0)) / 2
    x = np.copysign(np.sqrt(max(1 + m[0, 0] - m[1, 1] - m[2, 2], 0)) / 2, m[2, 1] - m[1, 2])
    y = np.copysign(np.sqrt(max(1 - m[0, 0] + m[1, 1] - m[2, 2], 0)) / 2, m[0, 2] - m[2, 0])
    z = np.copysign(np.sqrt(max(1 - m[0, 0] - m[1, 1] + m[2, 2], 0)) / 2, m[1, 0] - m[0, 1])
    q = np.array([x, y, z, w])
    return q / np.linalg.norm(q)


def holds(rest, watch_at):
    """What each hand holds, as text for the game: where the hand is, its turn since the driving pose, and the turns of its fingers."""
    q = lambda turn: "Quaternion(%.5f, %.5f, %.5f, %.5f)" % tuple(quaternion(skinned.turn_to_game(turn)))
    v = lambda at: "Vector3(%.5f, %.5f, %.5f)" % tuple(skinned.to_game(at, MIDDLE))

    def one(pose, side):
        hand = pose.turn["hand_" + side] @ rest.turn["hand_" + side].T
        fingers = []
        for name in FINGERS:
            before = hand
            for k in (1, 2, 3):
                bone = f"{name}_0{k}_{side}"
                now = pose.turn[bone] @ rest.turn[bone].T
                fingers.append(q(before.T @ now))
                before = now
        return '{"at": %s, "turn": %s, "fingers": [%s]}' % (v(pose.head["hand_" + side]), q(hand), ", ".join(fingers))
    lines = ["class_name DriverHolds", "## Made by tools/car/people/driver.py, do not change it here. How the driver's hands hold things in the Öre: where the wrist is, how far the", "## hand is turned from the pose of the model, and each finger joint against the one before it, thumb to little finger.", "", "const ALL := {"]
    lines += [f'\t"wheel_l": {one(rest, "l")},', f'\t"wheel_r": {one(rest, "r")},']
    for name, make in (("knob", seated.hold_knob), ("brake", seated.hold_brake)):
        lines.append(f'\t"{name}": {one(seated.with_hand(make), "r")},')
    back = seated.with_hand(seated.hold_seat)
    lines.append(f'\t"seat": {one(back, "r")},')
    lines += ["}", "## The right hand's fingers when it has rolled round the rim by so many degrees. The left ones are their mirror picture.", "const ROLLED := {"]
    for roll in (-60, -30, 0, 30, 60):
        def hold_rolled(pose):
            return seated.hold_wheel(pose, "r", seated.GRIP["r"], roll=roll)
        text = one(seated.with_hand(hold_rolled), "r")
        lines.append(f'\t{roll}: {text[text.index("[", text.index("fingers")):-1]},')
    lines += ["}", "## Looking back over the right shoulder: how the bones of the back turn, one after the other, and where the eye goes.", "const BACK := {"]
    before = np.eye(3)
    for bone in ("spine_01", "spine_02", "spine_03", "clavicle_r", "clavicle_l"):
        now = back.turn[bone] @ rest.turn[bone].T
        lines.append(f'\t"{bone}": {q(before.T @ now)},')
        if bone.startswith("spine"):
            before = now
    r3 = back.turn["spine_03"] @ rest.turn["spine_03"].T
    eye = r3 @ (seated.EYE - rest.head["spine_03"]) + back.head["spine_03"]
    game = lambda at: skinned.to_game(at, MIDDLE)
    lines += ["}", "const EYE_BACK := Vector3(%.4f, %.4f, %.4f) # how far the eye moves then" % tuple(game(eye) - game(seated.EYE)),
              "const HUB := " + v(seated.WHEEL["middle"]) + " # of the wheel that wheel_l and wheel_r were made for",
              "const GRIPS := {\"l\": %.4f, \"r\": %.4f} # radians on the rim, from three o'clock upwards" % tuple(np.radians(a) for a in (seated.GRIP["l"], seated.GRIP["r"])),
              "const RIM := %.4f" % seated.WHEEL["radius"],
              "const FEET := {" + ", ".join(f'"{name}": {v(at)}' for name, at in seated.ANKLES.items()) + "} # ankles on the floor and on the pedals",
              "const KNEES := {" + ", ".join(f'"{side}": {v(at)}' for side, at in seated.KNEES.items()) + "} # where they point"]
    at, axes = watch_at["at"], skinned.to_game(watch_at["axes"])
    lines.append("const WATCH := Transform3D(Vector3(%s), Vector3(%s), Vector3(%s), %s) # its face: 3 o'clock, towards the eye, 6 o'clock" % (*(", ".join("%.5f" % x for x in one) for one in (axes[0], axes[2], -axes[1])), v(at)))
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    folder, level = kit.arguments("game/car/models/people", "1")
    kit.fresh()
    pose = seated.drive()
    jacket, trousers = (clothes.kept(pose, name, much, seated.KEPT) for name, much in (("jacket", int(level)), ("trousers", 1)))
    body = Body(pose)
    skin(body)
    for one in (jacket, trousers):
        flat = np.stack([one.across / 0.256 + 0.5, np.full(one.across.shape, 0.5)], -1)
        names = list(one.weights)
        made, shares, flat = finer(ironed(one), one.faces, np.stack([one.weights[name] for name in names], 1), flat, 1 if one is jacket else 0, by_corner=True)
        body.add(made, "cloth", dict(zip(names, shares.T)), flat)
    cuffs_and_collar(body, jacket)
    zip_(body, jacket)
    shoes(body)
    apart, watch_at = watch(body)
    body.write(folder, apart)
    with open(os.path.join(folder, "driver_holds.gd"), "w") as out:
        out.write(holds(pose, watch_at))
