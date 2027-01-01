"""The patrol car that leads a motorcade: the saloon with lamps on its roof, two small beams before its nose and the livery of Кряква, a service that does not exist."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import escort  # noqa: E402
import saloon  # noqa: E402

BAR = -0.02
LINES = saloon.LINES | {
    "styles": ["steel", "ten", "steel"], "shown": (0.60, 0.60, 0.585), "fin": False, "bumper_back": "plastic",
    "extras": [escort.beams([(0.545, 0.92, 0.075), (0.385, 1.10, 0.085)], (0.34, 0.31, 0.62), 0.065), escort.roof_bar(BAR),
        escort.livery((0.560, 0.545, 0.360), (0.560, 0.720), -0.87, -0.50, 1.62, 0.425, behind="ring")],
    "facts": lambda one: escort.flashing(*escort.bar_lamps(one, BAR)),
}

if __name__ == "__main__":
    escort.main("patrol", LINES)
