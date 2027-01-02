"""The limousine on its day off: without the blue bucket. Somebody has hired it for a wedding."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import escort  # noqa: E402
import limousine  # noqa: E402

LINES = limousine.LINES | {"extras": limousine.LINES["extras"][:-1], "facts": lambda one: {}}  # the last one is the bucket

if __name__ == "__main__":
    escort.main("long_car", LINES)
