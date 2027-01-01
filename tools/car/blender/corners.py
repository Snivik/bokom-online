"""The four corners of a finished car, as in a photo studio, to judge its shape.

    blender -b --factory-startup -P tools/car/blender/corners.py -- <car.glb> <folder> [clay|stripes|paint] [names] [samples] [dots wide]

clay: grey all over but for glass and rubber, so that nothing hides behind a colour or a shine.
stripes: a mirror under striped light. A lump in a stripe is a lump in the metal.
paint: the car as it is, in the even light of a cloudy day.
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

VIEWS = {  # where the eye stands, what it looks at, lens
    "front_left": ((-3.55, 5.15, 1.45), (-0.02, 0.10, 0.66), 56),
    "front_right": ((3.55, 5.15, 1.45), (0.02, 0.10, 0.66), 56),
    "rear_left": ((-3.55, -5.45, 1.45), (-0.02, -0.40, 0.66), 56),
    "rear_right": ((3.55, -5.45, 1.45), (0.02, -0.40, 0.66), 56),
    "side_left": ((-9.0, -0.224, 1.05), (0, -0.224, 0.70), 72),
    "front": ((0, 8.4, 1.0), (0, 0, 0.70), 110),
    "rear": ((0, -8.8, 1.0), (0, 0, 0.70), 110),
    "pillar_left": ((-2.30, 2.05, 1.42), (-0.62, 0.42, 1.06), 70),
    "pillar_right": ((2.30, 2.05, 1.42), (0.62, 0.42, 1.06), 70),
    "pillar_head": ((-1.75, 1.95, 1.62), (-0.60, 0.34, 1.28), 95),
    "window_front": ((-2.75, 0.55, 1.25), (-0.68, 0.20, 1.16), 78),
    "window_rear": ((-2.75, -1.05, 1.25), (-0.68, -0.62, 1.16), 78),
    "gutter": ((-1.70, 0.35, 1.30), (-0.64, -0.12, 1.34), 110),
    "nose_left": ((-1.55, 3.35, 0.95), (-0.42, 1.60, 0.60), 62),
}
SHOWN = ("glass", "rubber", "tyre", "lens", "mirror", "bulb", "reflector", "under", "quilt")  # these keep their looks in clay


def striped():
    paint = bpy.data.materials.new("stripes")
    paint.use_nodes = True
    nodes, links = paint.node_tree.nodes, paint.node_tree.links
    nodes.clear()
    out, shine, frame, split, wave, steps = (nodes.new(one) for one in ("ShaderNodeOutputMaterial", "ShaderNodeEmission", "ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMath", "ShaderNodeMath"))
    wave.operation, steps.operation = "SINE", "GREATER_THAN"
    more = nodes.new("ShaderNodeMath")
    more.operation, more.inputs[1].default_value = "MULTIPLY", 34.0
    links.new(frame.outputs["Reflection"], split.inputs[0])
    links.new(split.outputs["Z"], more.inputs[0])
    links.new(more.outputs[0], wave.inputs[0])
    links.new(wave.outputs[0], steps.inputs[0])
    steps.inputs[1].default_value = 0.0
    links.new(steps.outputs[0], shine.inputs["Strength"])
    links.new(shine.outputs[0], out.inputs["Surface"])
    return paint


def studio(bright):
    """An even grey hall: one wide soft lamp above, one at each side, a floor that takes a shadow."""
    scene = bpy.context.scene
    world = bpy.data.worlds.new("hall")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.65, 0.70, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    for place, size, power in [((0, 0, 5.2), (6.5, 3.2), 420), ((-6.5, 1.5, 3.0), (6, 2.2), 230), ((6.5, -1.5, 3.0), (6, 2.2), 230)]:
        lamp = bpy.data.lights.new("lamp", "AREA")
        lamp.shape, lamp.size, lamp.size_y, lamp.energy = "RECTANGLE", *size, power * bright
        made = bpy.data.objects.new("lamp", lamp)
        made.location = place
        from mathutils import Vector
        made.rotation_euler = (Vector((0, 0, 0.5)) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(made)
    bpy.ops.mesh.primitive_plane_add(size=80)
    bpy.context.object.data.materials.append(kit.paint("floor", (0.30, 0.30, 0.31), 0.75))


if __name__ == "__main__":
    file, folder, look, names, samples, wide = kit.arguments("", "", "clay", "front_left,front_right,rear_left,rear_right", "64", "1600")
    kit.fresh()
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
    if look != "paint":
        cover = striped() if look == "stripes" else kit.paint("clay", (0.40, 0.40, 0.41), 0.42)
        for mesh in bpy.data.meshes:
            for i, one in enumerate(mesh.materials):
                if one and not one.name.startswith(SHOWN):
                    mesh.materials[i] = cover
    studio(1.0)
    os.makedirs(folder, exist_ok=True)
    for name in names.split(","):
        eye, at, lens = VIEWS[name]
        kit.shoot(os.path.join(os.path.abspath(folder), f"{look}_{name}.png"), eye, at, (int(wide), int(int(wide) * 9 / 16)), lens, samples=int(samples))
        print("PICTURE", look, name)
