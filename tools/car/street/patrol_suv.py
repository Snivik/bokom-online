"""The patrol car for deep snow: the guards' box as it left the factory, in white, with the lamps and the livery of patrol.py."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import escort  # noqa: E402
import guard  # noqa: E402

BAR = 0.10
LINES = guard.LINES | {
    "pane_stuff": "glass", "rear_stuff": "glass", "styles": ["steel", "five", "steel"], "dark": ["five"], "shown": (0.60, 0.60, 0.585), "fin": False, "plate_front": (0, 0.690),
    "slats": lambda w: escort.roof_slats(w, 0.510, 0.900, 1.165, 7, 0.30, 0.016),
    "extras": [escort.nose_badge(1.035, 0.110), escort.spare(1.03), escort.roof_bar(BAR), escort.livery((0.690, 0.910), -0.84, -0.47, 1.66, None, 0.175, 0.56)],
    "facts": lambda one: escort.flashing(*escort.bar_lamps(one, BAR)),
}

if __name__ == "__main__":
    escort.main("patrol_suv", LINES)
