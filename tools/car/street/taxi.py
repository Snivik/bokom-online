"""The taxi: the saloon in yellow, with a lit sign on its roof and squares along its doors. No firm's name on it."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import numpy as np  # noqa: E402
import saloon  # noqa: E402
from street import block, deeper, lift, sheet  # noqa: E402


def sign(one, bag, fine):
    """A lamp of its own kind: two planks again, the lit one on a black one."""
    top = lift(one.skin, car.TOP, [(0.0, -0.02)])[0]
    block(bag, (0.62, 0.13, 0.03), top + [0, 0, 0.012], "black", 0.01, fine=fine)
    block(bag, (0.52, 0.10, 0.085), top + [0, 0, 0.068], "sign", 0.022, swell=lambda p: np.stack([p[:, 0], p[:, 1] * (1 - 0.3 * (p[:, 2] > 0)), p[:, 2]], 1), fine=fine)


def squares(one, bag, fine):
    if not fine:
        return
    size, half = 0.055, car.Bag()
    line = car.curve(*one.p["crease"])
    for i in range(34):
        y = 0.86 - i * size
        if any(abs(y - size / 2 - at) < size / 2 + 0.006 for at in (one.p["door_mid"][0][0], )):
            continue
        z = float(line(y - size / 2)) - 0.13 - (i % 2) * size
        if y - size < -0.95:
            break
        corners = [one.wrap.s(*q) for q in ((y, z), (y - size, z), (y - size, z + size), (y, z + size))]
        sheet(half, deeper(one.skin, -0.002), one.wrap, corners, "ink", gap=0, hem=0, cell=0.3, turn=40, sag=0.01)
    bag.take(half.mirror())


LINES = saloon.LINES | {"extras": [sign, squares], "fin": False, "styles": ["cover", "five", "ten"], "shown": (0.80, 0.44, 0.006)}

if __name__ == "__main__":
    car.main("taxi", LINES)
