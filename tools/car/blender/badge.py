"""Our badge for the grille of a 21011: an upright chrome box, red enamel set back in it, and the barn in relief.

    blender -b --factory-startup -P tools/car/blender/badge.py -- [folder] [quick]

The size is measured on photos of four 21011s: 50 x 82 mm, and nearly 3 cm deep, because the slats of the grille run
into its sides. The barn comes from docs/brand/badge.svg, which tools/car/brand.mjs draws in millimetres.
It stands round x = 0 and z = 0 with its back on y = 0, and looks along -Y, like the lettering and the coin.
"""
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402

MM = 0.001
WIDE, HIGH, DEEP, ROUND = 50.0, 82.0, 28.0, 6.0
FLOOR = 3.4  # how far the enamel lies behind the edge
DRAWING = os.path.join(HERE, "..", "..", "..", "docs", "brand", "badge.svg")


def lines_of(path):
    """The closed lines of an SVG path that knows only M, L, C, H, V and Z."""
    out, here = [], (0.0, 0.0)
    for letter, rest in re.findall(r"([MLCHVZ])([^MLCHVZ]*)", path):
        n = [float(one) for one in re.findall(r"-?\d+\.?\d*", rest)]
        if letter == "M":
            out.append([])
        if letter in "ML":
            for x, y in zip(n[::2], n[1::2]):
                here = (x, y)
                out[-1].append(here)
        elif letter in "HV":
            here = (n[0], here[1]) if letter == "H" else (here[0], n[0])
            out[-1].append(here)
        elif letter == "C":
            a, b, c, d = here, *zip(n[::2], n[1::2])
            for i in range(1, 13):
                t = i / 12
                here = tuple((1 - t) ** 3 * a[k] + 3 * (1 - t) ** 2 * t * b[k] + 3 * (1 - t) * t * t * c[k] + t ** 3 * d[k] for k in (0, 1))
                out[-1].append(here)
    return out


def raised(metal, floor, high):
    """The barn, standing `high` in front of the enamel."""
    with open(DRAWING, encoding="utf-8") as file:
        path = re.search(r'id="raised"[^>]*? d="([^"]+)"', file.read(), re.S)[1]
    made = kit.plate("barn", [[(x - WIDE / 2, HIGH / 2 - y) for x, y in line] for line in lines_of(path)], metal, high, 0.22)
    made.data.transform(kit.Matrix(((1, 0, 0, 0), (0, 0, -1, floor * MM), (0, 1, 0, 0), (0, 0, 0, 1))))
    return made


def ring(inset, y, steps):
    """The outline of the box, drawn in by `inset`."""
    x, z, by = WIDE / 2 - inset, HIGH / 2 - inset, max(ROUND - inset, 1.2)
    out = []
    for cx, cz, start in ((x - by, z - by, 0), (-x + by, z - by, 90), (-x + by, -z + by, 180), (x - by, -z + by, 270)):
        for i in range(steps + 1):
            turn = math.radians(start + 90 * i / steps)
            out.append(((cx + by * math.cos(turn)) * MM, y * MM, (cz + by * math.sin(turn)) * MM))
    return out


def shell(name, rows, paint, steps, front=False, back=False, smooth=30):
    """Skin over a row of outlines, each (inset, y), from the back to the middle of the front."""
    corners, faces, around = [], [], 4 * (steps + 1)
    for inset, y in rows:
        corners += ring(inset, y, steps)
    for r in range(len(rows) - 1):
        a, b = r * around, (r + 1) * around
        faces += [(a + k, a + (k + 1) % around, b + (k + 1) % around, b + k) for k in range(around)]
    if back:
        faces.append(tuple(reversed(range(around))))
    if front:
        faces.append(tuple(range(len(corners) - around, len(corners))))
    made = kit.thing(name, corners, faces, paint, smooth)
    mesh = kit.bmesh.new()
    mesh.from_mesh(made.data)
    kit.bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(made.data)
    mesh.free()
    return made


def enamel():
    """Clear red over metal with fine waves engraved in it, as makers of badges did it then."""
    made = kit.paint("enamel", (0.23, 0.003, 0.006), 0.30, metal=0.35, coat=1.0, dirt=(0.05, 0.004, 0.004), dirt_much=0.35)
    nodes, links = made.node_tree.nodes, made.node_tree.links
    where, waves, bump = nodes.new("ShaderNodeTexCoord"), nodes.new("ShaderNodeTexWave"), nodes.new("ShaderNodeBump")
    waves.wave_type, waves.bands_direction, waves.wave_profile = "BANDS", "Z", "SIN"
    waves.inputs["Scale"].default_value, waves.inputs["Distortion"].default_value = 360.0, 5.0
    waves.inputs["Detail"].default_value, waves.inputs["Detail Scale"].default_value = 0.0, 0.55
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.30, 0.0002
    links.new(where.outputs["Object"], waves.inputs["Vector"])
    links.new(waves.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], nodes["Principled BSDF"].inputs["Normal"])
    return made


def badge(quick=False):
    """The badge as a list of parts: the box, the enamel and the barn."""
    chrome = kit.paint("chrome", (0.80, 0.81, 0.82), 0.07, metal=1.0, dirt=(0.42, 0.41, 0.39), dirt_much=0.25)
    silver = kit.paint("silver", (0.80, 0.79, 0.77), 0.13, metal=1.0, grain=0.10, grain_size=55)
    steps, front, floor = 4 if quick else 14, -DEEP, -DEEP + FLOOR
    line = kit.rounded([(0.0, 0.0), (0.0, front + 2.6), (2.0, front), (3.9, front), (4.9, front + 1.4), (5.1, floor + 0.3)], 1.0, 2 if quick else 6)
    # The box runs on a little behind the enamel, and the enamel a little under the box, so that no gap can show.
    return [
        shell("box", [*line, (5.1, floor + 0.8)], chrome, steps, back=True),
        shell("enamel", [(4.8, floor + 0.6), (4.8, floor)], enamel(), steps, front=True, back=True),
        raised(silver, floor, 1.15),
    ]


def grille(chrome):
    """A few slats, 25 mm apart, only for the picture: they show how large the badge is and what it sits in."""
    dark = kit.paint("dark", (0.004, 0.004, 0.005), 0.8)
    kit.thing("behind", [(-1, 0.03, -1), (1, 0.03, -1), (1, 0.03, 1), (-1, 0.03, 1)], [(0, 1, 2, 3)], dark)
    for n in range(-5, 6):
        z = (n + 0.5) * 0.025
        for left, right in ((-0.4, -0.0245), (0.0245, 0.4)) if abs(z) < 0.041 else ((-0.4, 0.4),):
            slat = [(-0.0035, 0.0), (-0.0035, -0.010), (-0.0015, -0.013), (0.0015, -0.013), (0.0035, -0.010), (0.0035, 0.0)]
            corners = [(x, y, z + up) for x in (left, right) for up, y in slat]
            kit.thing("slat", corners, [(k, (k + 1) % 6, (k + 1) % 6 + 6, k + 6) for k in range(6)], chrome, 20)
    for n in range(-6, 7):
        x = (n + 0.5) * 0.052
        kit.thing("bar", [(x - 0.0012, y, z) for y in (0.0, 0.012) for z in (-0.4, 0.4)] + [(x + 0.0012, y, z) for y in (0.0, 0.012) for z in (-0.4, 0.4)],
            [(0, 1, 5, 4), (0, 2, 3, 1), (4, 5, 7, 6)], chrome, 20)


if __name__ == "__main__":
    folder, quick = kit.arguments("reference/cars/brand", "")
    os.makedirs(folder, exist_ok=True)
    kit.fresh()
    kit.export(os.path.join(folder, "badge.glb"), badge(bool(quick)))
    if quick:
        sys.exit()
    kit.stage(sun=(35, 200), strength=0.12)
    grille(kit.bpy.data.materials["chrome"])
    for one in kit.bpy.data.objects:
        if one.name.split(".")[0] in ("box", "enamel", "barn", "slat", "bar", "behind"):
            one.location.z += 0.85
    kit.shoot(os.path.join(folder, "badge_front.png"), (0, -1.0, 0.85), (0, 0, 0.85), size=(700, 1000), flat=0.125)
    kit.shoot(os.path.join(folder, "badge_side.png"), (-0.42, -0.62, 0.98), (0, -0.012, 0.85), size=(1000, 1000), lens=165)
