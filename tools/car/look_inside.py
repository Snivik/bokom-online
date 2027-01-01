"""Look at the inside of a car while it is being built, and find what sticks out of its skin.

    blender -b --factory-startup -P tools/car/look_inside.py -- <id> <parts> <picture.png> [views...]

`parts` are modules of tools/car/models/<id>/ with a make(paints), such as seats,levers, or files: car.glb, or car.glb,inside.glb
where the second takes the place of what has the same names in the first. A view is the name of a photo in
docs/cars/<id>/inside_cameras.json, to lay the picture beside it, or an eye and what it looks at: x,y,z,x,y,z,lens in metres of the
model and millimetres. "clay" as a view makes everything grey, which shows shapes best. Modules are also held against the
outside of the body: whatever comes closer than 4 mm to the painted side is listed.
"""
import importlib
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "blender"))
import kit  # noqa: E402

bpy = kit.bpy
CLOSE = 0.004


def lamp(at, size, power):
    data = bpy.data.lights.new("lamp", "AREA")
    data.size, data.energy = size, power
    made = bpy.data.objects.new("lamp", data)
    bpy.context.collection.objects.link(made)
    made.location = at
    made.rotation_euler = (kit.Vector((0, 0.4, 0.8)) - kit.Vector(at)).to_track_quat("-Z", "Y").to_euler()


def pokes(made):
    """Parts that come through the skin, or nearly."""
    import surfaces
    from shapes import Metal
    metal = Metal(surfaces.Metal().outside)
    for one in made:
        turn = np.array(one.matrix_world)
        places = np.array([v.co[:] for v in one.data.vertices]) @ turn[:3, :3].T + turn[:3, 3]
        far = metal.outside(places)
        if far.max() > -CLOSE:
            print(f"POKES {one.name:16} {far.max() * 1000:6.1f} mm at {places[far.argmax()].round(3).tolist()}, {(far > -CLOSE).sum()} of {len(far)} places")


if __name__ == "__main__":
    car, parts, picture, *views = kit.arguments("2101", "", "/tmp/inside.png")
    sys.path.insert(0, os.path.join(HERE, "models", car))
    kit.fresh()
    files = parts.endswith(".glb")
    if files:
        kit.stage(sun=(35, 205), strength=0.13)
        for file in parts.split(","):
            old = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
            names = {one.name.split(".")[0] for one in set(bpy.data.objects) - old}
            for one in old:
                if one.name.split(".")[0] in names:
                    bpy.data.objects.remove(one)
        lamp((0, -0.25, 1.34), 0.5, 1.6)
        bpy.context.scene.view_settings.exposure = 0.9
    else:
        import colours
        paints, made = colours.inside(), []
        for name in parts.split(","):
            made += importlib.import_module(name).make(paints)
        bpy.context.view_layer.update()
        pokes(made)
        world = bpy.data.worlds.new("day")
        bpy.context.scene.world = world
        back = world.node_tree.nodes["Background"]
        back.inputs["Color"].default_value, back.inputs["Strength"].default_value = (0.75, 0.82, 0.95, 1), 0.55
        for at, size, power in (((-0.4, 2.2, 2.6), 1.6, 60), ((1.8, -0.6, 1.9), 1.2, 22), ((-1.8, -0.4, 1.7), 1.0, 14)):
            lamp(at, size, power)
    if "clay" in views:
        clay = kit.paint("clay", (0.45, 0.45, 0.45), 0.45)
        for one in bpy.data.objects:
            for slot in one.material_slots:
                slot.material = clay
        views.remove("clay")
    sight = None
    stem, _ = os.path.splitext(picture)
    for k, view in enumerate(views):
        file = f"{stem}_{k}.png" if len(views) > 1 else stem + ".png"
        if "," in view:
            q = [float(v) for v in view.split(",")]
            kit.shoot(file, q[:3], q[3:6], (1500, 940), q[6], samples=64)
            continue
        if not sight:
            from sight import Sight
            sight = Sight(os.path.join(HERE, "..", "..", "docs", "cars", car, "inside_cameras.json"))
        wide, high = sight.sizes[view]
        kit.through(file, size=(1200, round(1200 * high / wide)), samples=64, **sight.through(view))
