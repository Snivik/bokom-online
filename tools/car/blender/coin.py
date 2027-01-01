"""Strikes our own one öre coin from the map of heights that tools/car/brand.mjs draws.

    rsvg-convert -w 1024 docs/brand/ore.svg -o <heights.png>
    blender -b --factory-startup -P tools/car/blender/coin.py -- <heights.png> [folder]

As large as the real one was, 16 mm, and of bronze. Forty winters on a boot lid have rounded what stands out and
left dark dirt in the corners. It lies with its back on y = 0 and looks along -Y, like the lettering.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

RADIUS, THICK, RELIEF = 0.008, 0.00124, 0.00022


def coin(heights, name="coin", rings=70, steps=200):
    """A disc whose face follows the picture. More `rings` and `steps` are for a picture from very near."""
    picture = kit.bpy.data.images.load(os.path.abspath(heights))
    picture.colorspace_settings.name = "Non-Color"
    wide, tall = picture.size
    dots = list(picture.pixels[:])

    def height(x, z):  # the picture softened, as metal flows
        total = 0.0
        for dx, dz, much in ((0, 0, 4), (3, 0, 2), (-3, 0, 2), (0, 3, 2), (0, -3, 2), (5, 5, 1), (-5, 5, 1), (5, -5, 1), (-5, -5, 1)):
            i = min(wide - 1, max(0, int((x / RADIUS * 0.5 + 0.5) * wide + dx)))
            j = min(tall - 1, max(0, int((z / RADIUS * 0.5 + 0.5) * tall + dz)))
            total += dots[(j * wide + i) * 4] * much
        return total / 16

    corners, faces, tone, rows = [(0.0, -THICK - height(0, 0) * RELIEF, 0.0)], [], [height(0, 0)], []
    for ring in range(1, rings + 1):
        radius = RADIUS * 0.992 * ring / rings
        rows.append(range(len(corners), len(corners) + steps))
        for k in range(steps):
            x, z = radius * math.sin(math.tau * k / steps), radius * math.cos(math.tau * k / steps)
            high = height(x, z)
            worn = min(high, 0.80 + 0.04 * math.sin(x * 900 + 1) * math.cos(z * 700))
            corners.append((x, -THICK - worn * RELIEF, z))
            tone.append(high)
    for radius, y in ((RADIUS, -THICK - 0.5 * RELIEF), (RADIUS, 0.0)):
        rows.append(range(len(corners), len(corners) + steps))
        for k in range(steps):
            corners.append((radius * math.sin(math.tau * k / steps), y, radius * math.cos(math.tau * k / steps)))
            tone.append(0.8)
    faces += [(0, rows[0][k], rows[0][(k + 1) % steps]) for k in range(steps)]
    for a, b in zip(rows, rows[1:]):
        faces += [(a[k], b[k], b[(k + 1) % steps], a[(k + 1) % steps]) for k in range(steps)]
    made = kit.thing(name, corners, faces, None, 50)
    layer = made.data.color_attributes.new("worn", "FLOAT_COLOR", "POINT")
    for i, one in enumerate(tone):
        layer.data[i].color = (one, one, one, 1)

    bronze = kit.paint("bronze", (0.50, 0.24, 0.105), 0.34, metal=1.0, grain=0.04, grain_size=2600)
    nodes, links = bronze.node_tree.nodes, bronze.node_tree.links
    main, mask, ramp = nodes["Principled BSDF"], nodes.new("ShaderNodeVertexColor"), nodes.new("ShaderNodeValToRGB")
    mask.layer_name = "worn"
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[0].color = 0.26, (0.085, 0.045, 0.026, 1)
    ramp.color_ramp.elements[1].position, ramp.color_ramp.elements[1].color = 0.72, (0.62, 0.33, 0.16, 1)
    links.new(mask.outputs["Color"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], main.inputs["Base Color"])
    made.data.materials.append(bronze)
    return made


if __name__ == "__main__":
    heights, folder = kit.arguments("", "reference/cars/brand")
    os.makedirs(folder, exist_ok=True)
    kit.fresh()
    light = coin(heights)
    kit.export(os.path.join(folder, "ore.glb"), [light])
    kit.bpy.data.objects.remove(light)
    made = coin(heights, "fine", 230, 720)
    kit.stage(sun=(35, 200), strength=0.12)
    made.location = (0, 0, 0.85)
    red = kit.paint("red", (0.20, 0.006, 0.006), 0.30, coat=1.0)
    kit.thing("sheet", [(-1.5, 0, 0), (1.5, 0, 0), (1.5, 0, 1.5), (-1.5, 0, 1.5)], [(0, 1, 2, 3)], red)
    kit.shoot(os.path.join(folder, "ore.png"), (0.10, -0.25, 0.89), (0, 0, 0.85), size=(900, 900), lens=420)
