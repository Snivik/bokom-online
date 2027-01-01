"""The big saloon of somebody important, but not that important: the limousine without its middle."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import escort  # noqa: E402
import limousine  # noqa: E402

whole = {key: one for key, one in limousine.LINES.items() if key != "more_doors"}
whole["panes"] = [whole["panes"][0], whole["panes"][2]]
LINES = escort.stretched(whole, -0.62, 0.05) | {
    "sight": 1.25, "styles": ["ten", "cover", "blades"],
    "extras": [escort.gable(0.335, 0.490, 0.850, 1.045), escort.curtains((1, )), escort.rails([(0.345, 0.030)], "chrome", 0.010), escort.rails([(0.905, 0.016)], "chrome", 0.006), escort.beacon(-0.42, 0.40)],
    "facts": lambda one: escort.flashing(escort.beacon_lamp(one, -0.42, 0.40)),
}

if __name__ == "__main__":
    escort.main("chief", LINES)
