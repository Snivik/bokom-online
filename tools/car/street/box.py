"""The guards' and the patrol's box, as it is sold to people with a dacha: nothing to ram with, no lamps, no duck on the spare wheel. In all colours, and now and then black."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import escort  # noqa: E402
import patrol_suv  # noqa: E402

LINES = {key: one for key, one in patrol_suv.LINES.items() if key not in ("fin", "dark")} | {
    "styles": ["steel", "five", "blades"], "shown": (0.38, 0.33, 0.25), "extras": [escort.nose_badge(1.035, 0.110), escort.spare(1.03, duck=False)], "facts": lambda one: {},
}

if __name__ == "__main__":
    escort.main("box", LINES)
