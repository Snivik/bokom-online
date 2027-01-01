"""The name of the game in chrome on the dark boot lid of a car, for the end of a film. Headlamps go past and light it up.

    blender -b --factory-startup -P tools/film/title.py -- <word of brand.WORDS> <out> <pictures> <wide> <high> film|still [hit]

`hit` is the second in which the lamps stand right before it: put it on the last beat of the song. AT=0.4 takes the still at that share of the whole. Writes <out>_0000.png and so on, or one picture <out>_1.png. The letters are our own (tools/car/blender/brand.py).
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "car", "blender"))
from mathutils import Vector  # noqa: E402
import brand  # noqa: E402
import kit  # noqa: E402

bpy = kit.bpy
word, out, many, wide, high, how, *more = sys.argv[sys.argv.index("--") + 1:]
many = int(many)
hit = float(more[0]) if more else 0.3 * many / 60
kit.fresh()
scene = bpy.context.scene


def paint(name, colour, metal, rough, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*colour, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Coat Roughness"].default_value = 0.06
    return m


def put(name, data):
    one = bpy.data.objects.new(name, data)
    scene.collection.objects.link(one)
    return one


chrome = paint("chrome", (0.86, 0.87, 0.90), 1.0, 0.09)
letters = brand.lettering(chrome, word, 0.052, word)
for face in letters.data.polygons:
    face.use_smooth = True
long = max(v.co.x for v in letters.data.vertices)
letters.location.x = -long / 2
low = min(v.co.z for v in letters.data.vertices)
letters.location.z = -low - 0.026

# The sheet it sits on: dark red, curved a little, with old lacquer
n = 60
corners = [((i / n - 0.5) * 0.9, 0.35 * ((i / n - 0.5) ** 2) * 0.12 + 0.5 * ((j / n - 0.5) ** 2) * 0.10, (j / n - 0.5) * 1.4) for j in range(n + 1) for i in range(n + 1)]
faces = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(n) for i in range(n)]
sheet = kit.thing("sheet", corners, faces, paint("lacquer", (0.020, 0.0022, 0.0020), 0.0, 0.42, 0.55), 60)
sheet.location.y = 0.0002

# Snow that has stuck to it, and to the upper edges of the letters
dice = random.Random(4)
white = paint("snow", (0.80, 0.83, 0.88), 0.0, 0.75)
flake = bpy.data.meshes.new("flake")
bm = kit.bmesh.new()
kit.bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
bm.to_mesh(flake)
bm.free()
flake.materials.append(white)
tops = [v.co for v in letters.data.vertices if v.normal.z > 0.75 and v.normal.y < 0.2]
for k in range(1500):
    one = put("flake", flake)
    size = 0.00035 + 0.0011 * dice.random() ** 3
    if k < 620 and tops:
        at = dice.choice(tops)
        one.location = (at.x + letters.location.x, at.y, at.z + letters.location.z + size * 0.2)
    else:
        one.location = (dice.uniform(-0.2, 0.2), -size * 0.2, dice.uniform(-0.34, 0.34))
    one.scale = (size * dice.uniform(0.8, 1.6), size * dice.uniform(0.5, 1.0), size * dice.uniform(0.7, 1.2))
    one.rotation_euler = (dice.random() * 3, dice.random() * 3, dice.random() * 3)
# and some that falls past
falling = []
for k in range(46):
    one = put("falls", flake)
    size = dice.uniform(0.0006, 0.0016)
    one.scale = (size, size, size)
    falling.append((one, dice.uniform(-0.14, 0.14), dice.uniform(-0.16, -0.03), dice.uniform(-0.3, 0.5), dice.uniform(0.10, 0.19), dice.uniform(-0.05, 0.02)))


def lamp(name, colour, size):
    data = bpy.data.lights.new(name, "AREA")
    data.shape = "DISK"
    data.color, data.size = colour, size
    return put(name, data)


ahead = [lamp("left", (1.0, 0.84, 0.62), 0.11), lamp("right", (1.0, 0.84, 0.62), 0.11)]
tails = lamp("tails", (1.0, 0.05, 0.02), 0.3)
street = lamp("street", (0.45, 0.62, 1.0), 0.5)
street.location, street.data.energy = (-0.5, -0.7, 1.1), 1.3
aim_later = [(street, (0, 0, 0))]
only = bpy.data.collections.new("mirrors")
only.objects.link(letters)
soft = [lamp("above", (0.66, 0.79, 1.0), 1.0), lamp("below", (1.0, 0.66, 0.38), 1.0)]
for one, at in zip(soft, ((0.0, -1.0, 0.86), (0.1, -1.0, -0.80))):  # what chrome has to show: a pale sky and a lit road, with the dark horizon between them. The sheet does not see them
    one.location = at
    one.data.shape, one.data.size, one.data.size_y = "RECTANGLE", 2.6, 1.05
    one.light_linking.receiver_collection = only
aim_later += [(soft[0], (0, 0, 0)), (soft[1], (0, 0, 0))]
scene.world = bpy.data.worlds.new("night")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.004, 0.006, 0.012, 1)

eye = put("eye", bpy.data.cameras.new("eye"))
eye.data.lens, eye.data.sensor_fit = 60, "HORIZONTAL"
scene.camera = eye


def aim(one, to):
    one.rotation_euler = (Vector(to) - one.location).to_track_quat("-Z", "Y").to_euler()


for one, to in aim_later:
    aim(one, to)


def pose(t):
    """Everything as it is after `t` of the whole, 0 to 1."""
    since = t * many / 60 - hit  # seconds since the lamps stood before it, below 0 before
    far = 0.375 - 0.030 * t
    eye.location = (0.035 - 0.05 * t, -far, 0.012)
    aim(eye, (0.0, 0.0, 0.004))
    goes = min(1.8, max(-2.4, since * (2.6 if since < 0 else 1.45)))  # a car comes from the left, close by, and is gone
    for one, off in zip(ahead, (-0.13, 0.13)):
        one.location = (goes + off, -0.95, 0.10)
        aim(one, (goes * 0.25, 0, 0))
        one.data.energy = 13 * math.exp(-(goes / 0.75) ** 2) + 0.0001
    after = min(1.0, max(0.0, (since - 0.44) / 0.74))
    tails.location = (0.75, -0.8, 0.05)
    aim(tails, (0, 0, 0))
    tails.data.energy = 5.0 * after * math.exp(-max(0.0, since - 1.18) * 0.8)
    street.data.energy = 1.3 + 2.4 * min(1.0, max(0.0, (since - 0.18) / 1.1))  # so that the name can still be read when they are gone
    soft[0].data.energy, soft[1].data.energy = (much * (0.12 + 0.88 * min(1.0, max(0.0, (since + 0.25) / 0.6))) for much in (34.0, 9.0))
    for one, x, y, z, falls, drifts in falling:
        s = t * many / 60
        one.location = (x + drifts * s, y, (z - falls * s + 0.32) % 0.64 - 0.32)


scene.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind
        prefs.get_devices()
        for one in prefs.devices:
            one.use = one.type == kind
        scene.cycles.device = "GPU"
        break
    except TypeError:
        continue
scene.cycles.samples = 40
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 5
scene.render.use_persistent_data = True
scene.render.resolution_x, scene.render.resolution_y = int(wide), int(high)
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Punchy"
if how == "still":
    many_to = [float(os.environ.get("AT", 0.36))]
    for t in many_to:
        pose(t)
        scene.render.filepath = out + "_1.png"
        bpy.ops.render.render(write_still=True)
else:
    for k in range(many):
        pose(k / many)
        scene.render.filepath = "%s_%04d.png" % (out, k)
        bpy.ops.render.render(write_still=True)
