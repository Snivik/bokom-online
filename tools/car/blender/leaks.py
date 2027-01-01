"""Does light get through the cabin where it cannot?

    blender -b --factory-startup -P tools/car/blender/leaks.py -- <folder of the car in the game> [how many places] [how many directions]

What one sees of a cabin throws no shadow: a rough copy, "cast", does that for all of it, and "shade" for the metal round it. Where that copy has a gap, a lamp
outside paints bright spots on parts that lie in the dark. This looks from the driver's eye at places all over the cabin, and from
each towards lamps all round. A way that is barred by the model but open in its copy is a leak. Prints how many there are and
where they crowd. Ways that only brush past something are left out, a copy cannot be that exact."""
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

EYE = Vector((-0.330, 1.140, -0.070))
NEAR, THICK = 0.004, 0.006  # metres a ray starts above the surface; and how deep in the model it must run to count as barred


def triangles(name):
    mesh = bpy.data.objects[name].data
    mesh.calc_loop_triangles()
    turn = bpy.data.objects[name].matrix_world
    places = [turn @ v.co for v in mesh.vertices]
    places = [Vector((p.x, p.z, -p.y)) for p in places]  # as the game has them
    return places, [tuple(t.vertices) for t in mesh.loop_triangles]


def barred(tree, at, way, thick=0.0):
    """Is something in the way, and if so not just by its rim?"""
    hit = tree.ray_cast(at, way, 4.0)
    if hit[0] is None:
        return False
    if not thick:
        return True
    side = way.orthogonal().normalized() * thick
    other = way.cross(side)
    return all(tree.ray_cast(at + off, way, 4.0)[0] is not None for off in (side, -side, other, -other))


def joined(*those):
    places, faces = [], []
    for name in those:
        more, sides = triangles(name)
        faces += [tuple(k + len(places) for k in one) for one in sides]
        places += more
    return BVHTree.FromPolygons(places, faces)


def main(folder, many=9000, ways=90):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for file in ("inside.gltf", "car.gltf"):
        bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.abspath(folder), file))
    whole, copy = joined("fixed"), joined("cast", "shade")
    rng = np.random.default_rng(3)
    turn, up = rng.uniform(0, 2 * np.pi, ways), rng.uniform(0.05, 0.85, ways)
    lamps = [Vector((np.sin(a) * np.cos(u), np.sin(u), -np.cos(a) * np.cos(u))) for a, u in zip(turn, up)]
    seen, leaks = 0, []
    for right, high in zip(rng.uniform(-1.4, 1.4, many), rng.uniform(-1.2, 0.5, many)):
        look = Vector((np.sin(right) * np.cos(high), np.sin(high), -np.cos(right) * np.cos(high)))
        at, out, _, _ = whole.ray_cast(EYE, look, 3.0)
        if at is None:
            continue
        out = -out if out.dot(look) > 0 else out
        at = at + out * NEAR
        seen += 1
        for way in lamps:
            if out.dot(way) > 0.02 and not barred(copy, at, way) and barred(whole, at, way, THICK):
                leaks.append((*at, *way))
    leaks = np.array(leaks).reshape(-1, 6)
    print(f"LEAKS {len(leaks)} of {seen * ways} ways, from {seen} places in {os.path.basename(os.path.abspath(folder))}: {1e3 * len(leaks) / max(seen * ways, 1):.2f} in a thousand")
    if len(leaks):
        cell, count = np.unique(np.floor(leaks[:, :3] / 0.05).astype(int), axis=0, return_counts=True)
        for k in np.argsort(-count)[:14]:
            print("  about %.2f right, %.2f up, %.2f back: %d" % (*(cell[k] * 0.05 + 0.025), count[k]))
    return leaks


if __name__ == "__main__":
    told = sys.argv[sys.argv.index("--") + 1:]
    main(told[0], *(int(one) for one in told[1:]))
