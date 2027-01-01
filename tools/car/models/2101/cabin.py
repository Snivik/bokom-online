"""The lines and measures that the parts of the inside share, as skeleton.py does it for the outside.

Metres, the nose along +Y, right is +X, the driver sits on the left, at -X. Found from seven photos of the inside, whose
cameras were worked out together from 60 places seen on several of them, and tied to the finished body by the bars of
the quarter windows, the edge of the windscreen and the wiper blades, which are 330 mm long. Places seen on three photos
agree within 3 mm. What was guessed says so.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import kit  # noqa: E402
from skeleton import Skeleton  # noqa: E402

MM = 0.001
CAR = Skeleton()

# --- Dashboard ----------------------------------------------------------------------------------------------
# The soft top falls from the windscreen to a step that runs straight across the car. Below the step lies the pad with
# its pressed ribs, then the fluted strip, then a black lip.
STEP = np.array([0.645, 0.911])  # y and z of the step's upper edge
REAR = np.array([0.030, 0.0008])  # so far before and below the edge of the windscreen's rubber the top ends
PAD = [(0.652, 0.9045), (0.6395, 0.9035), (0.6000, 0.8850), (0.5900, 0.8700), (0.6030, 0.8420), (0.6400, 0.8335)]  # its section
PAD_ROUND = [0.0, 0.002, 0.013, 0.012, 0.007, 0.0]
END = 0.662  # x of its ends
STRIP = {"y": 0.6345, "lean": 0.0055, "low": 0.7795, "high": 0.8325, "end": [0.676, 0.642]}  # x of its ends below and above
LIP = 0.7560  # z of the lower edge of the black lip under it
RIBS = [-0.487, -0.118, 0.043]  # the later car has few; p035
LID = {"x": [0.224, 0.548], "rib": 0.386}  # the glovebox. Its right end is hidden on the photos, so from a loose lid
VENTS = [(-0.088, 0.698), (0.096, 0.695)]
VENT_R = 0.0415

# The hood over the dials, and the chromed frame in it
HOOD = {"middle": -0.301, "half": 0.144, "low": 0.8335, "side": 0.979, "top": 0.993, "front": 0.597, "falls": 0.32, "round": 0.026, "rim": 0.0125}
DIAL_FOOT, DIAL_LEAN = np.array([-0.3005, 0.606, 0.864]), 15.0  # the middle of the frame's lower edge, and how far it leans back

# On the strip, from left to right: x from and to
BLANK = (-0.604, 0.0175)  # the round blank: middle and radius
KEYS = (-0.5665, -0.4925)
PLATE = (-0.2250, -0.0940)  # where a radio would be
LENS = (-0.0880, -0.0600)
HEATER = (-0.0560, 0.0580)
ASH = (0.0790, 0.1905)
FIELD = (0.7835, 0.8245)  # z of all these fields

# --- Column and wheel ---------------------------------------------------------------------------------------
WHEEL = {"middle": np.array([-0.296, 0.362, 0.943]), "lean": 33.0, "radius": 0.193, "ring": 0.125, "ring_ahead": -0.018}

# --- On the floor -------------------------------------------------------------------------------------------
GEAR = {"foot": np.array([0.042, 0.566, 0.477]), "knob": np.array([-0.080, 0.397, 0.745]), "boot": 0.0595}
TUNNEL = [(0.92, 0.585), (0.75, 0.535), (0.566, 0.477), (0.40, 0.440), (0.15, 0.418), (-0.20, 0.408), (-0.62, 0.410)]  # its crest. Behind the lever it is a guess
BRAKE_TIP = np.array([-0.003, 0.315, 0.635])


def screen_foot(x):
    """The lower edge of the windscreen's rubber."""
    n = CAR.n["screen"]
    foot, top = np.array(n["foot"]), np.array(n["top"])
    t = -n["bend"][0] * (np.abs(x) / n["corners"][0])**2
    return np.stack([foot[0] + (top[0] - foot[0]) * t - n["sweep"] * np.asarray(x)**2, foot[1] + (top[1] - foot[1]) * t], -1)


def dash_rear(x):
    """Where the soft top ends under the windscreen: y and z."""
    return screen_foot(x) - REAR


def dash_top(x, y):
    """Height of the soft top. Between step and windscreen it swells a little."""
    rear = dash_rear(x)
    v = (np.asarray(y, float) - STEP[0]) / np.maximum(rear[..., 0] - STEP[0], 0.012)
    return STEP[1] + (rear[..., 1] - STEP[1]) * v + 4 * 0.0035 * np.clip(v, 0, 1) * (1 - np.clip(v, 0, 1))


def soft(at, stations):
    """A value along the car that runs evenly through its stations, without swinging out between them."""
    y, z = np.array(sorted(stations), float).T
    slope = np.gradient(z, y)
    k = np.clip(np.searchsorted(y, at) - 1, 0, len(y) - 2)
    h, t = y[k + 1] - y[k], np.clip((np.asarray(at, float) - y[k]) / (y[k + 1] - y[k]), 0, 1)
    return (1 + 2 * t) * (1 - t)**2 * z[k] + t * (1 - t)**2 * h * slope[k] + t * t * (3 - 2 * t) * z[k + 1] + t * t * (t - 1) * h * slope[k + 1]


def tunnel(y):
    """Height of the hump over gearbox and shaft."""
    return soft(y, TUNNEL)


def dial_frame():
    """Where the directions of the dials point: right, up along the face, and out of it towards the driver."""
    a = np.radians(DIAL_LEAN)
    return np.array([[1, 0, 0], [0, np.sin(a), np.cos(a)], [0, -np.cos(a), np.sin(a)]])


def placed(made, at, axes):
    """Put an object that was built round its own zero into the car. `axes` has as rows where its X, Y and Z point."""
    a, at = np.asarray(axes, float), np.asarray(at, float)
    if np.linalg.det(a) < 0:
        raise ValueError(f"{made.name}: these axes are left-handed, which turns it inside out")
    made.matrix_world = kit.Matrix([[*a[:, k], at[k]] for k in range(3)] + [[0, 0, 0, 1]])
    return made


def wheel_frame():
    """Where the steering wheel's own directions point: right, up along the wheel, and out of it towards the driver."""
    a = np.radians(WHEEL["lean"])
    return np.array([[1, 0, 0], [0, np.sin(a), np.cos(a)], [0, -np.cos(a), np.sin(a)]])
