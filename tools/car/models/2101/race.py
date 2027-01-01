"""The racing version: the finished car with things taken off, metal bent and stickers put on. See docs/cars/2101/racing.md.

    blender -b --factory-startup -P tools/car/models/2101/race.py -- <car.glb> <race.glb>

`car.glb` is what car.py wrote. Then into_game.py makes the game's files out of race.glb, as from the clean car. The numbers were read off
the photos 47 to 52 with the wheel as the ruler, so they are good to two or three centimetres. The fin with the lamp is ours, and so is what happened to it.
"""
import os
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import damage  # noqa: E402
import kit  # noqa: E402
import race_gear  # noqa: E402
from damage import Crease, Push, Scrape, Sheet, Skin, stick  # noqa: E402

bpy = kit.bpy
OFF = ("bumper_", "plate_front", "moulding_sill_", "mud_flap_f", "mud_flap_screws_f", "coin", "housing_plate", "lamp_plate",
       "housing_tail_r", "lamp_brake_r", "lamp_tail_r", "lamp_turn_rear_r", "reflector_r", "bulb_tail_r", "lamp_reverse_r", "ring_head_r", "seat_", "visor_", "belt_")
GONE = ("lamp_turn_l", "lamp_park_l")  # these by their whole name: the glass of the left corner lamp is broken, its bulbs are left

# --- What hit it ------------------------------------------------------------------------------------------
BLOWS = [
    # The right corner at the back went in as one piece, along and a little inwards, and the metal folded round it.
    Push((0.745, -2.130, 0.570), (0.260, 0.300, 0.205), (-0.42, 0.90, 0.06), 0.130, flat=0.30, folds=0.013, ragged=0.20, seed=1),
    Push((0.700, -2.150, 0.840), (0.160, 0.170, 0.110), (-0.75, 0.60, -0.20), 0.040, flat=0.20, folds=0.010, ragged=0.25, seed=11),  # the fin above it
    Push((0.690, -2.090, 0.380), (0.200, 0.150, 0.110), (-0.30, 0.80, 0.45), 0.040, flat=0.20, folds=0.008, seed=21),
    # The left one was hit often and never hard.
    Push((-0.760, -2.080, 0.430), (0.200, 0.200, 0.170), (0.60, 0.75, 0.20), 0.052, flat=0.20, folds=0.012, ragged=0.24, seed=31),
    Push((-0.790, -1.900, 0.640), (0.120, 0.170, 0.090), (1, 0, 0), 0.017, flat=0.10, folds=0.005, seed=41),
    Push((-0.790, -1.690, 0.585), (0.120, 0.130, 0.070), (1, 0, 0), 0.013, flat=0.10, folds=0.004, seed=51),
    Push((-0.780, -2.060, 0.770), (0.120, 0.110, 0.080), (0.8, 0.5, 0), 0.020, flat=0.10, folds=0.006, seed=61),
    Push((-0.790, -1.500, 0.690), (0.120, 0.120, 0.060), (1, 0, 0), 0.010, flat=0.10, folds=0.002, seed=71),
    Crease([(-0.79, -1.40, 0.395), (-0.79, -1.58, 0.390), (-0.79, -1.80, 0.405)], 0.030, (1, 0, 0.3), 0.014),
    Crease([(-0.79, -1.42, 0.700), (-0.79, -1.76, 0.665), (-0.78, -2.05, 0.690)], 0.022, (1, 0, 0), 0.006),
    # Where the bumper was, somebody else's bumper has been.
    Crease([(-0.45, -2.16, 0.530), (0.05, -2.16, 0.515), (0.40, -2.16, 0.545)], 0.034, (0, 1, 0), 0.013),
    Push((0.060, -2.140, 0.430), (0.240, 0.120, 0.080), (0, 1, 0.3), 0.022, flat=0.15, folds=0.006, seed=81),
    Push((-0.260, -1.900, 0.955), (0.150, 0.130, 0.060), (0, 0, -1), 0.007, flat=0.1, seed=91),
    # The flaps behind the wheels have been bent back by every rut.
    Push((-0.625, -1.480, 0.150), (0.170, 0.130, 0.170), (0.15, -1, 0.25), 0.055, flat=0.1, ragged=0.3, seed=151),
    Push((0.625, -1.480, 0.150), (0.170, 0.130, 0.170), (0.25, -1, 0.15), 0.040, flat=0.1, ragged=0.3, seed=161),
    # In front only the lower edge, one wing and the tip of one fin.
    Push((0.690, 1.600, 0.960), (0.090, 0.130, 0.075), (-0.80, -0.55, -0.20), 0.030, flat=0.10, folds=0.006, ragged=0.25, seed=171),
    Push((0.350, 1.690, 0.400), (0.180, 0.110, 0.080), (0, -1, 0.25), 0.026, flat=0.15, folds=0.006, seed=101),
    Push((-0.500, 1.690, 0.380), (0.140, 0.110, 0.070), (0.2, -1, 0.2), 0.018, flat=0.15, folds=0.004, seed=111),
    Push((0.790, 1.470, 0.690), (0.110, 0.130, 0.080), (-1, 0, 0), 0.014, flat=0.1, folds=0.003, seed=121),
    Push((0.800, -0.620, 0.560), (0.100, 0.170, 0.080), (-1, 0, 0), 0.010, flat=0.1, seed=131),
    Push((-0.800, 0.180, 0.520), (0.100, 0.150, 0.080), (1, 0, 0), 0.011, flat=0.1, seed=141),
]
LEFT, RIGHT, BACK = (-1, 0, 0), (1, 0, 0), (0, -1, 0)
SCRAPES = [
    # Left, from photo 51
    Scrape([(-0.79, -1.44, 0.392), (-0.79, -1.60, 0.386), (-0.79, -1.79, 0.402)], 0.017, 1.0, LEFT, 1),
    Scrape([(-0.79, -1.71, 0.335), (-0.79, -1.83, 0.330)], 0.026, 1.0, LEFT, 2),
    Scrape([(-0.75, -2.10, 0.830), (-0.76, -2.07, 0.700), (-0.77, -2.05, 0.560), (-0.75, -2.07, 0.430), (-0.72, -2.06, 0.340)], 0.026, 1.0, None, 3),
    Scrape([(-0.79, -1.83, 0.445), (-0.79, -1.93, 0.480), (-0.78, -2.02, 0.500)], 0.015, 1.0, LEFT, 4),
    Scrape([(-0.79, -1.87, 0.620), (-0.79, -1.96, 0.645), (-0.78, -2.05, 0.660)], 0.014, 0.95, LEFT, 5),
    Scrape([(-0.79, -1.875, 0.775), (-0.79, -1.915, 0.785)], 0.013, 0.85, LEFT, 6),
    Scrape([(-0.79, -1.33, 0.500), (-0.79, -1.40, 0.455), (-0.79, -1.45, 0.405)], 0.013, 0.95, LEFT, 7),
    Scrape([(-0.79, -1.60, 0.660), (-0.79, -1.67, 0.645)], 0.010, 0.85, LEFT, 8),
    Scrape([(-0.79, -1.62, 0.575), (-0.79, -1.66, 0.560)], 0.010, 0.85, LEFT, 9),
    Scrape([(-0.79, -1.76, 0.560), (-0.79, -1.79, 0.525)], 0.011, 0.90, LEFT, 10),
    Scrape([(-0.77, -1.14, 0.840), (-0.77, -1.20, 0.825)], 0.014, 0.90, None, 11),
    Scrape([(-0.77, -1.13, 0.880), (-0.77, -1.26, 0.885)], 0.006, 0.80, None, 12),
    Scrape([(-0.79, -1.41, 0.700), (-0.79, -1.58, 0.688), (-0.79, -1.76, 0.665)], 0.0035, 0.75, LEFT, 13),
    Scrape([(-0.79, -1.45, 0.780), (-0.79, -1.62, 0.770)], 0.0030, 0.65, LEFT, 14),
    Scrape([(-0.77, -1.90, 0.320), (-0.75, -2.03, 0.345)], 0.020, 1.0, None, 15),
    # Right, from 48, 49 and 52: along the folds
    Scrape([(0.76, -2.06, 0.775), (0.77, -1.98, 0.745), (0.78, -1.90, 0.690)], 0.016, 1.0, None, 21),
    Scrape([(0.72, -2.09, 0.690), (0.71, -2.05, 0.590), (0.70, -2.05, 0.490), (0.70, -2.08, 0.390)], 0.022, 1.0, None, 22),
    Scrape([(0.79, -1.86, 0.625), (0.79, -1.82, 0.600), (0.79, -1.815, 0.545)], 0.013, 1.0, RIGHT, 23),
    Scrape([(0.78, -1.93, 0.375), (0.79, -1.86, 0.385), (0.79, -1.82, 0.450)], 0.014, 1.0, RIGHT, 24),
    Scrape([(0.78, -1.90, 0.470), (0.78, -1.93, 0.455)], 0.007, 0.9, RIGHT, 25),
    Scrape([(0.78, -1.93, 0.585), (0.78, -1.98, 0.575)], 0.006, 0.8, RIGHT, 26),
    # Behind, from 50: rust along where the bumper sat, round the empty lamp, at the lower edge
    Scrape([(-0.40, -2.15, 0.590), (-0.10, -2.16, 0.600), (0.12, -2.16, 0.590), (0.34, -2.15, 0.600)], 0.007, 0.85, BACK, 31),
    Scrape([(-0.52, -2.15, 0.540), (-0.20, -2.16, 0.525), (0.08, -2.16, 0.515), (0.40, -2.15, 0.545)], 0.010, 0.85, BACK, 32),
    Scrape([(0.55, -2.15, 0.812), (0.64, -2.14, 0.800)], 0.024, 1.0, BACK, 33),
    Scrape([(0.39, -2.15, 0.795), (0.46, -2.15, 0.803)], 0.010, 0.9, BACK, 40),
    Scrape([(0.43, -2.15, 0.692), (0.52, -2.15, 0.694), (0.63, -2.13, 0.706)], 0.014, 1.0, BACK, 34),
    Scrape([(0.402, -2.15, 0.770), (0.398, -2.15, 0.730)], 0.009, 0.95, BACK, 35),
    Scrape([(0.525, -2.15, 0.775), (0.535, -2.15, 0.705)], 0.011, 1.0, BACK, 49),
    Scrape([(0.61, -2.14, 0.820), (0.63, -2.13, 0.640), (0.62, -2.12, 0.480)], 0.020, 1.0, None, 36),
    Scrape([(0.28, -2.13, 0.420), (0.42, -2.13, 0.415), (0.56, -2.12, 0.430)], 0.014, 0.95, BACK, 37),
    Scrape([(-0.62, -2.13, 0.500), (-0.60, -2.12, 0.400), (-0.52, -2.11, 0.390)], 0.020, 1.0, None, 38),
    Scrape([(-0.02, -2.15, 0.810), (0.00, -2.15, 0.780)], 0.012, 1.0, BACK, 39),
    # In front and at the doors
    Scrape([(0.25, 1.68, 0.365), (0.44, 1.68, 0.370)], 0.011, 0.9, None, 41),
    Scrape([(-0.58, 1.67, 0.360), (-0.44, 1.68, 0.355)], 0.010, 0.9, None, 42),
    Scrape([(0.69, 1.61, 0.945), (0.71, 1.50, 0.930), (0.72, 1.38, 0.905)], 0.011, 1.0, None, 50),
    Scrape([(-0.69, 1.60, 0.950), (-0.71, 1.46, 0.925)], 0.006, 0.85, None, 51),
    Scrape([(0.80, 1.45, 0.700), (0.79, 1.52, 0.690)], 0.006, 0.8, None, 43),
    Scrape([(0.80, -0.50, 0.545), (0.80, -0.74, 0.560)], 0.0035, 0.7, RIGHT, 44),
    Scrape([(-0.80, 0.09, 0.500), (-0.80, 0.27, 0.520)], 0.0040, 0.7, LEFT, 45),
    Scrape([(0.77, -0.80, 0.330), (0.77, -0.60, 0.325)], 0.012, 0.9, None, 46),
    Scrape([(-0.77, -0.72, 0.330), (-0.77, -0.45, 0.325)], 0.012, 0.9, None, 47),
    Scrape([(-0.77, 0.50, 0.335), (-0.77, 0.62, 0.330)], 0.012, 0.9, None, 48),
]


# --- What is stuck on it ------------------------------------------------------------------------------------
WIDE, HIGH = 2048, 1024
PRINTS = {"nine": (0, 0, 480, 640), "nine_glass": (500, 0, 840, 500), "bokom": (860, 0, 1500, 256), "garages": (860, 290, 1500, 356), "oil": (860, 400, 1500, 624), "tea": (1520, 0, 1840, 320),
          "arrow": (1520, 330, 1800, 610), "tape": (1870, 6, 2030, 54), "tow": (0, 660, 1240, 860), "tyres": (0, 880, 900, 1010), "strap": (1280, 660, 1400, 1010)}
UP = (0, 0, 1)
ON_METAL = [  # which print, its middle, what is right and up for whoever reads it, how wide it is, and by how much it was stuck on askew
    ("nine", (0.80, 0.300, 0.680), (0, 1, 0), UP, 0.265, 1.0), ("nine", (-0.80, 0.300, 0.680), (0, -1, 0), UP, 0.265, -1.5),
    ("bokom", (0.79, -1.250, 0.785), (0, 1, 0), UP, 0.250, 0.8), ("bokom", (-0.79, -1.420, 0.755), (0, -1, 0), UP, 0.250, 2.2),
    ("garages", (0.80, -0.680, 0.715), (0, 1, 0), UP, 0.560, 0), ("garages", (-0.80, -0.680, 0.715), (0, -1, 0), UP, 0.560, 0.6),
    ("tea", (0.79, 0.790, 0.745), (0, 1, 0), UP, 0.150, 6.0), ("tea", (-0.79, 0.790, 0.745), (0, -1, 0), UP, 0.150, -4.0),
    ("tyres", (0.79, 1.230, 0.735), (0, 1, 0), UP, 0.360, 0), ("tyres", (-0.79, 1.230, 0.735), (0, -1, 0), UP, 0.360, 0),
    ("arrow", (0.335, -2.15, 0.625), (1, 0, 0), UP, 0.125, 0), ("tow", (0.0, -1.800, 0.97), (1, 0, 0), (0, 1, 0), 0.98, 0.4),
] + [("tape", (x, 0.425, 1.42), (0.25 * k, 1, 0), (-1, 0.25 * k, 0), 0.075, 0) for x, k in ((-0.46, 0.4), (-0.35, -0.2), (-0.27, 0.5), (-0.05, -0.3), (0.06, 0.1), (0.30, -0.5))]
FRONT, REAR = (0, -0.68, 0.73), (0, 0.68, 0.73)  # up along the glass
ON_GLASS = [("nine_glass", "glass_front", (0.500, 0.620, 1.170), (-1, 0, 0), FRONT, 0.112), ("nine_glass", "glass_rear", (-0.445, -1.270, 1.235), (1, 0, 0), REAR, 0.118),
            ("oil", "glass_side_br", (0.70, -0.535, 1.120), (0, 1, 0), UP, 0.380), ("oil", "glass_side_bl", (-0.70, -0.535, 1.120), (0, -1, 0), UP, 0.380)]
STRIP = ((0, 0.531, 1.3109), 1.225, 0.088, 0.152)  # and how the upper edge of the windscreen bends, measured


def printed(name, svg, folder):
    """A paint out of a drawing. The game gives it dirt and scratches by its name."""
    file = os.path.join(folder, name + ".png")
    subprocess.run(["magick", "-background", "none", os.path.join(HERE, "race", svg), "PNG32:" + file], check=True)
    made = kit.paint(name, (1, 1, 1), 0.45)
    nodes, links = made.node_tree.nodes, made.node_tree.links
    picture = nodes.new("ShaderNodeTexImage")
    picture.image = bpy.data.images.load(file)
    links.new(picture.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    links.new(picture.outputs["Alpha"], nodes["Principled BSDF"].inputs["Alpha"])
    return made


def box(name):
    a, b, c, d = PRINTS[name]
    return (a / WIDE, b / HIGH, c / WIDE, d / HIGH), (d - b) / (c - a)


def stickers(sheets, paint, strip):
    metal, made = Skin([one for one in sheets.values() if any(m.name == "paint_red" for m in one.thing.data.materials)]), []
    for i, (name, middle, right, up, wide, turn) in enumerate(ON_METAL):
        part, tall = box(name)
        made.append(stick(f"sticker_{i}_{name}", metal, middle, right, up, (wide, wide * tall), part, paint, turn=turn))
    for i, (name, pane, middle, right, up, wide) in enumerate(ON_GLASS):  # from inside, or the wipers would have had them long ago
        part, tall = box(name)
        made.append(stick(f"sticker_glass_{i}_{name}", Skin([sheets[pane]]), middle, right, up, (wide, wide * tall), part, paint, off=-0.007))
    middle, wide, high, bow = STRIP
    made.append(stick("sticker_glass_strip", Skin([sheets["glass_front"]]), middle, (-1, 0, 0), FRONT, (wide, high), (0, 0, 1, 1), strip, off=-0.0065, step=0.006, cut=True, bow=bow))
    return made


def hole(middle, wide, high, cut, normal=(0, 1, 0)):
    """The planes of a hole with broken corners through a sheet that looks along `normal`."""
    middle, normal = np.array(middle, float), np.array(normal, float)
    across = np.cross(normal, (0, 0, 1))
    across /= np.linalg.norm(across)
    up = np.cross(across, normal)
    planes = [(middle + s * across * wide / 2, s * across) for s in (1, -1)] + [(middle + s * up * high / 2, s * up) for s in (1, -1)]
    for a in (1, -1):
        for b in (1, -1):
            out = (a * across + b * up) / np.sqrt(2)
            planes.append((middle + a * across * (wide / 2 - cut) + b * up * high / 2, out))
    return planes + [(middle + s * normal * 0.06, s * normal) for s in (1, -1)]


def opened():
    things = {one.name.split(".")[0]: one for one in bpy.context.scene.objects if one.type == "MESH"}
    for name, one in list(things.items()):
        if name.startswith(OFF) or name in GONE:
            bpy.data.objects.remove(things.pop(name))
    return things


def boot(things):
    """The lid stands open in front by a finger, since two rubber straps hold it instead of the lock."""
    turn = kit.Matrix.Translation((0, -2.10, 0.93)) @ kit.Matrix.Rotation(np.radians(1.55), 4, "X") @ kit.Matrix.Translation((0, 2.10, -0.93))
    for name in ("boot", "boot_lock"):
        things[name].matrix_world = turn @ things[name].matrix_world


def main(file, to):
    kit.fresh()
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
    bpy.context.view_layer.update()
    ends = [(one.matrix_world @ kit.Vector(at)).y for one in bpy.context.scene.objects for at in one.bound_box]
    things = opened()
    things["roof"]["middle"] = (min(ends) + max(ends)) / 2
    boot(things)
    bpy.context.view_layer.update()
    outside = [Sheet(one) for one in things.values() if not one.get("inside") and not one.name.startswith("wheel")]
    by = {one.name: one for one in outside}
    # What the lamp on the right was screwed into: two openings for its wires, and a slot up in the fin.
    for x, z, wide, high in ((0.462, 0.742, 0.105, 0.062), (0.588, 0.738, 0.075, 0.055), (0.662, 0.845, 0.020, 0.085)):
        for name in ("panel_rear", "wing_br"):
            by[name].clip(hole((x, -2.140, z), wide, high, 0.006))
    by["grille"].only(~(by["grille"].p[:, :, 0] > 0.405).any(1))  # a piece of it is missing beside the right lamp
    damage.bend(outside, BLOWS, SCRAPES, spare=("housing_tail_l", "lamp_", "bulb_tail_l", "reflector_l", "glass", "aerial"), behind=("floor", "arch_", "lining", "bulkhead", "exhaust"))
    for i, one in enumerate(by["grille"].thing.data.materials):
        if one.name == "chrome":  # grey plastic from another car
            by["grille"].thing.data.materials[i] = kit.paint("grille_grey", (0.27, 0.275, 0.28), 0.55, metal=0.2)
    metal = Skin([by["boot"]]), Skin([by["panel_rear"]])
    pots, behind = race_gear.paints(), (0, 1, 0)
    lid, panel = (lambda x, z, skin=skin: skin.hit((x, -2.5, z), behind)[0][1] for skin in metal)
    gear = [*race_gear.straps(pots), *race_gear.latches(pots, lid, panel)]
    inside = [*race_gear.cage(pots), *race_gear.seats(pots)]
    with tempfile.TemporaryDirectory() as folder:
        stuck = stickers(by, printed("stickers", "stickers.svg", folder), printed("strip", "strip.svg", folder))
        for one in bpy.data.images:
            one.pack()
    for one in inside:
        one["inside"] = True
    for one in outside:
        one.back()
    same = {one.name: one for one in bpy.data.materials}
    for name, one in same.items():  # the cage brought pots of its own
        if name[:-4] in same and name[-4] == ".":
            one.user_remap(same[name[:-4]])
    print("GEAR", len(gear) + len(inside), "STUCK", len(stuck))
    made = [one for one in bpy.context.scene.objects if one.type == "MESH"]
    kit.export(to, made)


if __name__ == "__main__":
    main(*kit.arguments("", ""))
