"""The pickup of the road patrol ЦАП, of one family with the tow truck in saiga.py: green, a crocodile on its doors, an amber bar, an arrow over its bed.
It stands behind cars that broke down and covers them. Nobody's pickup in particular.

    blender -b --factory-startup -P tools/car/street/tsap.py -- tsap look=front,back [again]

Made by car.py as a saloon is: the deck behind the cab is the lid over the bed. What stands on it is added here."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import kabluk  # noqa: E402
import numpy as np  # noqa: E402
import saiga  # noqa: E402
from saiga import Y, Z, Bag, block, livery, tube, wall  # noqa: E402
from street import turned  # noqa: E402

LID = 1.155  # how high the bed is covered
LINES = {
    "nose": 2.55, "tail": -2.70, "half": 0.945, "r": 0.385, "tyre": 0.245, "rim": 0.222, "axles": (1.620, -1.620), "arch": 0.450, "corner": 0.42, "corner_front": 0.36, "corner_back": 0.20,
    "plan": [(2.55, -0.060), (1.6, -0.006), (0.0, 0.0), (-1.6, 0.0), (-2.70, -0.012)],
    "section": [(0.28, -0.045), (0.54, -0.008), (0.80, 0.0), (1.00, -0.012), (1.13, -0.034)], "swell": 0.024,
    "crease": [(2.3, 0.915), (0.9, 0.935), (-0.6, 0.945), (-2.5, 0.950)],
    "nose_line": [(0.28, 2.470), (0.48, 2.540), (0.74, 2.552), (0.94, 2.535), (1.06, 2.460)], "nose_bow": (0.06, 0.17),
    "tail_line": [(0.28, -2.640), (0.50, -2.690), (0.80, -2.700), (1.12, -2.690)], "tail_bow": (0.01, 0.03),
    "bonnet": [(2.52, 0.985), (2.15, 1.055), (1.70, 1.100), (1.25, 1.125), (0.0, 1.14), (-2.70, 1.14)], "shoulder": 0.045,
    "under": 0.275, "sill": 0.385, "foot": 1.130,
    "cabin": [(1.3, 0.862), (0.5, 0.878), (-0.8, 0.872), (-2.6, 0.865)], "lean": 0.27, "bow": 0.12,
    "screen": [(1.10, 1.300), (1.36, 0.930), (1.64, 0.500)], "roof": [(0.65, 1.650), (0.05, 1.708), (-0.55, 1.700), (-1.00, 1.668)], "rear_screen": [(1.12, -0.960), (1.40, -0.915), (1.70, -0.840)],
    "fender_back": 1.32, "pillar": (1.142, 1.580), "roof_back": -0.800, "rear_pillar": (1.195, 1.575), "deck": True, "deck_front": -1.06, "rear_way": (-0.98, 0.20),
    "bonnet_back": lambda x: 1.365 - 0.14 * x * x, "roof_r": 0.09,
    "belt": [(1.3, 1.140), (-1.0, 1.146)], "door_low": 0.450,
    "door_front": [(1.115, 1.138), (1.115, 0.84), (1.095, 0.450)], "door_mid": [(0.110, 1.142), (0.105, 0.76), (0.110, 0.450)], "door_rear": [(-0.845, 1.144), (-0.845, 0.80), (-0.835, 0.450)],
    "band": [(1.090, 1.1408), (0.770, 1.335), (0.455, 1.494), (0.10, 1.570), (-0.35, 1.584), (-0.640, 1.570), (-0.800, 1.1455)], "band_r": 0.03,
    "panes": [[(1.000, 1.166), (0.755, 1.312), (0.445, 1.468), (0.155, 1.538), (0.145, 1.168)], [(0.065, 1.168), (0.070, 1.546), (-0.35, 1.556), (-0.610, 1.544), (-0.740, 1.168)]],
    "seam_front": 42, "seam_rear": 42, "bumper_top_y": 1.95, "bumper_back": "plastic",
    "lamp": lambda w: [w.f(0.50, 0.800), w.f(0.72, 0.805), w.s(2.27, 0.830), w.s(2.22, 0.950), w.f(0.72, 0.950), w.f(0.50, 0.945)],
    "lamp_planks": lambda w: [([w.f(0.512, 0.908), w.f(0.72, 0.914), w.s(2.27, 0.916), w.s(2.27, 0.934), w.f(0.72, 0.933), w.f(0.512, 0.928)], "led_side", 0.012),
        ([w.f(0.518, 0.816), w.f(0.575, 0.818), w.f(0.575, 0.892), w.f(0.518, 0.890)], "led_head", 0.03), ([w.f(0.593, 0.818), w.f(0.650, 0.820), w.f(0.650, 0.895), w.f(0.593, 0.893)], "led_head", 0.03), ([w.f(0.668, 0.821), w.f(0.725, 0.823), w.f(0.725, 0.898), w.f(0.668, 0.896)], "led_head", 0.03),
        ([w.s(2.34, 0.835), w.s(2.27, 0.845), w.s(2.27, 0.870), w.s(2.34, 0.865)], "led_turn", 0.014)],
    "mouths": [lambda w: [(0, 0.740), w.f(0.43, 0.740), w.f(0.455, 0.770), w.f(0.455, 0.930), (0, 0.935)], lambda w: [(0, 0.400), w.f(0.60, 0.400), w.f(0.66, 0.450), w.f(0.62, 0.520), (0, 0.520)]],
    "slats": lambda w: [([(0, z), w.f(0.440, z), w.f(0.440, z + 0.030), (0, z + 0.030)], "plastic", 0.010) for z in (0.765, 0.820, 0.875)] + [([(0, 0.448), w.f(0.645, 0.448), w.f(0.645, 0.474), (0, 0.474)], "plastic", 0.016)],
    "gate": [(0.745, 0.650), (0.745, 0.80), (0.742, 1.00), (0.738, 1.12)],
    "tail_lamp": lambda w: [w.b(0.775, 0.740), w.s(-2.620, 0.740), w.s(-2.585, 0.770), w.s(-2.585, 1.030), w.s(-2.620, 1.062), w.b(0.775, 1.062)],
    "tail_planks": lambda w: [([w.b(0.790, 1.005), w.s(-2.625, 1.005), w.s(-2.625, 1.035), w.b(0.790, 1.035)], "led_tail", 0.012), ([w.b(0.790, 0.935), w.s(-2.625, 0.935), w.s(-2.625, 0.965), w.b(0.790, 0.965)], "led_brake", 0.014),
        ([w.b(0.790, 0.855), w.s(-2.625, 0.855), w.s(-2.625, 0.890), w.b(0.790, 0.890)], "led_turn", 0.018), ([w.b(0.790, 0.775), w.s(-2.625, 0.775), w.s(-2.625, 0.808), w.b(0.790, 0.808)], "led_reverse", 0.018)],
    "plate_front": (0, 0.620), "plate_back": (0.014, 0.560), "plate_lean_back": 0, "cladding": 0.050,
    "mirror": 0.875, "mirror_out": 0.155, "handles": [(0.245, 1.030), (-0.715, 1.032)], "fin": False,
    "inside": {"seat": 0.28, "high": 0.72, "bench": -0.54, "dash": (0.90, 1.12)},
    "styles": ["lorry", "five", "ten"], "shown": (0.010, 0.310, 0.090),
}


def cone(bag, at, tall=0.55, fine=True):
    """A traffic cone on its rubber foot, with two bands that throw light back."""
    steps, line = 14 if fine else 7, lambda t: 0.125 * (1 - t) + 0.024 * t
    cuts = [0.0, 0.34, 0.52, 0.66, 0.82, 1.0]
    turned(bag, [(line(t), 0.03 + (tall - 0.03) * t) for t in cuts][::-1], ["strap", "film_white", "strap", "film_white", "strap"], steps, at=at, axis="z")
    block(bag, (0.32, 0.32, 0.035), np.asarray(at, float) + [0, 0, 0.0175], "rubber", 0.01, fine=False)


ARROW = [(x, z) for k in range(3) for x, z in [(0.42 - k * 0.36 - abs(j) * 0.085, j * 0.085) for j in range(-2, 3)]]  # bulbs of three angles that point to the right of whoever sits in it


def arrow(bag, at, fine=True):
    """The board over the bed. Seen from behind its angles point to the left: that is where one passes."""
    x, y, z = at
    block(bag, (1.36, 0.06, 0.60), at, "ink", 0.02, fine=fine)
    block(bag, (1.42, 0.03, 0.66), (x, y + 0.012, z), "film_red", 0.02, fine=False)
    for side in (-1, 1):
        tube(bag, [(side * 0.45, y + 0.03, LID), (side * 0.45, y + 0.03, z - 0.25)], 0.022, "zinc", 6)
        tube(bag, [(side * 0.45, y + 0.50, LID), (side * 0.45, y + 0.05, z - 0.10)], 0.016, "zinc", 6)
    for a, b in ARROW:
        turned(bag, [(0.030, y - 0.034), (0.030, y - 0.044), (0.0, y - 0.050)][::-1], "dome", 10 if fine else 5, at=(x - a, 0, z + b), axis="y")


def outfit(one, bag, fine):
    """What makes a pickup a patrol car: lid, cones, board, bar on the roof, and its prints."""
    mid, long = (-1.02 - 2.655) / 2, 2.655 - 1.02
    block(bag, (1.60, long, 0.05), (0, mid, LID - 0.012), "plastic", 0.018, fine=fine)
    for k in range(3) if fine else ():
        block(bag, (1.50, 0.03, 0.012), (0, mid - long * (k - 1) * 0.28, LID + 0.016), "ink", 0.004, fine=False)
    for x in (-0.52, 0.52):  # cones in two stacks, lying ready
        for k in range(3):
            cone(bag, (x, -1.28, LID + 0.012 + 0.085 * k), fine=fine and k == 2)
    for side in (-1, 1):  # a hoop behind the cab, and a rail along each side
        tube(bag, [(side * 0.70, -1.06, LID - 0.02), (side * 0.66, -1.00, LID + 0.42), (side * 0.58, -0.99, LID + 0.50), (0, -0.99, LID + 0.50)], 0.030, "ink", 8 if fine else 4)
        tube(bag, [(side * 0.83, -1.12, LID - 0.02), (side * 0.83, -1.20, LID + 0.045), (side * 0.83, -2.50, LID + 0.045), (side * 0.83, -2.58, LID - 0.02)], 0.016, "ink", 6 if fine else 4)
    arrow(bag, (0, -2.28, LID + 0.62), fine)
    top = float(saiga.lift(one.skin, car.TOP, [(0.0, 0.10)])[0, 2])
    saiga.beacons(bag, fine, 0.10, top + 0.045)
    kabluk.press(one, bag, "flank", -0.800, 1.060, 0.500)
    a, b, w, h = livery.places()["gate"]
    y = car.y_on(one.skin, 0.0, 0.90, -1) - 0.004
    wall(bag, [(-w / 2, y, 0.755), (w / 2, y, 0.755), (w / 2, y, 0.755 + h), (-w / 2, y, 0.755 + h)], -Y, [(a, b + h), (a + w, b + h), (a + w, b), (a, b)], "panel", 0.003)


LINES["extras"] = [outfit]

if __name__ == "__main__":
    for one in sys.argv:  # a cone by itself, to stand on the road
        if one.startswith("into="):
            single = Bag()
            cone(single, (0, 0, 0))
            car.st.write(os.path.join(one[5:], "tsap", "cone.gltf"), {"cone": single})
    kabluk.picture("tsap", LINES, 0.80, mass=2100, flash=[[-0.40, 1.83, -0.10], [0.40, 1.83, -0.10]])
