"""Somebody at the wheel: how a body sits in a car, and what its hands hold.

    PLACES says where things are in the car the body was fitted to, the Öre: metres of the model, nose along +Y.
"""
import os

import numpy as np

from human import FINGERS, Human, about, unit
from pose import Pose

KEPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "reference", "cars", "people", "clothes")  # simulated cloth, not in git
TALL = 1.78
MAN = {f"hands/{side}-hand-{what}-incr": much for side in "lr" for what, much in (("scale", 0.35), ("fingers-diameter", 0.45), ("fingers-length", 0.25))}  # hands that have held a spanner
EYE = np.array([-0.330, -0.154, 1.140])  # where the game looks from
HIP = np.array([-0.330, -0.070, 0.512])  # between the hip joints
WHEEL = {"middle": np.array([-0.296, 0.362, 0.943]), "lean": 33.0, "radius": 0.193, "tube": 0.0153}
KNOB = np.array([-0.080, 0.397, 0.745])
FEET = {"l": np.array([-0.450, 0.680, 0.400]), "r": np.array([-0.185, 0.625, 0.415])}  # ankles
KNEES = {"l": np.array([-0.60, 0.30, 1.30]), "r": np.array([-0.22, 0.30, 1.30])}
LEVER = np.array([0.042, 0.566, 0.495])  # what the gear lever turns about
BRAKE = np.array([[-0.003, 0.030, 0.452], [-0.003, 0.315, 0.635]])  # foot and tip of the handbrake
SEAT = np.array([0.205, -0.290, 0.985])  # on top of the passenger's backrest
GRIP = {"l": 170, "r": 10}  # degrees on the rim
ANKLES = {"rest": FEET["l"], "clutch": np.array([-0.400, 0.655, 0.445]), "gas": FEET["r"], "brake": np.array([-0.275, 0.645, 0.450])}
RIGHT = np.array([1.0, 0, 0])


def wheel_axes():
    a = np.radians(WHEEL["lean"])
    return RIGHT, np.array([0, np.sin(a), np.cos(a)]), np.array([0, -np.cos(a), np.sin(a)])


def rim(angle):
    """A place on the rim, counted from three o'clock upwards in degrees, with the ways out from the hub, along the rim and to the driver."""
    right, up, out = wheel_axes()
    a = np.radians(angle)
    away = right * np.cos(a) + up * np.sin(a)
    return WHEEL["middle"] + away * WHEEL["radius"], away, up * np.cos(a) - right * np.sin(a), out


def in_rim(points):
    """How far places are from the skin of the rim, below 0 inside it."""
    _, _, out = wheel_axes()
    far = points - WHEEL["middle"]
    high = far @ out
    flat = np.linalg.norm(far - high[:, None] * out, axis=1)
    return np.hypot(flat - WHEEL["radius"], high) - WHEEL["tube"]


def sitting(human=None):
    human = human or Human(MAN, tall=TALL)
    pose = Pose(human)
    hips = (human.joints["thigh_l"][0] + human.joints["thigh_r"][0]) / 2
    pose.head["Root"] = HIP - hips
    pose.settle()
    pose.bend("pelvis", RIGHT, 27)
    pose.head["Root"] += HIP - (pose.head["thigh_l"] + pose.head["thigh_r"]) / 2
    pose.settle()
    for bone, by in (("spine_01", 1), ("spine_02", -4), ("spine_03", -8), ("neck_01", -12), ("head", -4)):
        pose.bend(bone, RIGHT, by)
    for side, sign in (("l", 1), ("r", -1)):
        pose.reach("thigh_" + side, "calf_" + side, "foot_" + side, FEET[side], KNEES[side])
        pose.set("foot_" + side, about(RIGHT, np.radians(38 if side == "r" else 30)) @ about((0, 0, 1), np.radians(12 * sign)))
        pose.bend("clavicle_" + side, (0, 0, 1), sign * -13)  # shoulders come forward
        pose.bend("clavicle_" + side, (0, 1, 0), sign * 3)
    return pose


def hold_wheel(pose, side, angle, tilt=30.0, roll=0.0):
    """A hand on the rim. `tilt`: how far the back of the hand comes round to the driver. `roll`: degrees that it has rolled round
    the rim since, as it does where the arm comes from above or below."""
    at, away, along, out = rim(angle)
    a = np.radians(tilt)
    up = along if side == "r" else -along
    ahead = -out * np.cos(a) + away * np.sin(a) * 0.5 + up * 0.42  # the rim runs slantwise through the palm, or the wrist would be bent
    palm = -away * np.cos(a) - out * np.sin(a)
    rolled = about(along, np.radians(roll))
    ahead, palm = rolled @ ahead, rolled @ palm
    short = pose.grip(side, at, ahead, palm, elbow_of(pose, side), deep=0.0265, along=0.80)
    pose.close(side, in_rim, soft=0.0020)
    pose.lay_thumb(side, in_rim, up * 0.85 + rolled @ (-away * 0.5 - out * 0.1))
    return short


def elbow_of(pose, side):
    return pose.head["upperarm_" + side] + np.array([-0.30 if side == "l" else 0.30, 0.05, -0.60])


def hold_knob(pose):
    """The palm lies on the knob from above, the fingers hang over its far side."""
    lever = unit(KNOB - LEVER)
    ahead = np.array([0.10, 0.90, -0.10])
    ball = lambda points: np.linalg.norm(points - KNOB, axis=1) - 0.0232
    short = pose.grip("r", KNOB, ahead - lever * (ahead @ lever) - lever * 0.30, -lever, elbow_of(pose, "r"), deep=0.034, along=0.78)
    pose.close("r", ball, start=(18, 12, 8), most=(40, 52, 36), spread={"index": 3, "ring": -3, "pinky": -5})
    pose.finger("r", "thumb", (8, 14, 26), 0)
    return short


def hold_brake(pose, up=0.0):
    """The fingers go round the grip from above, the thumb lies by the button."""
    way = unit(BRAKE[1] - BRAKE[0])
    at = BRAKE[1] - way * 0.072
    down = np.cross(way, RIGHT) if np.cross(way, RIGHT)[2] < 0 else np.cross(RIGHT, way)

    def grip(points):
        far = points - at
        return np.linalg.norm(far - way * (far @ way)[:, None], axis=1) - 0.0125
    short = pose.grip("r", at, RIGHT * 0.86 + way * 0.42 + down * 0.30, down - RIGHT * 0.25, elbow_of(pose, "r"), deep=0.0255, along=0.80)
    pose.close("r", grip)
    pose.finger("r", "thumb", (16, 6, 16), 0)
    return short


def hold_seat(pose):
    """Looking back: the hand lies on the passenger's backrest, its fingers over the far edge."""
    for bone, by, lean in (("spine_01", -9, 3), ("spine_02", -13, 4), ("spine_03", -15, 5)):
        pose.bend(bone, (0, 0, 1), by)
        pose.bend(bone, (0, 1, 0), lean)
    pose.bend("clavicle_r", (0, 1, 0), -8)
    short = pose.grip("r", SEAT, (0.62, -0.78, -0.06), (0.05, -0.10, -1.0), pose.head["upperarm_r"] + np.array([0.5, 0.2, -0.35]), deep=0.016, along=0.80)
    for name, more in (("index", 0), ("middle", 3), ("ring", 5), ("pinky", 4)):
        pose.finger("r", name, (16 + more, 22 + more, 12), {"index": 4, "ring": -4, "pinky": -9}.get(name, 0))
    pose.finger("r", "thumb", (4, 6, 8), 0)
    return short


def drive():
    pose = sitting()
    told = [hold_wheel(pose, side, angle) for side, angle in GRIP.items()]
    say(pose, "wheel", told)
    return pose


def with_hand(what):
    pose = drive()
    say(pose, what.__name__, [what(pose)], "r")
    return pose


def say(pose, name, short, sides="lr"):
    for side, far in zip(sides, short):
        print("HOLD", name, side, "short by %d mm, wrist twisted by %d" % (far * 1000, np.degrees(pose.twist[side])), {n: tuple(int(a) for a in pose.curl[side, n][:3]) for n in FINGERS})
