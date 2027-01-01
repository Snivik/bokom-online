"""What stands before the big houses: the guards' box, longer, in lacquer and chrome, and without anything to ram with."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import escort  # noqa: E402
import guard  # noqa: E402

LINES = escort.stretched(guard.LINES, 0.30, -0.30) | {
    "styles": ["ten", "blades", "five"], "dark": [], "sight": 1.14, "rails": (0.20, -1.90),
    "slats": lambda w: escort.roof_slats(w, 0.510, 0.900, 1.165, 9, 0.30, 0.014),
    "extras": [escort.nose_badge(1.035, 0.110), escort.rails([(0.640, 0.045)], "chrome", 0.012)],
    "facts": lambda one: {},
}

if __name__ == "__main__":
    escort.main("manor", LINES)
