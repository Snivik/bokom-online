"""The saloon that the patrol drives, as everybody else buys it: no board, no letters, no lamps on the roof. Goes along in the ordinary traffic."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import escort  # noqa: E402
import patrol  # noqa: E402

LINES = {key: one for key, one in patrol.LINES.items() if key != "fin"} | {
    "styles": ["steel", "cover", "ten"], "shown": (0.045, 0.065, 0.050), "extras": [escort.nose_badge(0.635, 0.078)], "facts": lambda one: {},
}

if __name__ == "__main__":
    escort.main("square", LINES)
