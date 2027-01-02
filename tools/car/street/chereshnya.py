"""The taxi of today: a tall modern crossover with a wall of a grille, lamps as thin as a pencil and a bar of light across its back. It works for the firm
ЧЕРЕШНЯ, which does not exist. Nobody's car in particular; the crossover (crossover.py) is another one.

    blender -b --factory-startup -P tools/car/street/chereshnya.py -- chereshnya look=front,back [again]"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crossover  # noqa: E402
import kabluk  # noqa: E402
from kabluk import livery  # noqa: E402
import saiga  # noqa: E402
import taxi  # noqa: E402
from saiga import Bag, deeper, sheet  # noqa: E402


def scales(w):
    """What fills the grille: short boards, shifted from row to row, and longer towards the sides."""
    out = []
    for row in range(7):
        z = 0.500 + row * 0.050
        x = 0.0 if row % 2 else -0.030
        k = 0
        while x < 0.49:
            wide = 0.045 + 0.010 * k
            a, b = max(x + 0.007, 0.0), min(x + wide, 0.495 if 0.53 < z < 0.79 else 0.455)
            if b - a > 0.015:
                out.append(([w.f(a, z), w.f(b, z), w.f(b, z + 0.024), w.f(a, z + 0.024)], "alloy", 0.012))
            x += wide + 0.014
            k += 1
    return out


LINES = crossover.LINES | {
    "nose": 2.26, "tail": -2.26, "half": 0.935, "r": 0.366, "tyre": 0.235, "rim": 0.252, "axles": (1.355, -1.355), "arch": 0.420, "corner": 0.40, "corner_front": 0.34, "corner_back": 0.52,
    "plan": [(2.26, -0.050), (1.3, -0.006), (0.0, 0.0), (-1.3, -0.006), (-2.26, -0.050)],
    "nose_line": [(0.22, 2.190), (0.42, 2.250), (0.70, 2.262), (0.90, 2.245), (1.02, 2.170)], "nose_bow": (0.05, 0.16),
    "tail_line": [(0.22, -2.170), (0.44, -2.250), (0.74, -2.262), (1.00, -2.225), (1.17, -2.165)],
    "bonnet": [(2.23, 0.955), (1.85, 1.025), (1.40, 1.065), (1.00, 1.090), (0.0, 1.11), (-1.60, 1.13), (-2.26, 1.13)], "shoulder": 0.055,
    "crease": [(2.0, 0.840), (0.9, 0.800), (-0.6, 0.850), (-2.1, 0.985)], "step": 0.012,
    "cabin": [(1.1, 0.845), (0.3, 0.860), (-0.9, 0.838), (-2.1, 0.775)],
    "roof": [(0.45, 1.612), (-0.20, 1.662), (-0.95, 1.632), (-1.75, 1.520)], "rear_screen": [(0.96, -2.215), (1.12, -2.170), (1.32, -2.050), (1.55, -1.815)], "roof_back": -1.72, "rear_pillar": (1.20, 1.435), "roof_stuff": "black", "rear_way": (-0.6, 0.8),
    "band": [(0.880, 1.1005), (0.560, 1.295), (0.245, 1.456), (-0.10, 1.532), (-0.60, 1.546), (-1.10, 1.515), (-1.46, 1.445), (-1.90, 1.235), (-1.96, 1.1780)],
    "panes": [[(0.790, 1.122), (0.545, 1.272), (0.235, 1.430), (-0.060, 1.500), (-0.070, 1.140)], [(-0.160, 1.142), (-0.150, 1.506), (-0.60, 1.518), (-1.000, 1.496), (-1.060, 1.166)], [(-1.120, 1.168), (-1.060, 1.485), (-1.350, 1.430), (-1.620, 1.230), (-1.560, 1.190)]],
    "seam_front": 42, "bumper_top_y": 1.66,
    "lamp": lambda w: [w.f(0.50, 0.872), w.f(0.74, 0.878), w.s(1.94, 0.890), w.s(1.78, 0.922), w.s(1.92, 0.930), w.f(0.74, 0.922), w.f(0.49, 0.914)], "lamp_r": 0.008,
    "lamp_planks": lambda w: [([w.f(0.505, 0.900), w.f(0.74, 0.907), w.s(1.94, 0.911), w.s(1.94, 0.919), w.f(0.74, 0.916), w.f(0.505, 0.909)], "led_side", 0.010),
        ([w.f(0.515, 0.879), w.f(0.580, 0.881), w.f(0.580, 0.894), w.f(0.515, 0.892)], "led_head", 0.02), ([w.f(0.595, 0.881), w.f(0.660, 0.883), w.f(0.660, 0.897), w.f(0.595, 0.895)], "led_head", 0.02), ([w.f(0.675, 0.883), w.f(0.740, 0.885), w.f(0.740, 0.899), w.f(0.675, 0.897)], "led_head", 0.02),
        ([w.s(2.02, 0.890), w.s(1.94, 0.896), w.s(1.94, 0.904), w.s(2.02, 0.899)], "led_turn", 0.012)],
    "mouths": [lambda w: [(0, 0.480), w.f(0.43, 0.480), w.f(0.530, 0.560), w.f(0.535, 0.740), w.f(0.455, 0.845), (0, 0.852)], lambda w: [(0, 0.362), w.f(0.44, 0.362), w.f(0.48, 0.400), w.f(0.45, 0.430), (0, 0.430)], lambda w: [w.f(0.680, 0.470), w.f(0.820, 0.500), w.f(0.820, 0.700), w.f(0.715, 0.680)]],
    "slats": scales,
    "gate": [(0.690, 0.640), (0.690, 0.90), (0.690, 1.14), (0.650, 1.30), (0.615, 1.40)],
    "gate_glass": lambda w: [w.b(0.590, 1.205), w.b(0.555, 1.33), w.b(0.515, 1.425), (w.ends[4], 1.450), (w.ends[4], 1.195)],
    "tail_lamp": lambda w: [w.b(0.715, 0.945), w.s(-2.11, 0.950), w.s(-1.96, 0.985), w.s(-1.90, 1.060), w.s(-2.00, 1.075), w.b(0.715, 1.070)],
    "tail_planks": lambda w: [([w.b(0.715, 1.030), w.s(-2.12, 1.034), w.s(-1.97, 1.040), w.s(-1.97, 1.056), w.s(-2.12, 1.056), w.b(0.715, 1.055)], "led_tail", 0.008), ([w.b(0.730, 0.990), w.s(-2.12, 0.995), w.s(-2.02, 1.000), w.s(-2.02, 1.016), w.s(-2.12, 1.016), w.b(0.730, 1.014)], "led_brake", 0.012),
        ([w.b(0.735, 0.957), w.s(-2.13, 0.960), w.s(-2.13, 0.978), w.b(0.735, 0.977)], "led_turn", 0.015)],
    "gate_dips": [lambda w: [(w.ends[4], 0.700), w.b(0.30, 0.700), w.b(0.325, 0.850), (w.ends[4], 0.855)]],
    "plate_front": (0, 0.575), "plate_back": (-0.014, 0.780), "plate_lean": 1, "cladding": 0.045, "rails": None,
    "styles": ["blades", "ten", "five"], "dark": ["blades"], "fin": False, "shown": (0.80, 0.44, 0.006),
}


def bar(one, bag, fine):
    """The light that runs across the back, from lamp to lamp."""
    w, half = one.wrap, Bag()
    strip = lambda low, high, x: [w.b(x, low), (w.ends[4], low), (w.ends[4], high), w.b(x, high)]
    sheet(half, deeper(one.skin, -0.003), w, strip(1.010, 1.070, 0.690), "black", gap=0, hem=0.006 if fine else 0, cell=0.2, fine=fine)
    sheet(half, deeper(one.skin, -0.005), w, strip(1.032, 1.054, 0.690), "led_tail", gap=0, hem=0, cell=0.2, fine=fine)
    bag.take(half.mirror())


def doors(one, bag, fine):
    """Cherries and the name of the firm, on both front doors."""
    kabluk.press(one, bag, "fruit", -0.085, 0.865, 0.623)


def gate(one, bag, fine):
    """What they promise, across the tailgate between the plate and the light: that is what one reads from behind."""
    a, b, wide, high = livery.places()["stones"]
    low, w, made = 0.868, one.wrap, Bag()
    half = Bag()
    sheet(half, deeper(one.skin, -0.003), w, [w.b(wide / 2, low), (w.ends[4], low), (w.ends[4], low + high), w.b(wide / 2, low + high)], "panel", gap=0, hem=0, cell=0.2, fine=fine)
    for part in (half, half.mirror()):
        places, light, faces, _, _ = part.whole()
        spots = np.stack([a + places[:, 0] + wide / 2, b + high - (places[:, 2] - low)], 1)
        made.add(places, light, faces, "panel", extra=spots / [livery.WIDE, livery.HIGH])
    bag.take(made)


LINES["extras"] = [taxi.sign, bar, doors, gate]

if __name__ == "__main__":
    kabluk.picture("chereshnya", LINES, 0.72, mass=1650)
