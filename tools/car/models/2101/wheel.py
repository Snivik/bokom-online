"""The wheel of the 2101 and 21011: 13 inch pressed steel. The owner's car has it bare, on rally tyres.

    blender -b --factory-startup -P tools/car/models/2101/wheel.py -- [folder] [quick]

quick leaves the renders out. wheel(stock=True) is the wheel as it left the works, with a chrome cap and an ordinary tyre.

Read off photo p196, which is taken from the side. Its ruler is the wheelbase: 686.5 dots are 2424 mm.
That gives a rim of 365 mm (what a 13 inch rim has), an ordinary tyre of 566 mm, a cap of 231 mm, and eight slots
of 43 × 14 mm on a circle of 271 mm. How deep the dish is and how far the cap stands out
was seen on p022 and p004. What the cap hides is on p353: the bowl, the grease cap, four bolts on a circle of 98 mm,
small holes between them, and three dents in the ring that held the cap. Guessed: everything on the inner side.
The wheel turns round X and its outside looks along +X.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "blender"))
import kit  # noqa: E402
import tyres  # noqa: E402

SLOTS, TICKS, DENTS = 8, 32, 3


def rim(steel):
    # Outside lip, down into the dish, and on the far side the inner lip: one sheet, 3 mm thick.
    barrel = kit.rounded([(0.1690, 0.0535), (0.1770, 0.0565), (0.1822, 0.0620), (0.1826, 0.0672), (0.1788, 0.0690), (0.1758, 0.0640), (0.1728, 0.0575), (0.1690, 0.0545), (0.1655, 0.0470), (0.1640, 0.0400), (0.1560, 0.0340), (0.1530, 0.0220), (0.1530, 0.0000), (0.1550, -0.0250), (0.1650, -0.0400), (0.1680, -0.0560), (0.1790, -0.0610), (0.1840, -0.0660), (0.1810, -0.0690)], 0.0022, 2)
    parts = [kit.turned("barrel", barrel, steel, 160)]
    kit.change(parts[0], "SOLIDIFY", thickness=0.0024, offset=-1)
    kit.settle(parts[0])
    # The disc: a rounded ring that carries the slots, falling away to the hub under the cap.
    line = kit.rounded([(0.0300, 0.0075), (0.0670, 0.0075), (0.0840, 0.0150), (0.1040, 0.0300), (0.1210, 0.0335), (0.1370, 0.0295), (0.1490, 0.0190), (0.1535, 0.0080)], 0.009, 4)
    line.reverse()
    whole = kit.turned("whole", line, steel, 256)
    disc = kit.turned("disc", line, steel, 256)
    for one in (whole, disc):
        for v in one.data.vertices:
            r, turn = math.hypot(v.co.y, v.co.z), math.atan2(v.co.y, v.co.z)
            off = min(abs((turn - math.tau * k / DENTS + math.pi) % math.tau - math.pi) for k in range(DENTS))
            v.co.x -= 0.0065 * math.exp(-(off / 0.15) ** 2 - ((r - 0.1205) / 0.0085) ** 2)
    kit.change(disc, "SOLIDIFY", thickness=0.0035, offset=-1)
    kit.settle(disc)
    corners, faces = [], []
    for i in range(SLOTS):
        middle, first, ring = math.tau * (i + 0.5) / SLOTS, len(corners), 28
        for x in (-0.03, 0.06):
            for k in range(ring):
                a = math.tau * (k + 0.5) / ring
                along, up = 0.0145 * math.copysign(1, math.cos(a)) + 0.0066 * math.cos(a), 0.0066 * math.sin(a)
                r, turn = 0.1355 + up, middle + along / 0.1355
                corners.append((x, r * math.sin(turn), r * math.cos(turn)))
        faces += [(first + k, first + (k + 1) % ring, first + ring + (k + 1) % ring, first + ring + k) for k in range(ring)]
        faces += [tuple(first + k for k in reversed(range(ring))), tuple(first + ring + k for k in range(ring))]
    for i in range(4):  # the small holes between the bolts
        turn, first, ring = math.tau * (i + 0.5) / 4, len(corners), 20
        for x in (-0.03, 0.06):
            for k in range(ring):
                a = math.tau * k / ring
                corners.append((x, 0.0455 * math.sin(turn) + 0.0046 * math.cos(a), 0.0455 * math.cos(turn) + 0.0046 * math.sin(a)))
        faces += [(first + k, first + (k + 1) % ring, first + ring + (k + 1) % ring, first + ring + k) for k in range(ring)]
        faces += [tuple(first + k for k in reversed(range(ring))), tuple(first + ring + k for k in range(ring))]
    tool = kit.thing("slots", corners, faces)
    tyres.fix_outside(tool)
    kit.cut(disc, tool)
    kit.change(disc, "BEVEL", width=0.0008, segments=3, limit_method="ANGLE", angle_limit=math.radians(50))
    kit.settle(disc)
    disc.data.shade_smooth()
    disc.data.set_sharp_from_angle(angle=math.radians(50))
    kit.light_from(disc, whole)
    kit.bpy.data.objects.remove(whole)
    return [*parts, disc]


def cap(chrome):
    line = kit.rounded([(0.1130, 0.0285), (0.1155, 0.0330), (0.1155, 0.0420), (0.1134, 0.0466), (0.1092, 0.0472), (0.1074, 0.0482), (0.0970, 0.0530), (0.0800, 0.0588), (0.0560, 0.0628), (0.0352, 0.0648), (0.0340, 0.0662), (0.0318, 0.0662), (0.0306, 0.0650), (0.0150, 0.0660), (0.0, 0.0663)], 0.0016, 5)
    parts = [kit.turned("cap", line, chrome, 192, smooth=0)]
    # Fine ridges round the edge, pressed into the sheet.
    corners, faces = [], []
    for i in range(TICKS):
        turn, first = math.tau * (i + 0.5) / TICKS, len(corners)
        for r, x in ((0.1050, 0.0491), (0.1015, 0.0508), (0.0970, 0.0530), (0.0935, 0.0541)):
            end = r in (0.1050, 0.0935)
            for side, lift in ((-0.0009, -0.0006), (0.0, -0.0004 if end else 0.0007), (0.0009, -0.0006)):
                t = turn + side / r
                corners.append((x + lift, r * math.sin(t), r * math.cos(t)))
        faces += [(first + n * 3 + k, first + n * 3 + k + 1, first + n * 3 + k + 4, first + n * 3 + k + 3) for n in range(3) for k in range(2)]
    parts.append(kit.thing("ticks", corners, faces, chrome, 0))
    return parts


def hub(iron):
    """What shows when the cap is left at home: the grease cap over the bearing, and four bolts."""
    parts = [kit.turned("grease_cap", kit.rounded([(0.0285, 0.0020), (0.0285, 0.0240), (0.0262, 0.0330), (0.0215, 0.0400), (0.0120, 0.0432), (0.0, 0.0438)], 0.003, 4), iron, 64)]
    for i in range(4):
        turn = math.tau * i / 4
        seat = kit.turned("seat", kit.rounded([(0.0128, 0.0060), (0.0128, 0.0095), (0.0108, 0.0122), (0.0, 0.0122)], 0.0008, 2), iron, 32)
        head = kit.turned("bolt", [(0.0098, 0.0110), (0.0098, 0.0192), (0.0086, 0.0202), (0.0, 0.0202)], iron, 6, smooth=20)
        for one, spin in ((seat, 0.0), (head, 0.4 + i * 1.7)):  # nobody tightens them all to the same place
            one.data.transform(kit.Matrix.Translation((0, 0.049 * math.sin(turn), 0.049 * math.cos(turn))) @ kit.Matrix.Rotation(spin, 4, "X"))
            parts.append(one)
    return parts


def rest(iron, rubber, steel):
    shield = kit.turned("shield", kit.rounded([(0.0700, -0.0040), (0.1300, -0.0080), (0.1500, -0.0140), (0.1545, -0.0150)][::-1], 0.004), iron, 96)
    drum = kit.turned("drum", kit.rounded([(0.0, 0.0010), (0.0700, 0.0010), (0.0900, -0.0020), (0.1220, -0.0030), (0.1280, -0.0080), (0.1280, -0.0450), (0.0, -0.0450)][::-1], 0.003), iron, 96)
    # The valve leans out of the dish at the bottom.
    valve = kit.turned("valve", kit.rounded([(0.0, 0.0360), (0.0036, 0.0358), (0.0038, 0.0270), (0.0032, 0.0262), (0.0048, 0.0240), (0.0060, 0.0080), (0.0078, 0.0040), (0.0078, -0.0040), (0.0, -0.0040)][::-1], 0.0006), rubber, 24)
    valve.rotation_euler = (0, math.radians(-14), 0)
    valve.location = (0.0330, 0.0, -0.1560)
    kit.bpy.context.view_layer.update()
    valve.data.transform(valve.matrix_world)
    valve.matrix_world.identity()
    return [shield, drum, valve]


def wheel(name="wheel", stock=False):
    rubber = kit.paint("tyre", (0.018, 0.018, 0.019), 0.72, dirt=(0.075, 0.070, 0.062), dirt_much=0.55, grain=0.25)
    steel = kit.paint("wheel_steel", (0.40, 0.42, 0.43), 0.34, metal=0.55, coat=0.3, dirt=(0.20, 0.18, 0.155), dirt_much=0.30)
    iron = kit.paint("rust_iron", (0.035, 0.030, 0.027), 0.85, dirt=(0.075, 0.048, 0.033), dirt_much=0.6)
    if stock:
        outside = [*tyres.winter(rubber), *cap(kit.paint("chrome", (0.80, 0.81, 0.82), 0.045, metal=1.0))]
    else:
        outside = [*tyres.rally(rubber), *hub(iron)]
    return kit.join(name, [*outside, *rim(steel), *rest(iron, rubber, steel)])


if __name__ == "__main__":
    folder, how = kit.arguments("reference/cars/2101/renders", "all")
    kit.fresh()
    made = wheel()
    kit.export(os.path.join(folder, "wheel.glb"), [made])
    if how == "quick":
        sys.exit()
    kit.stage(sun=(38, 135))
    made.location.z = high = tyres.RALLY
    kit.shoot(os.path.join(folder, "wheel_side.png"), (8, 0, high), (0, 0, high), flat=0.62)
    kit.shoot(os.path.join(folder, "wheel_corner.png"), (1.75, -1.25, 0.60), (0, 0, high - 0.01), lens=125)
    kit.shoot(os.path.join(folder, "wheel_tread.png"), (0.95, -1.95, 0.55), (0, 0, high), size=(760, 1200), lens=150)
    kit.shoot(os.path.join(folder, "tread.png"), (0.0083, -3, high), (0.0083, 0, high), size=(836, 1010), flat=0.177)  # as in the magazine
