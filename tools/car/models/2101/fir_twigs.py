"""The picture of four fir twigs that the load on the roof of №9 is made of (fir_roof.py): every needle is modelled once, here, and photographed from above.

    blender -b --factory-startup -P tools/car/models/2101/fir_twigs.py -- game/car/models/fir

Writes twigs.png (colour, and in alpha where there is something) and twigs_bumps.png (which way it faces). Each of the four fields
is 40 cm wide, with the cut end of the twig in the middle of its lower edge. The third holds four single twigs instead. There is air between the
twigs on purpose: seen small, a closed picture has lobes like a leaf.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender")]
import kit  # noqa: E402

bpy = kit.bpy
SIDE, DOTS = 0.40, 2048  # metres across one field, and dots across all of the picture
GREEN, YOUNG, DRY, WOOD = np.array([0.017, 0.048, 0.030]), np.array([0.095, 0.165, 0.075]), np.array([0.19, 0.10, 0.035]), np.array([0.105, 0.060, 0.034])
# how long the stem is, how long its longest side twigs are, how steeply they leave it, how often they fork again
KINDS = [(0.370, 0.170, 50, 0.30), (0.365, 0.140, 42, 0.18), None, (0.330, 0.120, 36, 0.10)]
SINGLE = [(0.36, 0.0), (0.31, 0.1), (0.26, -0.1), (0.34, 0.05)]  # the third field holds four single twigs side by side, 10 cm each


def bent(start, way, long, rng, curl, steps=14):
    """A line of points that leaves `start` in direction `way` (radians, 0 is up the picture) and turns by `curl` on its way."""
    out = [np.array(start, float)]
    for i in range(steps):
        at = way + curl * (i + 0.5) / steps + rng.normal(0, 0.035)
        out.append(out[-1] + np.array([math.sin(at), math.cos(at), rng.normal(0, 0.05) - 0.10]) * long / steps)
    return np.array(out)


def grow(kind, rng):
    if kind is None:
        return [(bent(((k - 1.5) * 0.1, 0, 0), 0.0, long, rng, curl), 0.0018, 0.6) for k, (long, curl) in enumerate(SINGLE)]
    long, widest, lean, forks = kind
    stem = bent((0, 0, 0), 0.0, long, rng, rng.normal(0, 0.16))
    lines = [(stem, 0.0024, 0.25)]
    t, side = 0.10, 1
    while t < 0.95:
        at = stem[min(int(t * 14), 13)] + (stem[min(int(t * 14) + 1, 14)] - stem[min(int(t * 14), 13)]) * (t * 14 % 1)
        for s in (side, -side) if rng.random() < 0.8 else (side,):
            size = widest * min(1.0, 0.55 + t * 2.0) * (1.05 - t) ** 0.75 * rng.uniform(0.72, 1.1)
            way = s * math.radians(lean * rng.uniform(0.85, 1.15))
            twig = bent(at, way, size, rng, -s * 0.35)
            lines.append((twig, 0.0013, 0.55))
            if size > 0.06:
                for u in np.arange(0.30, 0.80, 0.25):
                    for q in (-1, 1):
                        if rng.random() < forks:
                            k = int(u * 14)
                            lines.append((bent(twig[k], way + q * 0.75, size * 0.50 * (1.1 - u), rng, -q * 0.3, 8), 0.0009, 0.8))
        t += 0.118 * rng.uniform(0.85, 1.15)
        side = -side
    return lines


def sticks(a, b, thick_a, thick_b, colour, sides=4):
    """Many thin sticks at once, from `a` to `b`: corners, faces and the colour of each corner."""
    way = b - a
    way = way / np.linalg.norm(way, axis=1, keepdims=True)
    aside = np.cross(way, np.where(abs(way[:, 2:3]) > 0.8, [[1.0, 0, 0]], [[0, 0, 1.0]]))
    aside /= np.linalg.norm(aside, axis=1, keepdims=True)
    up = np.cross(way, aside)
    rings = []
    for end, thick in ((a, thick_a), (b, thick_b)):
        for k in range(sides):
            c, s = math.cos(math.tau * k / sides), math.sin(math.tau * k / sides)
            rings.append(end + (aside * c + up * s * 0.6) * np.reshape(thick, (-1, 1)))
    n = len(a)
    corners = np.stack(rings, 1).reshape(-1, 3)
    first = np.arange(n)[:, None] * sides * 2
    faces = np.concatenate([first + np.array([k, (k + 1) % sides, sides + (k + 1) % sides, sides + k]) for k in range(sides)])
    return corners, faces, np.repeat(colour, sides * 2, 0)


def needles(lines, rng):
    made = []
    for line, thick, young in lines:
        steps = np.diff(line, axis=0)
        long = np.linalg.norm(steps, axis=1).sum()
        made.append(sticks(line[:-1], line[1:], np.linspace(thick, thick * 0.6, len(steps)), np.linspace(thick, thick * 0.5, len(steps)), np.tile(WOOD * rng.uniform(0.7, 1.2), (len(steps), 1)), 6))
        n = int(long * 1250)
        t = rng.random(n) * len(steps)
        k = np.minimum(t.astype(int), len(steps) - 1)
        root = line[k] + steps[k] * (t - k)[:, None]
        way = steps[k] / np.linalg.norm(steps[k], axis=1, keepdims=True)
        aside = np.stack([way[:, 1], -way[:, 0], np.zeros(n)], 1)
        turn = rng.uniform(0, math.tau, n)
        lean = np.radians(rng.normal(56, 9, n)) * (1.0 - 0.45 * (t / len(steps)) ** 3)  # closer to the twig near its tip
        out = aside * np.cos(turn)[:, None] + np.array([0, 0, 1.0]) * (np.sin(turn) * 0.62 + 0.12)[:, None]
        out /= np.linalg.norm(out, axis=1, keepdims=True)
        size = rng.uniform(0.0130, 0.0185, n)
        tip = root + (way * np.cos(lean)[:, None] + out * np.sin(lean)[:, None]) * size[:, None]
        share = np.clip((t / len(steps)) ** 2 * young + rng.normal(0, 0.12, n), 0, 1)[:, None]
        colour = (GREEN * (1 - share) + YOUNG * share) * rng.uniform(0.7, 1.35, n)[:, None]
        colour[rng.random(n) < 0.018] = DRY
        made.append(sticks(root, tip, np.full(n, 0.00080), np.full(n, 0.00028), colour))
    corners, faces, colours, first = [], [], [], 0
    for c, f, paint in made:
        corners.append(c)
        faces += (f + first).tolist()
        colours.append(paint)
        first += len(c)
    return np.concatenate(corners), faces, np.concatenate(colours)


def paint(name, what):
    """`what` is "colour": lit from everywhere, so that it is darker between the needles. Or "way": its direction as a colour."""
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links
    nodes.clear()
    end = nodes.new("ShaderNodeOutputMaterial")
    if what == "colour":
        shine, seen = nodes.new("ShaderNodeBsdfDiffuse"), nodes.new("ShaderNodeVertexColor")
        seen.layer_name = "paint"
        links.new(seen.outputs["Color"], shine.inputs["Color"])
        links.new(shine.outputs[0], end.inputs[0])
        return made
    shine, seen, half = nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeVectorMath")
    half.operation = "MULTIPLY_ADD"
    half.inputs[1].default_value = half.inputs[2].default_value = (0.5, 0.5, 0.5)
    links.new(seen.outputs["Normal"], half.inputs[0])
    links.new(half.outputs[0], shine.inputs["Color"])
    links.new(shine.outputs[0], end.inputs[0])
    return made


def photograph(file, samples, plain):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    kit.graphics_card()
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.filter_width = 1.0
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = DOTS
    scene.view_settings.view_transform = "Raw" if plain else "Standard"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = file
    bpy.ops.render.render(write_still=True)


def spread(file, neutral):
    """Carry the colours on into the empty parts, or the twigs get a dark rim when they are drawn small."""
    picture = bpy.data.images.load(file, check_existing=False)
    picture.colorspace_settings.name = "Non-Color"
    dots = np.array(picture.pixels[:], np.float32).reshape(DOTS, DOTS, 4)
    levels = [dots * np.array([1, 1, 1, 1], np.float32)]
    levels[0][..., :3] *= dots[..., 3:]
    while levels[-1].shape[0] > 1:
        big = levels[-1]
        levels.append((big[0::2, 0::2] + big[1::2, 0::2] + big[0::2, 1::2] + big[1::2, 1::2]) / 4)
    full = levels[-1]
    for small in reversed(levels[:-1]):
        full = full.repeat(2, 0).repeat(2, 1)
        full = small + full * (1 - small[..., 3:])
    share = dots[..., 3:]
    out = np.concatenate([np.where(share > 0.6, dots[..., :3], full[..., :3] / np.maximum(full[..., 3:], 1e-4)), share if not neutral else np.ones_like(share)], 2)
    picture.pixels[:] = out.ravel().tolist()
    picture.file_format = "PNG"
    picture.filepath_raw = file
    picture.save()
    return dots[..., 3].mean()


def main():
    folder = os.path.abspath(kit.arguments("/tmp/fir")[0])
    os.makedirs(folder, exist_ok=True)
    kit.fresh()
    for i, kind in enumerate(KINDS):
        rng = np.random.default_rng(40 + i)
        corners, faces, colours = needles(grow(kind, rng), rng)
        corners += [(i % 2 - 0.5) * SIDE, (i // 2 - 1) * SIDE + 0.008, 0]
        mesh = bpy.data.meshes.new("twig%d" % i)
        mesh.from_pydata(corners.tolist(), [], faces)
        layer = mesh.color_attributes.new("paint", "FLOAT_COLOR", "POINT")
        layer.data.foreach_set("color", np.concatenate([colours, np.ones((len(colours), 1))], 1).ravel())
        bpy.context.collection.objects.link(bpy.data.objects.new(mesh.name, mesh))
        print("twig", i, len(faces), "faces", corners.min(0).round(3), corners.max(0).round(3))
    eye = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    eye.data.type, eye.data.ortho_scale = "ORTHO", SIDE * 2
    eye.location = (0, 0, 2)
    bpy.context.collection.objects.link(eye)
    scene = bpy.context.scene
    scene.camera = eye
    scene.world = bpy.data.worlds.new("even light")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 1.6
    for what, name, samples in (("colour", "twigs.png", 64), ("way", "twigs_bumps.png", 24)):
        skin = paint(what, what)
        for one in bpy.data.objects:
            if one.type == "MESH":
                one.data.materials.clear()
                one.data.materials.append(skin)
        file = os.path.join(folder, name)
        photograph(file, samples, what == "way")
        print("PICTURE", file, "%d %% covered" % round(100 * spread(file, what == "way")))


main()
