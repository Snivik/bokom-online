"""The van that brings parcels: the minivan with metal where its rear windows were, a black bumper behind and plain wheels."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import minivan  # noqa: E402

LINES = minivan.LINES | {"band_stuff": "paint", "blind": (1, 2), "gate_blind": True, "bumper_back": "plastic", "styles": ["steel", "cover", "steel"], "shown": (0.58, 0.58, 0.565),
    "inside": minivan.LINES["inside"] | {"rows": []}}

if __name__ == "__main__":
    car.main("van", LINES)
