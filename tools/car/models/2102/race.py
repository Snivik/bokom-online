"""Number 2: the estate made ready for long winter races. Light blue, with a cage that runs on into the load space.

    blender -b --factory-startup -P tools/car/models/2102/race.py -- <car.glb> <race.glb>

`car.glb` is what car.py wrote, and into_game.py makes the game's files out of race.glb. See docs/cars/2102/versions.md. Dents, stickers
and gear come from the saloon's race.py: what stands here is where this car has them. Nothing of it is anybody's real car.

The right corner in front always looks like that (the owner's wish): the wing, the lamp and all round it went in as one, the glass is
cracked and the lamp is dead. Its glass is called `lens_dead`, and `"dead": {"head": 1.0}` in CarKit.KINDS takes the light away.
"""
import importlib.util
import os
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from glass import CAR  # noqa: E402  with estate and body, before everything of ../2101

there = importlib.util.spec_from_file_location("saloon_race", os.path.join(HERE, "..", "2101", "race.py"))
race = importlib.util.module_from_spec(there)
there.loader.exec_module(race)
import race_gear as gear  # noqa: E402
from damage import Crease, Push, Scrape, Sheet, Skin, bend  # noqa: E402
from race import kit  # noqa: E402,F401  the one of ../2101
from shapes import block, curve, group, lathe, sweep  # noqa: E402

bpy = kit.bpy
BLUE = (0.155, 0.420, 0.620)
OFF = ("bumper_front", "plate_front", "moulding_sill_", "seat_", "visor_", "belt_", "rack", "sledge", "load_junk", "gate_lettering")
FLOOR = 0.566  # of the boards, see loading.py
BEHIND = -1.690  # y of the second hoop: behind the wheel arches

# The corner that somebody's gatepost met. All of these go with the metal; other lamps and glasses are left alone.
CORNER = ("housing_turn_r", "lamp_turn_r", "screws_turn_r", "bulb_turn_r", "housing_side_r", "lamp_side_r", "housing_head_r", "lamp_head_r", "bulb_head_r", "reflector_head_r", "ring_head_r", "crack_head_r")
BLOWS = [
    Push((0.715, 1.705, 0.660), (0.340, 0.300, 0.300), (-0.36, -0.93, 0.06), 0.105, flat=0.20, folds=0.006, ragged=0.08, seed=211),
    Push((0.700, 1.560, 0.860), (0.190, 0.260, 0.120), (-0.45, -0.35, -0.80), 0.034, flat=0.10, folds=0.006, ragged=0.08, seed=212),  # its upper edge, folded down
    Push((0.800, 1.470, 0.800), (0.110, 0.150, 0.090), (-1, -0.1, 0), 0.024, flat=0.10, folds=0.008, seed=213),
    Crease([(0.80, 1.52, 0.640), (0.80, 1.20, 0.668), (0.79, 0.80, 0.655)], 0.030, (-1, 0, 0), 0.012),
    Crease([(0.80, 0.52, 0.560), (0.80, 0.10, 0.575), (0.80, -0.36, 0.560)], 0.026, (-1, 0, 0), 0.007),
    Push((-0.740, -1.990, 0.560), (0.150, 0.170, 0.120), (0.70, 0.60, 0.10), 0.030, flat=0.20, folds=0.008, ragged=0.24, seed=201),
    Push((0.790, -1.780, 0.540), (0.110, 0.160, 0.080), (-1, 0, 0), 0.014, flat=0.10, folds=0.004, seed=202),
    Push((-0.790, -0.650, 0.530), (0.100, 0.190, 0.080), (1, 0, 0), 0.012, flat=0.10, folds=0.003, seed=203),
    Push((0.300, 1.690, 0.400), (0.180, 0.110, 0.080), (0, -1, 0.25), 0.022, flat=0.15, folds=0.006, seed=204),
    Push((-0.790, 1.450, 0.690), (0.110, 0.130, 0.080), (1, 0, 0), 0.012, flat=0.10, folds=0.003, seed=205),
    Crease([(0.79, -1.55, 0.680), (0.79, -1.75, 0.660), (0.78, -1.95, 0.670)], 0.022, (-1, 0, 0), 0.005),
]
RIGHT, LEFT, UP = (1, 0, 0), (-1, 0, 0), (0, 0, 1)
AXLES, HUB, ARCH = (1.212, -1.212), 0.309, 0.338


def arch(side, axle, a, b, wide, seed):
    """Rust along the edge over a wheel, from angle to angle: 0 is ahead of it, 90 above."""
    return Scrape([(side * 0.79, axle + np.cos(t) * ARCH, HUB + np.sin(t) * ARCH) for t in np.radians(np.linspace(a, b, 8))], wide, 1.0, None, seed)


SCRAPES = [
    # The bashed corner: along its folds, on its upper edge, down in front
    Scrape([(0.76, 1.66, 0.820), (0.77, 1.62, 0.700), (0.76, 1.63, 0.560), (0.73, 1.64, 0.430)], 0.026, 1.0, None, 211),
    Scrape([(0.70, 1.66, 0.830), (0.73, 1.56, 0.855), (0.75, 1.40, 0.875)], 0.016, 1.0, None, 212),
    Scrape([(0.79, 1.53, 0.780), (0.79, 1.44, 0.800), (0.79, 1.36, 0.790)], 0.018, 1.0, RIGHT, 213),
    Scrape([(0.52, 1.70, 0.540), (0.62, 1.69, 0.525), (0.70, 1.66, 0.500)], 0.016, 1.0, None, 214),
    Scrape([(0.60, 1.68, 0.790), (0.54, 1.66, 0.820)], 0.012, 0.9, None, 215),
    # Doors and wings that have rubbed along others: long thin ones, beside each other
    Scrape([(0.80, 1.52, 0.642), (0.80, 1.20, 0.668), (0.79, 0.78, 0.655)], 0.0075, 1.0, RIGHT, 221),
    Scrape([(0.80, 1.49, 0.600), (0.80, 1.34, 0.612)], 0.0055, 0.9, RIGHT, 222),
    Scrape([(0.80, 0.60, 0.560), (0.80, 0.10, 0.577), (0.80, -0.42, 0.560)], 0.0065, 1.0, RIGHT, 223),
    Scrape([(0.80, 0.52, 0.535), (0.80, 0.14, 0.545)], 0.0035, 0.85, RIGHT, 224),
    Scrape([(0.80, 0.36, 0.515), (0.80, -0.30, 0.520)], 0.0030, 0.75, RIGHT, 225),
    Scrape([(0.80, -0.50, 0.590), (0.79, -0.86, 0.610)], 0.0040, 0.8, RIGHT, 226),
    Scrape([(-0.80, 0.55, 0.530), (-0.80, 0.05, 0.515), (-0.80, -0.70, 0.535)], 0.0045, 0.85, LEFT, 227),
    Scrape([(-0.80, 0.20, 0.495), (-0.80, -0.40, 0.500)], 0.0030, 0.75, LEFT, 228),
    Scrape([(-0.79, 1.40, 0.650), (-0.79, 1.02, 0.665)], 0.0040, 0.8, LEFT, 229),
    # Where salt water stands: round the wheels, along the sills, at the lower edges of doors and nose
    arch(1, AXLES[0], -5, 78, 0.022, 231), arch(1, AXLES[0], 96, 172, 0.013, 232), arch(1, AXLES[1], 8, 70, 0.016, 233), arch(1, AXLES[1], 82, 180, 0.021, 234),
    arch(-1, AXLES[0], 12, 88, 0.013, 235), arch(-1, AXLES[0], 110, 178, 0.019, 236), arch(-1, AXLES[1], 0, 64, 0.020, 237), arch(-1, AXLES[1], 90, 150, 0.014, 238),
    Scrape([(0.77, 0.70, 0.335), (0.77, 0.30, 0.325), (0.77, 0.02, 0.330)], 0.016, 1.0, None, 241),
    Scrape([(-0.77, 0.66, 0.330), (-0.77, 0.38, 0.335)], 0.020, 1.0, None, 242),
    Scrape([(0.79, 0.40, 0.392), (0.79, 0.06, 0.388)], 0.009, 0.9, RIGHT, 243), Scrape([(-0.79, -0.30, 0.390), (-0.79, -0.62, 0.394)], 0.010, 0.95, LEFT, 244),
    Scrape([(-0.55, 1.68, 0.350), (-0.20, 1.69, 0.345)], 0.012, 0.95, None, 245),
    Scrape([(-0.77, -1.90, 0.600), (-0.75, -1.98, 0.560), (-0.73, -2.00, 0.480)], 0.016, 1.0, None, 201),
    Scrape([(0.79, -1.58, 0.682), (0.79, -1.76, 0.662), (0.78, -1.93, 0.672)], 0.004, 0.8, RIGHT, 202),
    Scrape([(0.79, -1.72, 0.520), (0.79, -1.84, 0.535)], 0.008, 0.9, RIGHT, 203),
    Scrape([(-0.80, -0.52, 0.515), (-0.80, -0.78, 0.530)], 0.004, 0.7, LEFT, 204),
    Scrape([(0.20, 1.68, 0.365), (0.40, 1.68, 0.370)], 0.011, 0.9, None, 205),
    Scrape([(0.77, -0.80, 0.330), (0.77, -0.45, 0.325)], 0.012, 0.9, None, 207),
    Scrape([(-0.77, -0.72, 0.330), (-0.77, 0.10, 0.325)], 0.012, 0.9, None, 208),
]
race.ON_METAL = [
    ("nine", (0.80, 0.300, 0.680), (0, 1, 0), UP, 0.265, -1.2), ("nine", (-0.80, 0.300, 0.680), (0, -1, 0), UP, 0.265, 0.8),
    ("garages", (0.80, -0.680, 0.715), (0, 1, 0), UP, 0.560, 0.4), ("garages", (-0.80, -0.680, 0.715), (0, -1, 0), UP, 0.560, 0),
    ("bokom", (0.79, -1.330, 0.790), (0, 1, 0), UP, 0.210, -1.5), ("bokom", (-0.79, -1.330, 0.800), (0, -1, 0), UP, 0.250, 1.0),
    ("tea", (0.79, 0.790, 0.745), (0, 1, 0), UP, 0.150, -5.0), ("tea", (-0.79, 0.790, 0.745), (0, -1, 0), UP, 0.150, 7.0),
    ("tyres", (0.79, 1.230, 0.735), (0, 1, 0), UP, 0.360, 0), ("tyres", (-0.79, 1.230, 0.735), (0, -1, 0), UP, 0.360, 0),
    ("nine", (0.0, -0.650, 1.45), (1, 0, 0), (0, 1, 0), 0.400, 0.6), ("tow", (0.0, -1.420, 1.43), (1, 0, 0), (0, 1, 0), 0.900, -0.5),
]
race.ON_GLASS = [("nine_glass", "glass_front", (0.500, 0.620, 1.170), (-1, 0, 0), race.FRONT, 0.112),
                 ("oil", "glass_quarter_r", (0.68, -1.480, 1.125), (0, 1, 0), UP, 0.420), ("oil", "glass_quarter_l", (-0.68, -1.480, 1.125), (0, -1, 0), UP, 0.420)]


def cage(pots):
    """The saloon's, and a second hoop behind the wheel arches, with everything that joins the two."""
    paint, made = pots["cage"], gear.cage(pots, rear=False)
    wall = lambda y, z: float(CAR.cabin(y, z)) - 0.062
    top, high, front = 1.318, 1.383, -0.425
    low, mid, head = 0.600, wall(BEHIND, 0.980), wall(BEHIND, 1.30) - 0.010
    made.append(gear.tube([(-low, BEHIND, FLOOR + 0.004), (-mid, BEHIND, 0.955), (-head, BEHIND, top), (head, BEHIND, top), (mid, BEHIND, 0.955), (low, BEHIND, FLOOR + 0.004)], paint))
    for s in (-1, 1):
        made.append(gear.tube([(s * 0.512, front, high - 0.006), (s * (head - 0.030), BEHIND, top - 0.004)], paint))
        made.append(gear.tube([(s * 0.520, front, high - 0.030), (s * (wall(BEHIND, 0.80) - 0.012), BEHIND, 0.800)], paint))
        made.append(gear.foot((s * low, BEHIND, FLOOR + 0.002), paint))
    made.append(gear.tube([(-0.500, front - 0.02, high - 0.040), (0.470, BEHIND + 0.02, top - 0.038)], paint))
    made.append(gear.tube([(-mid + 0.01, BEHIND + 0.001, 0.985), (head - 0.03, BEHIND + 0.001, top - 0.03)], paint))  # over the spare wheels
    return group("cage", made)


def load(pots, wheel):
    """Two spare wheels on top of each other and tied down, a box of tools and a fire extinguisher."""
    made, at = [], np.array([0.0, -1.590])
    corners = np.array([v.co[:] for v in wheel.data.vertices])
    half, r = np.abs(corners[:, 0]).max(), np.abs(corners[:, 1]).max()
    for k, (dx, dy, turn) in enumerate(((0.0, 0.0, 0.3), (0.018, -0.012, 1.4))):
        one = wheel.copy()
        one.data = wheel.data.copy()
        bpy.context.collection.objects.link(one)
        one.name = f"spare_{k + 1}"
        c, s = np.cos(turn), np.sin(turn)
        flat = np.c_[corners[:, 1] * c - corners[:, 2] * s + at[0] + dx, corners[:, 1] * s + corners[:, 2] * c + at[1] + dy, corners[:, 0] + FLOOR + 0.006 + half + k * 2 * half]
        one.data.vertices.foreach_set("co", flat.ravel())
        one.data.update()
        one.matrix_world = kit.Matrix.Identity(4)
        kit.change(one, "DECIMATE", ratio=0.35)
        kit.settle(one)
        made.append(one)
    over = FLOOR + 0.012 + 4 * half
    for x in (-0.10, 0.12):
        line = curve([(x, at[1] + r + 0.055, FLOOR + 0.004), (x, at[1] + r + 0.012, over - 0.05), (x, at[1] + r - 0.05, over), (x, at[1] - r + 0.05, over), (x, at[1] - r - 0.012, over - 0.05), (x, at[1] - r - 0.055, FLOOR + 0.004)], 0.03)
        made.append(sweep("strap", line, gear.band(0.045, 0.003), pots["belt"], up=(1, 0, 0)))
    box = [block("box", (0.190, 0.400, 0.150), (0.430, -1.790, FLOOR + 0.076), pots["box"], 0.008), block("lid", (0.196, 0.406, 0.030), (0.430, -1.790, FLOOR + 0.166), pots["box"], 0.006),
           sweep("grip", curve([(0.430, -1.870, FLOOR + 0.180), (0.430, -1.865, FLOOR + 0.212), (0.430, -1.715, FLOOR + 0.212), (0.430, -1.710, FLOOR + 0.180)], 0.012), gear.round_(0.006, 8), pots["iron"], up=(1, 0, 0))]
    bottle = [lathe("bottle", [(0, 0), (0.050, 0), (0.055, 0.006), (0.055, 0.300), (0.045, 0.330), (0.016, 0.345), (0.016, 0.372), (0, 0.372)], (-0.500, -1.800, FLOOR + 0.002), pots["red"], (0, 0, 1), 20, smooth=40),
              block("lever", (0.022, 0.090, 0.014), (-0.500, -1.785, FLOOR + 0.380), pots["iron"], 0.003), lathe("clamp", [(0.056, 0.0), (0.0585, 0.0), (0.0585, 0.030), (0.056, 0.030)], (-0.500, -1.800, FLOOR + 0.200), pots["iron"], (0, 0, 1), 20)]
    return [group("load_wheels", made), group("load_box", box), group("load_bottle", bottle)]


GLASS = np.array([0.586, 0.664])  # middle of the right headlamp, seen from ahead
STRUCK = np.array([0.018, 0.012])  # where the stone or the post met it, from there
SHARDS = [[(0.018, 0.012), (0.074, 0.038), (0.082, -0.010), (0.060, -0.026)], [(0.018, 0.012), (0.004, 0.050), (0.030, 0.062)]]  # what fell out
CRACKS = [[(0.018, 0.012), (-0.012, -0.004), (-0.046, -0.002), (-0.079, 0.014)], [(0.018, 0.012), (0.012, -0.026), (-0.006, -0.052), (-0.004, -0.080)], [(0.018, 0.012), (-0.008, 0.034), (-0.030, 0.045), (-0.045, 0.067)],
          [(-0.046, -0.002), (-0.052, -0.030), (-0.066, -0.045)], [(0.012, -0.026), (0.036, -0.046), (0.046, -0.066)]]


def broken(things, by):
    """Takes two pieces out of the right headlamp's glass and draws the cracks between the rest."""
    lens = by["lamp_head_r"]
    for i, one in enumerate(lens.thing.data.materials):
        dead = one.copy()
        dead.name = "lens_dead"
        lens.thing.data.materials[i] = dead
    for corners in SHARDS:
        ring = np.array(corners)
        if np.cross(ring[1] - ring[0], ring[2] - ring[1]) < 0:
            ring = ring[::-1]
        planes = []
        for a, b in zip(ring, np.roll(ring, -1, 0)):
            way = b - a
            planes.append(((GLASS[0] + a[0], 1.69, GLASS[1] + a[1]), (way[1], 0.0, -way[0])))
        lens.clip(planes)
    skin, made = Skin([lens]), []
    white = kit.paint("crack", (0.62, 0.66, 0.68), 0.35)
    for line in CRACKS:
        fine = curve([(*p, 0.0) for p in line], 0.004)[:, :2]
        fine[1:-1] += np.random.default_rng(len(made) + 5).normal(0, 0.0007, (len(fine) - 2, 2))
        on = []
        for p in fine:
            hit = skin.hit((GLASS[0] + p[0], 1.80, GLASS[1] + p[1]), (0, -1, 0))
            if hit is not None:
                on.append(hit[0] + [0, 0.0006, 0])
        if len(on) > 2:
            made.append(sweep("crack", np.array(on), gear.round_(0.0007, 5), white, up=(0, 1, 0)))
    return Sheet(group("crack_head_r", made))


def turn_lamp(by):
    """Of the amber cover under that headlamp only the inner end is left, with a broken edge, and one sees the bulb behind it. It still blinks."""
    lens = by["lamp_turn_r"]
    for corners in ([(0.566, 0.480), (0.660, 0.480), (0.660, 0.506), (0.580, 0.506)], [(0.580, 0.506), (0.660, 0.506), (0.660, 0.524), (0.571, 0.524)], [(0.571, 0.524), (0.660, 0.524), (0.660, 0.550), (0.589, 0.550)]):
        ring = np.array(corners)
        lens.clip([((a[0], 1.69, a[1]), ((b - a)[1], 0.0, -(b - a)[0])) for a, b in zip(ring, np.roll(ring, -1, 0))])
    by["screws_turn_r"].only(by["screws_turn_r"].p[:, :, 0].mean(1) < 0.60)  # the outer one held nothing any more
    back = by["housing_turn_r"]
    glass = next(one for one in bpy.data.materials if one.name.split(".")[0] == "bulb")
    at = Skin([back]).hit((0.598, 1.80, 0.514), (0, -1, 0))[0]
    return Sheet(lathe("bulb_turn_r", [(0.0060, -0.002), (0.0060, 0.004), (0.0085, 0.009), (0.0080, 0.014), (0.0045, 0.018), (0.0, 0.019)], at, glass, (0, 1, 0), 16, smooth=50))


def main(file, to):
    kit.fresh()
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
    bpy.context.view_layer.update()
    race.OFF, race.GONE = OFF, ()
    things = race.opened()
    outside = [Sheet(one) for one in things.values() if not one.get("inside") and not one.name.startswith("wheel")]
    by = {one.name: one for one in outside}
    outside += [broken(things, by), turn_lamp(by)]
    whole = tuple(name for name in by if name not in CORNER and name.startswith(("arch_fr", "housing_", "lamp_", "bulb_", "reflector_", "ring_", "glass", "aerial", "gate_", "seal_", "moulding_")))
    for name in ("arch_fr", "floor", "front_frame"):  # what lies behind the corner was crushed with it, and would come through
        by[name].only(~((by[name].p[:, :, 1] > 1.47) & (by[name].p[:, :, 0] > 0.40)).any(1))
    bend([one for one in outside if one.name not in whole], BLOWS, SCRAPES, behind=("floor", "arch_fl", "arch_r", "lining", "load_wall", "exhaust"))
    for one in bpy.data.materials:
        if one.name.split(".")[0] == "paint_red":
            next(node for node in one.node_tree.nodes if node.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*BLUE, 1)
    pots = {**gear.paints(), "box": kit.paint("toolbox", (0.030, 0.085, 0.045), 0.45), "red": kit.paint("extinguisher", (0.42, 0.012, 0.010), 0.30)}
    inside = [cage(pots), *gear.seats(pots), *load(pots, things["wheel_fr"])]
    more = [one for one in gear.straps(pots) if one.name in ("strap_front", "eye_front")]
    spare = [one for one in bpy.context.scene.objects if one.type == "MESH" and one.name.startswith(("strap_rear", "wires"))]
    for one in spare:
        bpy.data.objects.remove(one)
    with tempfile.TemporaryDirectory() as folder:
        stuck = race.stickers(by, race.printed("stickers", os.path.join(HERE, "race", "stickers.svg"), folder), race.printed("strip", "strip.svg", folder))
        for one in bpy.data.images:
            one.pack()
    for one in inside:
        one["inside"] = True
    for one in outside:
        one.back()
    same = {one.name: one for one in bpy.data.materials}
    for name, one in same.items():
        if name[:-4] in same and name[-4] == ".":
            one.user_remap(same[name[:-4]])
    touching(inside[0], [one for name, one in things.items() if name.startswith(("headlining", "roof", "wing_b", "glass_", "door_in", "load_wall", "arch_in", "trim_", "frame_in", "pillar", "side_", "gate_", "dash_"))])
    print("GEAR", len(more) + len(inside), "STUCK", len(stuck))
    kit.export(to, [one for one in bpy.context.scene.objects if one.type == "MESH"])


def touching(one, others):
    """Says what the cage runs into, since a tube in a window is seen by everybody."""
    from mathutils.bvhtree import BVHTree
    bpy.context.view_layer.update()
    tree = lambda thing: BVHTree.FromPolygons([thing.matrix_world @ v.co for v in thing.data.vertices], [tuple(p.vertices) for p in thing.data.polygons])
    mine = tree(one)
    for other in others:
        hits = mine.overlap(tree(other))
        if hits:
            at = one.matrix_world @ one.data.polygons[hits[0][0]].center
            print("TOUCHES", other.name, len(hits), [round(v, 3) for v in at])


if __name__ == "__main__":
    main(*kit.arguments("", ""))
