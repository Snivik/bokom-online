"""The heavy car of the guards: an Амбар for the forest that has been painted black. A box on tall wheels with slits for windows, its spare wheel on the back door, and two
steel beams before its nose. It rams with them. See docs/cars/escorts/design.md."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import escort  # noqa: E402

BELT = [(1.1, 1.290), (0.0, 1.298), (-1.0, 1.306), (-2.1, 1.312)]
_ = car.curve(*BELT)


def b(y, up=0.030):
    return y, float(_(y)) + up


LINES = {
    "turn": 24.0,
    "nose": 2.30, "tail": -2.34, "half": 0.965, "r": 0.415, "tyre": 0.265, "rim": 0.235, "axles": (1.45, -1.40), "arch": 0.480, "corner": 0.30, "corner_front": 0.24, "corner_back": 0.30,
    "plan": [(2.30, -0.014), (1.5, -0.003), (0.0, 0.0), (-1.4, -0.002), (-2.34, -0.012)],
    "section": [(0.30, -0.022), (0.60, -0.004), (0.92, 0.0), (1.12, -0.004), (1.28, -0.014)],
    "crease": [(2.2, 1.120), (0.0, 1.130), (-2.3, 1.135)], "step": 0.014,
    "nose_line": [(0.30, 2.280), (0.55, 2.298), (0.85, 2.300), (1.08, 2.296), (1.24, 2.275)],
    "tail_line": [(0.30, -2.318), (0.60, -2.338), (1.00, -2.340), (1.30, -2.336), (1.50, -2.33)],
    "nose_bow": (0.016, 0.034), "tail_bow": (0.012, 0.028),
    "bonnet": [(2.28, 1.215), (2.00, 1.236), (1.60, 1.250), (1.20, 1.262), (0.0, 1.272), (-1.70, 1.276), (-2.34, 1.276)], "crown": 0.022,
    "shoulder": 0.034, "under": 0.310, "sill": 0.430, "nose_r": 0.060, "swell": 0.030, "tail_r": 0.060,
    "foot": 1.264, "cabin": [(1.2, 0.908), (0.3, 0.914), (-1.0, 0.912), (-2.3, 0.905)], "lean": 0.11, "bow": 0.05,
    "screen": [(1.25, 1.010), (1.50, 0.845), (1.78, 0.655)], "roof": [(0.60, 1.868), (-0.20, 1.892), (-1.20, 1.894), (-2.20, 1.872)], "rear_screen": [(1.17, -2.325), (1.40, -2.302), (1.62, -2.268), (1.86, -2.215)],
    "fender_back": 1.05, "pillar": (1.285, 1.770), "roof_back": -2.15, "rear_pillar": (1.40, 1.745), "deck": False, "roof_crown": 0.026, "roof_r": 0.075, "rear_r": 0.070, "screen_way": (0.80, 0.60), "screen_bow": 0.09,
    "bonnet_back": lambda x: 1.090 - 0.06 * x * x,
    "belt": BELT, "door_low": 0.500,
    "door_front": [(0.880, 1.29), (0.882, 0.95), (0.865, 0.500)], "door_mid": [(-0.100, 1.30), (-0.105, 0.80), (-0.095, 0.500)], "door_rear": [(-1.060, 1.306), (-1.050, 1.10), (-0.940, 0.900), (-0.850, 0.70), (-0.835, 0.500)],
    "band": [b(0.845, 0.001), (0.745, 1.560), (0.640, 1.706), (0.45, 1.732), (-0.60, 1.748), (-1.50, 1.744), (-2.045, 1.730), b(-2.085, 0.001)], "band_r": 0.022,
    "panes": [[b(0.765), (0.705, 1.560), (0.625, 1.674), (0.44, 1.698), (-0.040, 1.706), b(-0.045)], [b(-0.165), (-0.162, 1.708), (-0.60, 1.712), (-0.985, 1.712), b(-0.995)], [b(-1.120), (-1.112, 1.712), (-1.990, 1.696), b(-2.020)]],
    "seam_front": 40, "seam_rear": 40, "bumper_top_y": 1.76,
    "lamp": lambda w: [w.f(0.545, 0.940), w.f(0.80, 0.940), w.f(0.855, 0.945), w.f(0.855, 1.160), w.f(0.80, 1.165), w.f(0.545, 1.165)], "lamp_r": 0.030, "one_face": True,
    "rounds": [(0.690, 1.055, 0.094)],
    "lamp_planks": lambda w: [*escort.round_lamp(w, 0.690, 1.055, 0.094), ([w.f(0.565, 0.950), w.f(0.840, 0.952), w.f(0.840, 0.968), w.f(0.565, 0.966)], "led_turn", 0.014)],
    "mouths": [lambda w: [(0, 0.900), w.f(0.510, 0.900), w.f(0.510, 1.165), (0, 1.165)], lambda w: [(0, 0.470), w.f(0.60, 0.470), w.f(0.64, 0.510), w.f(0.64, 0.590), (0, 0.590)]],
    "slats": lambda w: escort.roof_slats(w, 0.510, 0.900, 1.165, 7, 0.30, 0.016, "alloy_dark", 0.004),
    "gate": [(0.770, 0.640), (0.770, 1.05), (0.768, 1.32), (0.755, 1.50), (0.740, 1.700)],
    "gate_glass": lambda w: [w.b(0.660, 1.385), w.b(0.655, 1.55), w.b(0.640, 1.715), (w.ends[4], 1.725), (w.ends[4], 1.380)],
    "tail_lamp": lambda w: [w.b(0.800, 0.800), w.b(0.900, 0.802), w.b(0.900, 1.198), w.b(0.800, 1.200)],
    "tail_planks": lambda w: [([w.b(0.812, 1.085), w.b(0.888, 1.085), w.b(0.888, 1.185), w.b(0.812, 1.185)], "led_tail", 0.012), ([w.b(0.812, 0.950), w.b(0.888, 0.950), w.b(0.888, 1.060), w.b(0.812, 1.060)], "led_brake", 0.014), ([w.b(0.812, 0.820), w.b(0.888, 0.820), w.b(0.888, 0.925), w.b(0.812, 0.925)], "led_turn", 0.014)],
    "gate_dips": [], "tail_mouths": [lambda w: [(w.ends[4], 0.450), w.b(0.64, 0.450), w.b(0.70, 0.590), (w.ends[4], 0.590)]],
    "plate_front": (0, 0.695), "plate_back": (0.010, 0.520), "plate_lean_back": 2, "cladding": 0.055,
    "mirror": 0.72, "mirror_out": 0.165, "handles": [(0.04, 1.185), (-0.84, 1.190)],
    "inside": {"seat": 0.14, "high": 0.86, "bench": -0.78, "dash": (0.66, 1.22)},
    "pane_stuff": "smoked", "rear_stuff": "smoked", "styles": ["steel", "five", "blades"], "dark": ["steel", "five"], "shown": (0.006, 0.006, 0.007), "sight": 1.08,
    "extras": [escort.beams([(0.830, 1.16, 0.100), (0.560, 1.40, 0.130)], (0.43, 0.42, 0.90)), escort.rails([(0.790, 0.110), (0.610, 0.075)]), escort.nose_badge(1.035, 0.110), escort.spare(1.03), escort.beacon(-0.40, 0.20)],
    "facts": lambda one: escort.flashing(escort.beacon_lamp(one, -0.40, 0.20), *escort.hidden_lamps(one, 0.27, 0.930)),
}

if __name__ == "__main__":
    escort.main("guard", LINES)
