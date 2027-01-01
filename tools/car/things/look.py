"""Pictures of the things in a car, side by side: blender -b --factory-startup -P tools/car/things/look.py -- <folder with things.gltf> <file.png> hang|stand|cup"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import kit  # noqa: E402

bpy = kit.bpy
SHOWN = {"hang": ("toy_",), "stand": ("dash_",), "cup": ("cup_",)}
folder, file, which = kit.arguments("/tmp/things", "/tmp/things.png", "hang")
kit.fresh()
bpy.ops.import_scene.gltf(filepath=os.path.join(folder, "things.gltf"))
bpy.context.view_layer.update()
kit.stage(strength=0.35)
names = [o.name for o in bpy.context.scene.objects if o.type == "MESH"]
shown = [n for n in names if n.startswith(SHOWN[which]) and n != "dash_dog_head"]
for name in names:
    one = bpy.data.objects[name]
    if name in shown:
        k = shown.index(name)
        lift = 0.16 if which == "hang" else 0.0
        one.location = (k * 0.105, 0, lift)
        if name == "dash_dog":
            head = bpy.data.objects["dash_dog_head"]
            head.location.x += one.location.x
        if which == "cup":
            for base in ("holder",):
                copy = bpy.data.objects[base].copy()
                copy.location = one.location
                bpy.context.collection.objects.link(copy)
    elif name != "dash_dog_head" or which != "stand":
        one.hide_render = True
for one in bpy.context.scene.objects:
    if one.name.startswith("holder."):
        one.hide_render = False
wide = (len(shown) - 1) * 0.105
high = 0.09 if which != "stand" else 0.035
kit.shoot(file, (wide * 0.62, -1.15, high + 0.30), (wide / 2, 0, high), size=(1800, 760 if which != "stand" else 800), lens=62 if which == "hang" else 66 if which == "cup" else 120, samples=64)
