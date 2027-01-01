"""The patrol car for deep snow: the crossover with the same lamps and livery as patrol.py."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import crossover  # noqa: E402
import escort  # noqa: E402

BAR = -0.10
LINES = crossover.LINES | {
    "styles": ["steel", "five", "steel"], "dark": ["five"], "shown": (0.60, 0.60, 0.585), "fin": False, "rails": None,
    "extras": [escort.beams([(0.690, 0.94, 0.085), (0.480, 1.16, 0.095)], (0.36, 0.40, 0.78), 0.070), escort.roof_bar(BAR),
        escort.livery((0.530, 0.650, 0.400), (0.665, 0.835), -0.84, -0.46, 1.52, 0.560, 0.105)],
    "facts": lambda one: escort.flashing(*escort.bar_lamps(one, BAR)),
}

if __name__ == "__main__":
    escort.main("patrol_suv", LINES)
