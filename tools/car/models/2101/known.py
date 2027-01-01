"""Lines of the body that photos of the inside show too. tools/car/blender/sight.py finds the cameras with them."""
import numpy as np

import factory as f
import trim

OTHER = np.array([-1, 1, 1])


def lines():
    chart, sides, radii, _ = trim.screen("screen")
    day = f.ring(sides, radii, 0.024, step=0.02)
    bar = np.linspace(*trim.LINES["bar_front"][[0, -1]], 30)
    ring = f.ring(*trim.window("window_front")[:2], 0.008, step=0.02)
    window = trim.side(np.r_[ring, ring[:1]], -trim.DEEP)
    return {"screen": chart(np.r_[day, day[:1]]), "bar_l": bar * OTHER, "bar_r": bar, "win_l": window * OTHER, "win_r": window}


def pulls(points):
    """The ends of the wiper blades lie 17 mm before the glass."""
    n = trim.CAR.n["screen"]
    out = []
    for name in ("wip_ll", "wip_lr", "wip_rl", "wip_rr"):
        x, y, z = points[name]
        glass = n["foot"][0] + (n["top"][0] - n["foot"][0]) / (n["top"][1] - n["foot"][1]) * (z - n["foot"][1]) - n["sweep"] * x**2
        out.append((y - glass - 0.017) / 0.006)
    return out
