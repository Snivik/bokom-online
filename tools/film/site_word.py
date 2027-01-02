"""The word BOKOM for the website: five snowed-in panel blocks at night with lit kitchens, a sodium lamp, and an Öre going past sideways.

    blender -b --factory-startup -P tools/film/site_word.py -- <out.png> [wide] [high] [samples]

The picture is transparent and cut to its edges, and the snow it stands on fades out, so it can lie on a film. The letters are drawn here and follow no typeface.
One storey is one unit high.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "car", "blender"))
from mathutils import Matrix, Vector, noise  # noqa: E402
import kit  # noqa: E402

bpy = kit.bpy
out, wide, high, samples = kit.arguments("/tmp/word.png", "2000", "900", "96")
kit.fresh()
scene = bpy.context.scene
dice = random.Random(7)
SODIUM, LED, TAIL = (1.0, 0.36, 0.06), (0.62, 0.78, 1.0), (1.0, 0.03, 0.012)
HIGH, DEEP, GAP = 7.0, 2.4, 1.0
LETTERS = {  # outline, then the holes
    "B": (5.7, [(0, 0), (4.7, 0), (5.7, 1.0), (5.7, 2.85), (5.05, 3.5), (5.55, 4.1), (5.55, 6.0), (4.55, 7), (0, 7)], [(2, 1.5), (3.35, 1.5), (3.75, 1.9), (3.75, 2.6), (3.45, 2.9), (2, 2.9)], [(2, 4.15), (3.35, 4.15), (3.65, 4.45), (3.65, 5.15), (3.3, 5.5), (2, 5.5)]),
    "O": (6.0, [(1.3, 0), (4.7, 0), (6, 1.3), (6, 5.7), (4.7, 7), (1.3, 7), (0, 5.7), (0, 1.3)], [(2.4, 1.6), (3.6, 1.6), (4, 2), (4, 5), (3.6, 5.4), (2.4, 5.4), (2, 5), (2, 2)]),
    "K": (6.1, [(0, 0), (2, 0), (2, 2.3), (2.5, 2.9), (3.75, 0), (6.1, 0), (4.05, 3.75), (6.0, 7), (3.65, 7), (2, 4.4), (2, 7), (0, 7)]),
    "M": (7.2, [(0, 0), (2, 0), (2, 3.9), (3.6, 1.7), (5.2, 3.9), (5.2, 0), (7.2, 0), (7.2, 7), (5.3, 7), (3.6, 4.5), (1.9, 7), (0, 7)]),
}


def nodes(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, m.node_tree.nodes, m.node_tree.links, m.node_tree.nodes["Principled BSDF"]


def glows(name, colour, much):
    m, n, l, p = nodes(name)
    p.inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1)
    p.inputs["Emission Color"].default_value = (*colour, 1)
    p.inputs["Emission Strength"].default_value = much
    return m


def concrete():
    """Panels of one storey each, every one of them a little different, with dark tarred seams."""
    m, n, l, p = nodes("concrete")
    at = n.new("ShaderNodeTexCoord")
    parts = n.new("ShaderNodeSeparateXYZ")
    l.new(at.outputs["Object"], parts.inputs[0])

    def maths(what, a, b=None):
        one = n.new("ShaderNodeMath")
        one.operation = what
        for k, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                one.inputs[k].default_value = v
            else:
                l.new(v, one.inputs[k])
        return one.outputs[0]

    def seam(axis):  # 1 in the seam
        off = maths("ABSOLUTE", maths("SUBTRACT", maths("FRACT", parts.outputs[axis]), 0.5))
        return maths("GREATER_THAN", off, 0.478)
    cells = n.new("ShaderNodeTexWhiteNoise")
    floor = n.new("ShaderNodeVectorMath")
    floor.operation = "FLOOR"
    l.new(at.outputs["Object"], floor.inputs[0])
    l.new(floor.outputs[0], cells.inputs[0])
    stains = n.new("ShaderNodeTexNoise")
    stains.inputs["Scale"].default_value, stains.inputs["Detail"].default_value = 1.6, 9
    l.new(at.outputs["Object"], stains.inputs["Vector"])
    shade = maths("ADD", maths("MULTIPLY", cells.outputs["Value"], 0.16), maths("MULTIPLY", stains.outputs["Fac"], 0.34))
    shade = maths("ADD", shade, 0.20)
    shade = maths("MULTIPLY", shade, maths("SUBTRACT", 1.0, maths("MULTIPLY", maths("MAXIMUM", seam(0), seam(2)), 0.72)))
    grey = n.new("ShaderNodeCombineColor")
    for k, tint in enumerate((1.0, 0.95, 0.87)):
        l.new(maths("MULTIPLY", shade, tint), grey.inputs[k])
    l.new(grey.outputs[0], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.85
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.35, 0.05
    grain = n.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 26
    l.new(at.outputs["Object"], grain.inputs["Vector"])
    l.new(grain.outputs["Fac"], bump.inputs["Height"])
    l.new(bump.outputs[0], p.inputs["Normal"])
    return m


def snow():
    m, n, l, p = nodes("snow")
    p.inputs["Base Color"].default_value = (0.84, 0.87, 0.92, 1)
    p.inputs["Roughness"].default_value = 0.7
    p.inputs["Subsurface Weight"].default_value = 0.25
    p.inputs["Subsurface Radius"].default_value = (0.1, 0.12, 0.16)
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.4, 0.05
    grain = n.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value, grain.inputs["Detail"].default_value = 9, 8
    at = n.new("ShaderNodeTexCoord")
    l.new(at.outputs["Object"], grain.inputs["Vector"])
    l.new(grain.outputs["Fac"], bump.inputs["Height"])
    l.new(bump.outputs[0], p.inputs["Normal"])
    return m


WALL, SNOW = concrete(), snow()
FRAME = kit.paint("frame", (0.62, 0.60, 0.55), 0.6)
DARK = kit.paint("dark", (0.012, 0.016, 0.024), 0.08)
LIT = [glows(f"lit{k}", c, e) for k, (c, e) in enumerate([((1.0, 0.47, 0.13), 1.5), ((1.0, 0.58, 0.22), 2.3), ((1.0, 0.40, 0.10), 0.8), ((1.0, 0.68, 0.36), 1.7), ((0.25, 0.48, 1.0), 1.1), ((0.95, 0.10, 0.75), 1.0)])]


def inside(x, z, lines):
    yes = False
    for line in lines:
        for (ax, az), (bx, bz) in zip(line, line[1:] + line[:1]):
            if (az > z) != (bz > z) and x < ax + (z - az) / (bz - az) * (bx - ax):
                yes = not yes
    return yes


def box(name, x, y, z, w, d, h, paint):
    a = [(x + i * w / 2, y + j * d / 2, z + k * h / 2) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    return kit.thing(name, a, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], paint)


def window(x, z):
    w, h = 0.50, 0.56
    pick = dice.random()
    lit = None if pick < 0.5 else LIT[4] if pick > 0.965 else LIT[5] if pick > 0.945 else dice.choice(LIT[:4])
    box("glass", x, -DEEP / 2 - 0.005, z, w, 0.05, h, lit or DARK)
    f = 0.045
    for args in ((x, z - h / 2, w + f, f * 1.3), (x, z + h / 2, w + f, f), (x - w / 2, z, f, h + f), (x + w / 2, z, f, h + f), (x + w * dice.choice((-0.14, 0.14)), z, f * 0.8, h)):
        box("frame", args[0], -DEEP / 2 - 0.03, args[1], args[2], 0.11, args[3], FRAME)
    # what lies on the sill
    bank((x - w / 2 - 0.03, z - h / 2 + 0.02), (x + w / 2 + 0.03, z - h / 2 + 0.02), 0.07, (-DEEP / 2 - 0.14, -DEEP / 2 - 0.01), 3)


def bank(a, b, thick, deep, steps=None):
    """Snow on an edge from a to b (x, z), from front to back `deep`: round at its rim and never even."""
    far = math.hypot(b[0] - a[0], b[1] - a[1])
    n, m = steps and steps * 4 or max(6, int(far * 9)), 5 if steps else 22
    corners, faces = [], []
    seed = dice.random() * 90
    for i in range(n + 1):
        for j in range(m + 1):
            s, t = i / n, j / m
            x, z, y = a[0] + (b[0] - a[0]) * s, a[1] + (b[1] - a[1]) * s, deep[0] + (deep[1] - deep[0]) * t
            rim = min(1.0, s * far / (thick * 1.3), (1 - s) * far / (thick * 1.3), t * (deep[1] - deep[0]) / (thick * 1.3), (1 - t) * (deep[1] - deep[0]) / (thick * 1.3))
            up = thick * math.sqrt(max(0.0, 1 - (1 - rim) ** 2)) * (0.85 + 0.55 * noise.noise((x * 0.9 + seed, y * 0.9, z)) + 0.22 * noise.noise((x * 3.1, y * 3.1, seed)))
            corners.append((x, y, z + max(up, 0.0) - 0.03 - (0.07 * (1 - rim) if not steps else 0)))
    for i in range(n):
        for j in range(m):
            k = i * (m + 1) + j
            faces.append((k, k + m + 1, k + m + 2, k + 1))
    return kit.thing("bank", corners, faces, SNOW, 0)


def letter(which, x0):
    w, *lines = LETTERS[which]
    curve = bpy.data.curves.new(which, "CURVE")
    curve.dimensions, curve.fill_mode = "2D", "BOTH"
    curve.extrude, curve.bevel_depth, curve.bevel_resolution = DEEP / 2 - 0.05, 0.05, 2
    for line in lines:
        spline = curve.splines.new("POLY")
        spline.points.add(len(line) - 1)
        for point, (x, z) in zip(spline.points, line):
            point.co = (x, z, 0, 1)
        spline.use_cyclic_u = True
    curve.materials.append(WALL)
    body = bpy.data.objects.new(which, curve)
    body.rotation_euler[0] = math.pi / 2
    body.location = (x0, 0, 0)
    bpy.context.collection.objects.link(body)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(body.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mesh.transform(body.matrix_world)
    made = bpy.data.objects.new(which, mesh)
    bpy.context.collection.objects.link(made)
    bpy.data.objects.remove(body)

    for j in range(7):  # a window wherever one fits, a storey apart
        z, row = j + 0.5, []
        x = 0.5
        while x < w:
            if all(inside(x + i * 0.37, z + k * 0.40, lines) for i in (-1, 1) for k in (-1, 0, 1)):
                row.append(x)
                x += 0.96
            else:
                x += 0.08
        for x in row:
            window(x0 + x, z)
    for line in lines:  # snow on all that looks up
        for a, b in zip(line, line[1:] + line[:1]):
            middle, far = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), math.hypot(b[0] - a[0], b[1] - a[1])
            level = abs(b[0] - a[0]) / far
            if level < 0.5 or inside(middle[0], middle[1] + 0.05, lines):
                continue
            a, b = sorted((a, b))
            bank((x0 + a[0] - 0.05, a[1]), (x0 + b[0] + 0.05, b[1]), 0.40 * level ** 2, (-DEEP / 2 - 0.10, DEEP / 2 + 0.05))
    return w


at, starts = 0.0, []
for one in "BOKOM":
    starts.append(at)
    at += letter(one, at) + GAP
LONG = at - GAP


# --- The ground: snow with a cleared road before it, which fades out on all sides ------------------

def ground():
    m, n, l, p = nodes("ground")
    step = 0.11
    xs, ys = int((LONG + 16) / step), int(17 / step)
    corners, faces = [], []
    for i in range(xs + 1):
        for j in range(ys + 1):
            x, y = -8 + i * step, -13 + j * step
            road = min(1.0, max(0.0, (y + 3.6) / 1.1))  # 0 on the road
            road = road * road * (3 - 2 * road)
            z = road * (0.34 + 0.34 * noise.noise((x * 0.35, y * 0.5, 3)) + 0.10 * noise.noise((x * 1.7, y * 1.7, 1)))
            z += 0.55 * math.exp(-((y + 2.9) / 0.55) ** 2) * (0.75 + 0.5 * noise.noise((x * 0.8, 0, 8)))  # what the plough left
            z += (1 - road) * 0.03 * noise.noise((x * 2.2, y * 5, 0))
            corners.append((x, y, z - 0.08))
    for i in range(xs):
        for j in range(ys):
            k = i * (ys + 1) + j
            faces.append((k, k + ys + 1, k + ys + 2, k + 1))
    made = kit.thing("ground", corners, faces, m, 0)
    shade = made.data.color_attributes.new("there", "FLOAT_COLOR", "POINT")
    for k, (x, y, z) in enumerate(corners):
        side = min(1.0, max(0.0, min(x + 3.4, LONG + 3.0 - x) / 3.6))
        near = min(1.0, max(0.0, (y + 10.5) / 5.0))
        back = min(1.0, max(0.0, (3.4 - y) / 2.0))
        much = side * near * back
        much = much * much * (3 - 2 * much)
        road = min(1.0, max(0.0, (y + 3.9) / 0.5))
        track = 0.0  # where the car's wheels went: an arc across the road
        for off in (-0.62, 0.62):
            arc = CAR[1] + 0.0055 * (x - CAR[0]) ** 2 + off * (1 + 0.05 * abs(x - CAR[0]))
            if x < CAR[0]:
                track = max(track, math.exp(-((y - arc) / 0.11) ** 2))
        shade.data[k].color = (much, road, track, 1)
    seen = n.new("ShaderNodeVertexColor")
    seen.layer_name = "there"
    parts = n.new("ShaderNodeSeparateColor")
    l.new(seen.outputs[0], parts.inputs[0])
    l.new(parts.outputs[0], p.inputs["Alpha"])
    mix = n.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    l.new(parts.outputs[1], mix.inputs["Factor"])
    mix.inputs["A"].default_value, mix.inputs["B"].default_value = (0.30, 0.31, 0.33, 1), (0.84, 0.87, 0.92, 1)
    dark = n.new("ShaderNodeMix")
    dark.data_type = "RGBA"
    l.new(parts.outputs[2], dark.inputs["Factor"])
    l.new(mix.outputs["Result"], dark.inputs["A"])
    dark.inputs["B"].default_value = (0.03, 0.03, 0.035, 1)
    l.new(dark.outputs["Result"], p.inputs["Base Color"])
    rough = n.new("ShaderNodeMapRange")
    l.new(parts.outputs[1], rough.inputs[0])
    rough.inputs["To Min"].default_value, rough.inputs["To Max"].default_value = 0.34, 0.75
    l.new(rough.outputs[0], p.inputs["Roughness"])


CAR = (20.0, -6.4)  # where the Öre is
ground()


# --- The car, sideways ---------------------------------------------------------------------------

def car():
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "game/car/models/ore/car.gltf"))
    parts = [one for one in bpy.data.objects if one not in before]
    paints = {m for one in parts if one.type == "MESH" for m in one.data.materials if m}
    print("PARTS", sorted((one.name, one.type) for one in parts))
    print("PAINTS", sorted(m.name for m in paints))
    for m in paints:
        name = m.name.split(".")[0]
        p = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes else None
        if not p:
            continue
        for lamp, colour, much in (("lens_head", (1.0, 0.80, 0.52), 60), ("lens_tail", TAIL, 26), ("lens_brake", TAIL, 40)):
            if name.startswith(lamp):
                p.inputs["Emission Color"].default_value, p.inputs["Emission Strength"].default_value = (*colour, 1), much
    root = bpy.data.objects.new("car", None)
    bpy.context.collection.objects.link(root)
    for one in parts:
        if one.parent is None:
            one.parent = root
    root.scale = (0.95,) * 3  # metres -> storeys, a little too large, as toys are
    root.rotation_euler[2] = math.radians(-90 + 38)  # it goes to the right and looks away from us
    root.location = (*CAR, -0.02)
    bpy.context.view_layer.update()
    wheel = next(one for one in parts if one.name == "wheel")
    for one in parts:  # the file holds one wheel, for the left side, and four places for it
        if one.name.startswith("wheel_"):
            copy = wheel.copy()
            bpy.context.collection.objects.link(copy)
            copy.parent, copy.matrix_parent_inverse = one, Matrix()
            turn = math.pi if one.name.endswith("r") else 0.0
            if one.name[6] == "f":
                turn += math.radians(24)  # steers into the slide
            copy.matrix_basis = Matrix.Rotation(turn, 4, "Z")
    wheel.hide_render = True
    return root


root = car()


def lamp(name, kind, colour, energy, at, size=0.3, to=None, **more):
    data = bpy.data.lights.new(name, kind)
    data.color, data.energy = colour, energy
    if kind == "AREA":
        data.shape, data.size = "DISK", size
    else:
        data.shadow_soft_size = size
    for key, value in more.items():
        setattr(data, key, value)
    one = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(one)
    one.location = at
    if to:
        one.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return one


bpy.context.view_layer.update()
for side in (-0.55, 0.55):  # tail lamps and headlamps: the nose points along +Y
    back = root.matrix_world @ Vector((side, -2.35, 0.75))
    lamp("tail", "POINT", TAIL, 190, back, 0.05)
    front = root.matrix_world @ Vector((side, 2.3, 0.65))
    lamp("head", "SPOT", (1.0, 0.82, 0.58), 420, front, 0.05, root.matrix_world @ Vector((side * 1.5, 12, 0.0)), spot_size=math.radians(50), spot_blend=0.8)


# --- Street lamps ----------------------------------------------------------------------------------

POLE = kit.paint("pole", (0.10, 0.10, 0.10), 0.6)
HEAD = glows("sodium", SODIUM, 90)


def street_lamp(x, y, tall, reach):
    for name, a, b in (("pole", (x, y, 0), (x, y, tall)), ("arm", (x, y, tall), (x, y - reach, tall + 0.25))):
        a, b = Vector(a), Vector(b)
        bpy.ops.mesh.primitive_cylinder_add(radius=0.07 if name == "pole" else 0.05, depth=(b - a).length, location=(a + b) / 2, rotation=(b - a).to_track_quat("Z", "Y").to_euler())
        bpy.context.object.data.materials.append(POLE)
    box("hood", x, y - reach - 0.25, tall + 0.30, 0.26, 0.75, 0.10, POLE)
    box("bulb", x, y - reach - 0.27, tall + 0.225, 0.20, 0.5, 0.06, HEAD)
    lamp("street", "POINT", SODIUM, 1500, (x, y - reach - 0.27, tall + 0.05), 0.12)


for x, tall in ((starts[1] - GAP / 2, 8.3), (starts[2] - GAP / 2, 8.3), (starts[4] - GAP / 2, 8.3)):
    street_lamp(x, -1.55, tall, 1.9)
lamp("fill", "AREA", SODIUM, 260, (16, -30, 9), 12.0, (16, 0, 3))
lamp("led behind", "AREA", LED, 5200, (12, 13, 15), 5.0, (16, 0, 5))
lamp("sky", "AREA", LED, 1700, (16, -6, 24), 16.0, (16, 0, 2))
scene.world = bpy.data.worlds.new("night")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.006, 0.009, 0.018, 1)

# --- The eye: low, and a little from the left, so that the word runs away from us --------------------
eye = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
scene.collection.objects.link(eye)
eye.data.lens, eye.data.sensor_fit = float(os.environ.get("LENS", 44)), "HORIZONTAL"
eye.location = [float(v) for v in os.environ.get("EYE", "-7,-45,4.4").split(",")]
aim = Vector([float(v) for v in os.environ.get("AIM", "15.3,0,2.9").split(",")])
eye.rotation_euler = (aim - eye.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = eye

scene.render.engine = "CYCLES"
kit.graphics_card()
scene.cycles.samples = int(samples)
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 6
scene.cycles.transparent_max_bounces = 12
scene.render.film_transparent = True
scene.render.image_settings.file_format, scene.render.image_settings.color_mode, scene.render.image_settings.color_depth = "PNG", "RGBA", "8"
scene.render.resolution_x, scene.render.resolution_y = int(wide), int(high)
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Punchy"
scene.view_settings.exposure = float(os.environ.get("LIGHT", -0.1))
scene.render.filepath = out
bpy.ops.render.render(write_still=True)


# --- What is bright glows, as it does in frosty air. A glow over nothing needs to be somewhere, so it brings its own alpha ---

import numpy as np  # noqa: E402

picture = bpy.data.images.load(out)
picture.colorspace_settings.name, picture.alpha_mode = "Non-Color", "CHANNEL_PACKED"
w, h = picture.size
came = np.empty(w * h * 4, np.float32)
picture.pixels.foreach_get(came)
came = came.reshape(h, w, 4)
alpha = came[..., 3:]
light = came[..., :3] * alpha
red = np.clip((light[..., :1] - 0.55) / 0.3, 0, 1) * (light[..., 1:2] < 0.38 * light[..., :1])
spots = light * np.maximum(np.clip((light.max(axis=2, keepdims=True) - 0.74) / 0.26, 0, 1), red) * np.array([1.0, 0.70, 0.40])
there = np.fft.rfft2(spots, axes=(0, 1))
fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None, :]
glow = np.zeros_like(spots)
for share, much in ((0.002, 0.4), (0.007, 0.8), (0.022, 1.8)):
    soft = np.exp(-2 * (math.pi * share * w) ** 2 * (fx ** 2 + fy ** 2))
    glow += much * np.fft.irfft2(there * soft[..., None], s=(h, w), axes=(0, 1))
glow = np.clip(glow, 0, 1)
lit = 1 - (1 - light) * (1 - glow)
all_of = np.clip(np.maximum(alpha, glow.max(axis=2, keepdims=True)), 1e-4, 1)
done = np.concatenate([np.clip(lit / all_of, 0, 1), np.where(all_of > 0.006, all_of, 0)], axis=2).astype(np.float32)
rows, columns = np.where(done[..., 3] > 0.03)
done = done[rows.min():rows.max() + 1, columns.min():columns.max() + 1]
h, w = done.shape[:2]
saved = bpy.data.images.new("done", w, h, alpha=True)
saved.colorspace_settings.name, saved.alpha_mode = "Non-Color", "CHANNEL_PACKED"
saved.pixels.foreach_set(done.ravel())
saved.filepath_raw, saved.file_format = out, "PNG"
saved.save()
print("SIZE", w, h)
