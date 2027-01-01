"""A tracksuit for a body in a pose. It begins as a loose shell round the standing body, and Blender's cloth simulation lets it
hang while the body sits down and reaches out, so that every fold comes from a movement and none is drawn.

    draped(pose, "jacket", level) -> Garment
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "blender"), HERE]
import kit  # noqa: E402
from human import unit  # noqa: E402

bpy = kit.bpy
MOVES, RESTS, KEYS = 48, 34, 13  # frames in which the body moves and in which the cloth settles, and poses on the way
SLEEVE = {"l": 0.70, "r": 0.90}  # how much of the forearm is covered: the left one shows the watch


class Garment:
    """`points` in the pose, `rest` round the standing body, `faces`, `weights` as {bone: shares}, `across`: metres from the seam where
    the stripes run, for every corner of every face."""


def _share(h, names):
    return sum(h.weights[one] for one in names)


def _along(h, bone, points):
    a, b = h.joints[bone][0], h.joints[bone][1]
    return (points - a) @ (b - a) / ((b - a) @ (b - a))


def _smooth(points, faces, rounds, held):
    """Lets go of muscles and ribs: every point moves to the middle of its neighbours, except those held."""
    edges = np.unique(np.sort(np.concatenate([faces[:, [k, (k + 1) % 4]] for k in range(4)]), axis=1), axis=0)
    for _ in range(rounds):
        total, count = np.zeros_like(points), np.zeros(len(points))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, edges[:, a], points[edges[:, b]])
            np.add.at(count, edges[:, a], 1)
        points = np.where(held[:, None], points, points * 0.5 + total / np.maximum(count, 1)[:, None] * 0.5)
    return points


def _seam(h, points, bones, up):
    """Metres round a limb from the line where its stripes run. `up` is where that line lies on the first bone."""
    x, y, near = np.zeros(len(points)), np.zeros(len(points)), np.zeros(len(points))
    before = None
    for bone, share in bones:
        a, b = h.joints[bone]
        way = unit(b - a)
        if before is not None:  # carried round the bend without turning
            from pose import turned_to
            up = turned_to(before, way) @ up
        up, before = unit(up - way * (up @ way)), way
        far = points - a
        flat = far - (far @ way)[:, None] * way
        size = np.linalg.norm(flat, axis=1)
        x += share * (flat @ up) / np.maximum(size, 1e-6)
        y += share * (flat @ np.cross(way, up)) / np.maximum(size, 1e-6)
        near += share * size
    return np.arctan2(y, x), near


def _shell(h, chosen, out, held, seams):
    """A shell from faces of the body: base points, faces, weights and the metres from the seams for each corner."""
    faces = h.faces[h.groups["body"]]
    normal = np.zeros_like(h.points)
    for k in range(4):
        way = np.cross(h.points[faces[:, (k + 1) % 4]] - h.points[faces[:, k]], h.points[faces[:, k - 1]] - h.points[faces[:, k]])
        np.add.at(normal, faces[:, k], way)
    normal = unit(normal)
    faces = faces[chosen[faces].all(1)]
    used, new = np.unique(faces, return_inverse=True)
    faces = new.reshape(faces.shape)
    points = h.points[used] + normal[used] * out[used, None]
    points = _smooth(points, faces, 14, held[used])
    around, size = seams(h.points[used])
    corner = around[faces]
    corner = np.where(corner - corner[:, :1] > np.pi, corner - 2 * np.pi, np.where(corner - corner[:, :1] < -np.pi, corner + 2 * np.pi, corner))
    return used, points, faces, corner * size[faces]


def jacket(h):
    p, up = h.points, np.array([0, 0, 1.0])
    arms = {s: _share(h, [f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}"]) for s in "lr"}
    chosen = (_share(h, ["head"]) < 0.02) & (p[:, 2] < h.joints["neck_01"][0][2] + 0.012) & (p[:, 2] > h.joints["thigh_l"][0][2] + 0.035)
    chosen |= (arms["l"] > 0.5) | (arms["r"] > 0.5)
    for s in "lr":
        fingers = 1 - sum(h.weights[one] for one in h.weights if one.endswith("_" + s) and one.split("_")[0] in ("thumb", "index", "middle", "ring", "pinky"))
        chosen &= ~((arms[s] > 0.5) & (_along(h, "lowerarm_" + s, p) > SLEEVE[s])) & (fingers > 0.99) & (h.weights["hand_" + s] < 0.5)
    slim = np.maximum(h.weights["lowerarm_l"], h.weights["lowerarm_r"])
    out = 0.019 - 0.006 * slim
    neck = np.clip((p[:, 2] - h.joints["neck_01"][0][2] + 0.07) / 0.06, 0, 1) * (np.abs(p[:, 0]) < 0.10)
    out = out * (1 - 0.6 * neck)
    held = np.zeros(len(p), bool)

    def seams(q):
        k = np.unique(h.faces[h.groups["body"]][chosen[h.faces[h.groups["body"]]].all(1)])
        a, size = np.full(len(q), np.pi), np.full(len(q), 0.2)
        for s in "lr":
            low, high = h.weights["lowerarm_" + s][k], h.weights["upperarm_" + s][k]
            some = q[:, 0] * h.joints["upperarm_" + s][0][0] > 0
            angle, near = _seam(h, q, [("clavicle_" + s, np.clip(1 - low - high, 0, 1)), ("upperarm_" + s, high), ("lowerarm_" + s, low)], up)
            a, size = np.where(some, angle, a), np.where(some, near, size)
        return a, size
    return _shell(h, chosen, out, held, seams)


def trousers(h):
    p = h.points
    legs = {s: _share(h, [f"thigh_{s}", f"calf_{s}"]) for s in "lr"}
    chosen = (p[:, 2] < h.joints["thigh_l"][0][2] + 0.10) & (p[:, 2] > 0.055) & (_share(h, [one for one in h.weights if one.startswith(("hand", "lowerarm", "upperarm", "thumb", "index", "middle", "ring", "pinky"))]) < 0.01)
    out = 0.010 + 0.012 * np.clip(1 - np.abs(p[:, 2] - 0.30) / 0.35, 0, 1)

    def seams(q):
        k = np.unique(h.faces[h.groups["body"]][chosen[h.faces[h.groups["body"]]].all(1)])
        a, size = np.zeros(len(q)), np.zeros(len(q))
        for s, side in (("l", -1.0), ("r", 1.0)):
            low = h.weights["calf_" + s][k] + h.weights["foot_" + s][k]
            some = q[:, 0] * side >= 0
            angle, near = _seam(h, q, [("thigh_" + s, 1 - low), ("calf_" + s, low)], np.array([side, 0, 0]))
            a, size = np.where(some, angle, a), np.where(some, near, size)
        return a, size
    return _shell(h, chosen, out, np.zeros(len(p), bool), seams)


def _finer(h, name, shell, level):
    """Smaller faces, with weights and seams shared out between the old points."""
    used, points, faces, across = shell
    made = kit.thing(name, points.tolist(), faces.tolist(), smooth=None)
    layer = made.data.uv_layers.new(name="across")
    layer.data.foreach_set("uv", np.stack([across.ravel(), np.zeros(across.size)], 1).astype(np.float32).ravel())
    bones = [one for one in h.weights if h.weights[one][used].max() > 0.001]
    for one in bones:
        group = made.vertex_groups.new(name=one)
        share = h.weights[one][used]
        for k in np.flatnonzero(share > 0.001):
            group.add([int(k)], float(share[k]), "REPLACE")
    kit.change(made, "SUBSURF", levels=level, render_levels=level)
    kit.settle(made)
    garment, mesh = Garment(), made.data
    garment.name, garment.object = name, made
    garment.rest = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", garment.rest)
    garment.rest = garment.rest.reshape(-1, 3)
    garment.faces = np.array([tuple(one.vertices) for one in mesh.polygons])
    garment.across = np.empty(len(mesh.loops) * 2)
    mesh.uv_layers[0].data.foreach_get("uv", garment.across)
    garment.across = garment.across.reshape(-1, 4, 2)[:, :, 0]
    garment.weights = {one: np.zeros(len(garment.rest)) for one in h.weights}
    names = [one.name for one in made.vertex_groups]
    for vertex in mesh.vertices:
        for one in vertex.groups:
            garment.weights[names[one.group]][vertex.index] = one.weight
    whole = np.maximum(sum(garment.weights.values()), 1e-9)
    garment.weights = {one: share / whole for one, share in garment.weights.items()}
    return garment


def _moving(made, shapes):
    """Shape keys that take an object from one list of points to the next."""
    made.shape_key_add(name="stands", from_mix=False)
    frames = np.linspace(1, 1 + MOVES, len(shapes))
    for k, points in enumerate(shapes[1:], 1):
        key = made.shape_key_add(name=f"way_{k}", from_mix=False)
        key.data.foreach_set("co", points.astype(np.float32).ravel())
        for at, value in ((frames[k - 1], 0.0), (frames[k], 1.0), (frames[min(k + 1, len(frames) - 1)], 0.0 if k + 1 < len(frames) else 1.0)):
            key.value = value
            key.keyframe_insert("value", frame=float(at))
    action = made.data.shape_keys.animation_data.action
    for curve in kit.curves_of(action):
        for one in curve.keyframe_points:
            one.interpolation = "LINEAR"


def draped(pose, name, level):
    """One garment after the simulation. Takes some minutes at level 2, so driver.py keeps the result."""
    h = pose.h
    on_the_way = [pose.part_way(k / (KEYS - 1)) for k in range(KEYS)]
    faces = h.faces[h.groups["body"]]
    used, new = np.unique(faces, return_inverse=True)
    body = kit.thing("body", h.points[used].tolist(), new.reshape(faces.shape).tolist(), smooth=None)
    _moving(body, [one.points(used) for one in on_the_way])
    kit.change(body, "COLLISION")
    body.collision.thickness_outer, body.collision.cloth_friction = 0.004, 12.0
    garments = [_finer(h, name, {"jacket": jacket, "trousers": trousers}[name](h), level)]
    for garment in garments:
        made = garment.object
        _moving(made, [one.points(places=garment.rest, weights=garment.weights) for one in on_the_way])
        edge = _borders(garment.faces, len(garment.rest))
        pin = made.vertex_groups.new(name="pin")
        pin.add([int(k) for k in np.flatnonzero(edge)], 1.0, "REPLACE")
        cloth = made.modifiers.new("cloth", "CLOTH")
        s, c = cloth.settings, cloth.collision_settings
        s.quality, s.mass, s.air_damping = 9, 0.28, 1.5
        s.tension_stiffness = s.compression_stiffness = 22
        s.shear_stiffness, s.bending_stiffness = 9, 0.45
        s.tension_damping = s.compression_damping = 12
        s.vertex_group_mass, s.pin_stiffness = "pin", 1.0
        s.shrink_min = -0.045  # a little more cloth than body, which is where folds come from
        c.collision_quality, c.distance_min, c.use_self_collision, c.self_distance_min, c.self_friction = 4, 0.003, True, 0.0025, 6
        cloth.point_cache.frame_start, cloth.point_cache.frame_end = 1, 1 + MOVES + RESTS
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, 1 + MOVES + RESTS
    for frame in range(1, scene.frame_end + 1):
        scene.frame_set(frame)
    seen = bpy.context.evaluated_depsgraph_get()
    for garment in garments:
        mesh = garment.object.evaluated_get(seen).to_mesh()
        garment.points = np.empty(len(mesh.vertices) * 3)
        mesh.vertices.foreach_get("co", garment.points)
        garment.points = garment.points.reshape(-1, 3)
        garment.skin = on_the_way[-1].points(places=garment.rest, weights=garment.weights)
        print("CLOTH", garment.name, len(garment.points), "points, moved from the skin by up to %.0f mm" % (np.linalg.norm(garment.points - garment.skin, axis=1).max() * 1000))
        bpy.data.objects.remove(garment.object)
        del garment.object
    bpy.data.objects.remove(body)
    return garments[0]


def _borders(faces, many):
    """Points on an open edge."""
    edges = np.sort(np.concatenate([faces[:, [k, (k + 1) % 4]] for k in range(4)]), axis=1)
    _, first, count = np.unique(edges, axis=0, return_index=True, return_counts=True)
    out = np.zeros(many, bool)
    out[edges[first[count == 1]].ravel()] = True
    return out


def kept(pose, name, level, folder):
    """The garment from a file, or simulated and written there if anything it depends on has changed."""
    import hashlib
    sum_ = hashlib.sha256(pose.points().round(5).tobytes())
    sum_.update(open(os.path.abspath(__file__), "rb").read())
    file = os.path.join(folder, f"{name}_{level}_{sum_.hexdigest()[:12]}.npz")
    if not os.path.exists(file):
        one = draped(pose, name, level)
        os.makedirs(folder, exist_ok=True)
        np.savez_compressed(file, rest=one.rest, points=one.points, faces=one.faces, across=one.across, bones=list(one.weights), weights=np.array(list(one.weights.values()), np.float32))
    told, one = np.load(file), Garment()
    one.name, one.rest, one.points, one.faces, one.across = name, told["rest"], told["points"], told["faces"], told["across"]
    one.weights = dict(zip([str(b) for b in told["bones"]], told["weights"].astype(float)))
    return one


if __name__ == "__main__":  # blender -b --factory-startup -P tools/car/people/clothes.py -- jacket 2
    import seated
    kit.fresh()
    what, level = kit.arguments("jacket", "1")
    kept(seated.drive(), what, int(level), seated.KEPT)
