"""The owner's own conditions for the rear, measured on the finished car:

    blender -b --factory-startup -P tools/car/models/2102/check.py -- <car.glb>

The pylon lamps stand within the body's outline from behind and from the side, keep off the gap of the doors, and nothing touches
anything while a rear door swings open. Ends with code 1 if one of them is not so.
"""
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path[:0] = [os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "blender")]
import kit  # noqa: E402

PYLON = ("lamp_turn_rear", "lamp_tail", "lamp_brake", "lamp_reverse", "housing_tail", "bulb_tail")
OPEN = 100  # degrees


def places(one):
    m = np.array(one.matrix_world)
    p = np.array([v.co[:] for v in one.data.vertices])
    return p @ m[:3, :3].T + m[:3, 3]


def tree(one, turn=None):
    at = (turn or Matrix()) @ one.matrix_world
    return BVHTree.FromPolygons([at @ v.co for v in one.data.vertices], [tuple(p.vertices) for p in one.data.polygons], epsilon=0.0)


def main(file):
    kit.fresh()
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
    bpy.context.view_layer.update()
    things = {one.name.split(".")[0]: one for one in bpy.context.scene.objects if one.type == "MESH"}
    bad = []
    lamp = np.concatenate([places(one) for name, one in things.items() if name.startswith(PYLON) and name.endswith("_r")])
    # From behind: at every height the wing reaches further out than the lamp. From the side: something of the body reaches further back.
    # Edges are divided first: a flat stretch of metal has few points of its own.
    def filled(one):
        p, out = places(one), []
        for edge in one.data.edges:
            a, b = p[edge.vertices[0]], p[edge.vertices[1]]
            n = int(abs(a[2] - b[2]) / 0.004) + 1
            out.append(a + (b - a) * np.linspace(0, 1, n + 1)[:, None])
        return np.concatenate(out)
    wing, gate = filled(things["wing_br"]), np.concatenate([filled(things["gate_r"]), filled(things["gate_l"])])
    side, back = [], []
    for z in np.arange(lamp[:, 2].min() + 0.004, lamp[:, 2].max(), 0.008):
        near = lambda p: p[np.abs(p[:, 2] - z) < 0.006]
        here, metal, doors = near(lamp), near(wing), near(gate)
        side.append((metal[:, 0].max() - here[:, 0].max(), z))
        rear = [doors[:, 1].min()] if len(doors) else []
        back.append((here[:, 1].min() - min([metal[:, 1].min(), *rear]), z))
    for name, some in (("to the side", side), ("to the rear", back)):
        least, z = min(some)
        print(f"PYLON {name}: at least {least * 1000:.1f} mm inside of the body, at height {z:.2f}")
        if least < 0:
            bad.append(f"the lamp stands past the body {name}")
    inner = places(things["housing_tail_r"])
    door = filled(things["gate_r"])
    least = []
    for z in np.arange(0.62, 1.29, 0.01):
        a, b = inner[np.abs(inner[:, 2] - z) < 0.012], door[np.abs(door[:, 2] - z) < 0.006]
        if len(a) and len(b):
            least.append(a[:, 0].min() - b[:, 0].max())
    print(f"PYLON keeps {min(least) * 1000:.1f} mm from the edge of the door")
    if min(least) < 0.003:
        bad.append("the lamp comes to the door")
    moving = [name for name in things if name.startswith(("gate_", "seal_gate_r", "glass_gate_r", "moulding_gate_r")) and not name.endswith("_l") and name not in ("gate_seal", "gate_seal_middle", "gate_leaf_r", "gate_lettering")]
    still = [name for name in things if name.startswith((*PYLON, "wing_br", "bumper_rear", "gate_leaf_r", "panel_rear", "plate_rear", "roof", "rack", "exhaust", "load_")) and not name.endswith("_l")]
    at = things["gate_r"].matrix_world.translation
    trees = {name: tree(things[name]) for name in still}
    for degrees in range(10, OPEN + 1, 10):
        turn = Matrix.Translation(at) @ Matrix.Rotation(np.radians(degrees), 4, "Z") @ Matrix.Translation(-Vector(at))
        for name in moving:
            swung = tree(things[name], turn)
            for other, where in trees.items():
                hits = swung.overlap(where)
                if hits and not (name == "gate_hinge_r" and other == "gate_leaf_r"):
                    bad.append(f"at {degrees} degrees {name} touches {other} ({len(hits)})")
    print("SWING", OPEN, "degrees,", len(moving), "parts against", len(still))
    for one in bad:
        print("FAIL", one)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main(*kit.arguments("reference/cars/2102/model/car.glb"))
