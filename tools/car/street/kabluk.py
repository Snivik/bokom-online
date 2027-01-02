"""The каблучок, "little heel": a small car whose back has become a tall box. It brings parcels for a marketplace that does not exist, ГДЕ-ТО МАРКЕТ.

    blender -b --factory-startup -P tools/car/street/kabluk.py -- kabluk look=front,back [again]

In front it is a car as car.py makes them, with a deck like a saloon; the box stands on that deck and hides it. The print is in saiga/livery.py."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import numpy as np  # noqa: E402
import saiga  # noqa: E402
from saiga import X, Y, Bag, block, livery, tube, wall  # noqa: E402

FRONT, BACK, HALF, LOW, HIGH = -0.590, -2.100, 0.885, 0.900, 1.960  # the box

LINES = {
    "nose": 1.98, "tail": -2.06, "half": 0.840, "r": 0.302, "tyre": 0.185, "rim": 0.190, "axles": (1.270, -1.290), "arch": 0.350, "corner": 0.38, "corner_front": 0.40, "corner_back": 0.24,
    "plan": [(1.98, -0.070), (1.2, -0.008), (0.0, 0.0), (-1.3, 0.0), (-2.06, -0.020)],
    "section": [(0.16, -0.040), (0.42, -0.006), (0.66, 0.0), (0.84, -0.014), (1.00, -0.046)], "swell": 0.016,
    "nose_line": [(0.16, 1.915), (0.36, 1.970), (0.58, 1.978), (0.76, 1.950), (0.90, 1.870)], "nose_bow": (0.09, 0.26),
    "tail_line": [(0.16, -2.000), (0.36, -2.050), (0.60, -2.060), (0.98, -2.050)], "tail_bow": (0.02, 0.05),
    "bonnet": [(1.95, 0.800), (1.62, 0.915), (1.30, 0.975), (0.98, 1.005), (0.0, 1.02), (-2.06, 1.02)],
    "shoulder": 0.065, "under": 0.180, "sill": 0.255,
    "foot": 1.000, "cabin": [(1.1, 0.760), (0.3, 0.778), (-0.6, 0.775), (-2.0, 0.770)], "lean": 0.16, "bow": 0.16,
    "screen": [(0.97, 1.015), (1.25, 0.660), (1.52, 0.330)], "screen_way": (0.62, 0.78), "roof": [(0.45, 1.500), (0.05, 1.545), (-0.30, 1.545), (-0.65, 1.530)], "rear_screen": [(0.98, -0.560), (1.25, -0.545), (1.55, -0.520)],
    "fender_back": 1.06, "pillar": (1.012, 1.430), "roof_back": -0.450, "rear_pillar": (1.06, 1.430), "deck": True, "deck_front": -0.66, "rear_way": (-0.98, 0.20),
    "bonnet_back": lambda x: 1.090 - 0.15 * x * x,
    "belt": [(1.0, 1.008), (-0.6, 1.008)], "door_low": 0.310,
    "door_front": [(0.850, 1.006), (0.850, 0.72), (0.830, 0.310)], "door_mid": [(-0.325, 1.006), (-0.325, 0.66), (-0.325, 0.310)], "door_rear": [(-0.345, 1.006), (-0.345, 0.66), (-0.345, 0.310)],
    "band": [(0.825, 1.0100), (0.520, 1.235), (0.245, 1.408), (0.0, 1.450), (-0.350, 1.452), (-0.370, 1.0100)], "band_r": 0.03,
    "panes": [[(0.560, 1.032), (0.555, 1.178), (0.240, 1.378), (0.0, 1.420), (-0.300, 1.422), (-0.310, 1.032)], [(0.750, 1.030), (0.610, 1.136), (0.612, 1.030)]],
    "seam_front": 40, "seam_rear": 40, "bumper_top_y": 1.45, "bumper": "plastic", "bumper_back": "plastic",
    "lamp": lambda w: [w.f(0.44, 0.600), w.f(0.62, 0.605), w.s(1.700, 0.640), w.s(1.640, 0.720), w.s(1.680, 0.790), w.f(0.62, 0.790), w.f(0.44, 0.775)],
    "lamp_planks": lambda w: [([w.f(0.455, 0.742), w.f(0.62, 0.752), w.s(1.700, 0.756), w.s(1.700, 0.774), w.f(0.62, 0.772), w.f(0.455, 0.761)], "led_side", 0.012),
        ([w.f(0.460, 0.618), w.f(0.515, 0.620), w.f(0.515, 0.724), w.f(0.460, 0.720)], "led_head", 0.03), ([w.f(0.530, 0.621), w.f(0.585, 0.623), w.f(0.585, 0.729), w.f(0.530, 0.725)], "led_head", 0.03), ([w.f(0.600, 0.624), w.f(0.650, 0.627), w.f(0.650, 0.733), w.f(0.600, 0.730)], "led_head", 0.03),
        ([w.s(1.760, 0.655), w.s(1.700, 0.665), w.s(1.700, 0.690), w.s(1.760, 0.685)], "led_turn", 0.014)],
    "mouths": [lambda w: [(0, 0.640), w.f(0.34, 0.640), w.f(0.385, 0.685), w.f(0.36, 0.745), (0, 0.745)], lambda w: [(0, 0.270), w.f(0.46, 0.270), w.f(0.52, 0.320), w.f(0.47, 0.395), (0, 0.395)]],
    "slats": lambda w: [([(0, 0.655), w.f(0.345, 0.655), w.f(0.36, 0.675), (0, 0.675)], "alloy", 0.010), ([(0, 0.705), w.f(0.365, 0.705), w.f(0.36, 0.725), (0, 0.725)], "alloy", 0.010), ([(0, 0.322), w.f(0.50, 0.322), w.f(0.50, 0.344), (0, 0.344)], "plastic", 0.016)],
    "gate": [(0.60, 0.480), (0.595, 0.60), (0.59, 0.80), (0.585, 1.0)],
    "tail_lamp": lambda w: [w.b(0.625, 0.560), w.s(-1.960, 0.562), w.s(-1.930, 0.600), w.s(-1.930, 0.820), w.s(-1.960, 0.855), w.b(0.625, 0.855)],
    "tail_planks": lambda w: [([w.b(0.640, 0.800), w.s(-1.965, 0.800), w.s(-1.965, 0.828), w.b(0.640, 0.828)], "led_tail", 0.012), ([w.b(0.640, 0.735), w.s(-1.965, 0.735), w.s(-1.965, 0.763), w.b(0.640, 0.763)], "led_brake", 0.014),
        ([w.b(0.640, 0.665), w.s(-1.965, 0.665), w.s(-1.965, 0.695), w.b(0.640, 0.695)], "led_turn", 0.018), ([w.b(0.640, 0.595), w.s(-1.965, 0.595), w.s(-1.965, 0.625), w.b(0.640, 0.625)], "led_reverse", 0.018)],
    "plate_front": (0, 0.520), "plate_back": (0.014, 0.690), "plate_lean_back": 1,
    "mirror": 0.60, "handles": [(-0.195, 0.900)], "fin": False,
    "inside": {"seat": 0.06, "high": 0.56, "bench": -0.20, "rows": [], "dash": (0.66, 0.99)},
    "styles": ["steel", "cover", "ten"], "shown": (1.0, 0.552, 0.0),
}


def parcels(one, bag, fine):
    """The box: a rounded chest with ribs in its corners, two doors behind, and its print."""
    mid, long, z, tall = (FRONT + BACK) / 2, FRONT - BACK, (LOW + HIGH) / 2, HIGH - LOW
    block(bag, (HALF * 2, long, tall), (0, mid, z), "paint", 0.075, fine=fine)
    block(bag, (HALF * 2 + 0.012, long + 0.012, 0.075), (0, mid, LOW + 0.045), "plastic", 0.02, fine=fine)  # it stands in a frame
    at = livery.places()
    a, b, w, h = at["parcel"]
    low = LOW + 0.100
    for side in (1, -1):
        y0, y1 = (mid - w / 2 * 0.97, mid + w / 2 * 0.97)[::side]
        wall(bag, [(side * HALF, y0, low), (side * HALF, y1, low), (side * HALF, y1, low + h * 0.93), (side * HALF, y0, low + h * 0.93)], X * side, [(a, b + h), (a + w, b + h), (a + w, b), (a, b)], "panel", 0.0025)
    a, b, w, h = at["hatch"]
    wall(bag, [(-w / 2 * 0.96, BACK, low), (w / 2 * 0.96, BACK, low), (w / 2 * 0.96, BACK, low + h * 0.93), (-w / 2 * 0.96, BACK, low + h * 0.93)], -Y, [(a, b + h), (a + w, b + h), (a + w, b), (a, b)], "panel", 0.0025)
    block(bag, (0.008, 0.004, tall - 0.16), (0, BACK - 0.003, z), "dark", 0.001, fine=False)
    if fine:
        for side in (-1, 1):
            for k in (0.2, 0.8):
                block(bag, (0.10, 0.022, 0.045), (side * (HALF - 0.085), BACK - 0.006, LOW + tall * k), "plastic", 0.006, fine=False)
        block(bag, (0.035, 0.03, 0.16), (0.06, BACK - 0.014, LOW + 0.22), "plastic", 0.01)
        for side in (-1, 1):
            tube(bag, [(side * (HALF - 0.10), FRONT - 0.10, HIGH + 0.02), (side * (HALF - 0.10), BACK + 0.10, HIGH + 0.02)], 0.014, "alloy_dark", 6)


def press(one, bag, print_, y0, y1, low):
    """A print of the livery on both sides of a car, from y0 to y1 along it and upwards from `low`. It follows the metal and reads from left to right on both."""
    a, b, wide, high = livery.places()[print_]
    top, made = low + (y1 - y0) * high / wide, Bag()
    saiga.sheet(made, saiga.deeper(one.skin, -0.002), one.wrap, [one.wrap.s(*q) for q in ((y1, low), (y0, low), (y0, top), (y1, top))], "panel", gap=0, hem=0, cell=0.2, turn=12)
    places, light, faces, _, _ = made.whole()
    for side in (1, -1):
        u = (places[:, 1] - y0) / (y1 - y0)
        spots = np.stack([a + (u if side > 0 else 1 - u) * wide, b + high - (places[:, 2] - low) * wide / (y1 - y0)], 1)
        bag.add(places * [side, 1, 1], light * [side, 1, 1], faces, "panel", extra=spots / [livery.WIDE, livery.HIGH])


def export(name, lines, folder, more):
    """For the game, as any street car. `more` goes into its facts. The table of materials stays as the street cars have it; ours is saiga.json."""
    table = os.path.join(folder, "stuff.json")
    with open(table) as file:
        kept = file.read()
    made = car.Car(name, lines)
    car.build(made, os.path.join(folder, name))
    with open(table, "w") as file:
        file.write(kept)
    facts = os.path.join(folder, name, "facts.json")
    with open(facts) as file:
        size = json.load(file)
    with open(facts, "w") as file:
        json.dump(size | more, file)
    livery.atlas(os.path.join(folder, "saiga.png"), ground=False)
    print("FACTS", size | more)


def picture(name, lines, tall, **more):
    """Pictures of a small car with its print, as saiga.py makes them. With `into=game/car/street` the model for the game."""
    given = sys.argv[sys.argv.index("--") + 1:]
    said = dict(one.split("=") for one in given[1:] if "=" in one)
    if "into" in said:
        return export(name, lines, said["into"], more)
    kept = os.path.join(saiga.HERE, "..", "..", "..", "captures", "street", f"{name}.pickle")
    if "again" in given:
        bag = saiga.pickle.load(open(kept, "rb"))
    else:
        things, hubs = car.build(car.Car(name, lines), "x", "draft")
        bag = Bag()
        for part in ("body", "driver"):
            bag.take(things[part])
        for x, y, z in hubs.values():
            for side in (1, -1):
                bag.take(things["wheel"], (x * side, y, z), None if side > 0 else saiga.about("z", 180))
        saiga.pickle.dump(bag, open(kept, "wb"))
    print("TRIANGLES", name, bag.count())
    saiga.show(name, bag, {}, said.get("look", "front,back").split(","), "own", lines["shown"], "rough" in given, (lines["tail"], lines["nose"]), tall)


LINES["extras"] = [parcels]

if __name__ == "__main__":
    picture("kabluk", LINES, 0.80, mass=1500)
