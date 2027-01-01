"""Lads who stand around a fire at the roadside: one warms his hands, one is on the phone, one blows into his fists.

    blender -b --factory-startup -P tools/car/people/lads.py -- <folder> [triangles] [which]

Writes lad_hands, lad_phone and lad_fists (.gltf and .bin), dressed like the drivers of figure.py, feet at 0, looking ahead.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "blender"), HERE]
import figure  # noqa: E402
import kit  # noqa: E402
import seated  # noqa: E402
import skinned  # noqa: E402
from human import Human, about, unit  # noqa: E402
from pose import Pose  # noqa: E402

UP, RIGHT, AHEAD = np.array([0, 0, 1.0]), np.array([1.0, 0, 0]), np.array([0, 1.0, 0])
BOOT = (0.020, 0.019, 0.018)


def standing(lean=0.0, wide=0.13, aside=0.0, apart=8.0):
    """On both feet, knees a little soft, shoulders up against the cold."""
    pose = Pose(Human(seated.MAN, tall=1.79))
    h = pose.h
    ankle = {side: h.joints["foot_" + side][0].copy() for side in "lr"}
    pose.head["Root"] = pose.head["Root"] + np.array([aside, -0.01, -0.018])
    pose.settle()
    pose.bend("spine_01", RIGHT, -lean)
    pose.bend("spine_03", RIGHT, -lean * 0.8)
    pose.bend("neck_01", RIGHT, -4)
    for side, sign in (("l", -1), ("r", 1)):
        to = np.array([sign * wide, ankle[side][1] + (0.05 if side == "l" else -0.03), ankle[side][2]])
        pose.reach("thigh_" + side, "calf_" + side, "foot_" + side, to, to + np.array([sign * 0.12, 1.0, 0.5]))
        pose.set("foot_" + side, about(UP, np.radians(-sign * apart)))
        pose.bend("clavicle_" + side, AHEAD, -sign * 5)  # shoulders up
    return pose


def hang(pose, side, sign):
    """An arm hangs beside the body."""
    from_ = pose.head["upperarm_" + side]
    pose.grip(side, from_ + np.array([sign * 0.10, 0.10, -0.60]), (sign * 0.05, 0.25, -1.0), (-sign * 1.0, 0.1, 0), from_ + np.array([sign * 0.35, -0.5, -0.3]))
    curl(pose, side, 24)


def curl(pose, side, much):
    for k, name in enumerate(("index", "middle", "ring", "pinky")):
        pose.finger(side, name, (much + 3 * k, much * 1.1 + 3 * k, much * 0.6), {"index": 3, "ring": -3, "pinky": -6}.get(name, 0))
    pose.finger(side, "thumb", (10, 12, 14), 0)


def hands():
    pose = standing(lean=7)
    for side, sign in (("l", -1), ("r", 1)):
        shoulder = pose.head["upperarm_" + side]
        pose.grip(side, (sign * 0.15, 0.47, 1.10 + 0.03 * sign), (-sign * 0.18, 1.0, 0.28), (-sign * 0.15, 0.30, -1.0), shoulder + np.array([sign * 0.45, -0.2, -0.6]))
        curl(pose, side, 9)
    return pose


def phone():
    pose = standing(lean=1, aside=0.035, apart=14)
    head = pose.head["head"]
    for bone in ("neck_01", "head"):
        pose.bend(bone, AHEAD, 6)
        pose.bend(bone, UP, -9)
    pose.grip("r", head + np.array([0.115, 0.045, 0.045]), (-0.05, 0.30, 1.0), (-1.0, 0.25, 0.1), pose.head["upperarm_r"] + np.array([0.45, 0.35, -0.6]))
    curl(pose, "r", 42)
    hang(pose, "l", -1)
    return pose


def fists():
    pose = standing(lean=4, wide=0.11)
    pose.bend("head", RIGHT, -9)
    mouth = pose.head["head"] + np.array([0, 0.155, 0.0])
    for side, sign in (("l", -1), ("r", 1)):
        pose.grip(side, mouth + np.array([sign * 0.028, 0.005, -0.050]), (-sign * 0.25, 0.30, 1.0), (-sign * 1.0, 0.15, 0.1), pose.head["upperarm_" + side] + np.array([sign * 0.35, 0.25, -0.7]))
        curl(pose, side, 62)
    return pose


def outwards(points, faces):
    normal = np.zeros_like(points)
    for k in range(4):
        np.add.at(normal, faces[:, k], np.cross(points[faces[:, (k + 1) % 4]] - points[faces[:, k]], points[faces[:, k - 1]] - points[faces[:, k]]))
    return unit(normal)


def winter(pose):
    """Makes a tracksuit into winter clothes: a padded jacket, quilted across body and sleeves, and wide trousers."""
    def padded(name, points, faces):
        out = outwards(points, faces)
        if name == "trousers":
            low = np.clip((points[:, 2] - 0.10) / 0.5, 0, 1)
            return points + out * (0.014 + 0.010 * np.sin(np.pi * low))[:, None]
        # Metres along the nearest of spine and arms: there the seams run round
        bones = [(pose.head["pelvis"], pose.head["neck_01"])]
        for side in "lr":
            bones += [(pose.head["upperarm_" + side], pose.head["lowerarm_" + side]), (pose.head["lowerarm_" + side], pose.head["hand_" + side])]
        near, along = np.full(len(points), np.inf), np.zeros(len(points))
        for k, (a, b) in enumerate(bones):
            t = np.clip((points - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
            far = np.linalg.norm(points - a - t[:, None] * (b - a), axis=1) * (0.55 if k == 0 else 1.0)  # a body is wider than an arm
            near, along = np.where(far < near, far, near), np.where(far < near, t * np.linalg.norm(b - a), along)
        hem = points[:, 2].min()
        long = np.clip(1 - (points[:, 2] - hem) / 0.16, 0, 1) ** 1.5 * (np.hypot(points[:, 0] - pose.head["pelvis"][0], points[:, 1] - pose.head["pelvis"][1]) < 0.30)
        points = points - UP * (long * 0.085)[:, None]  # down over the belt
        roll = np.abs(np.sin(np.pi * along / 0.085)) ** 0.55
        edge = np.clip((points[:, 2] - points[:, 2].min()) / 0.03, 0, 1)
        return points + out * ((0.010 + 0.022 * roll) * (0.35 + 0.65 * edge))[:, None]
    return padded


def turning(pose, pieces):
    """Writes into the fourth part of each colour how far a point goes along when the head turns: all of the hat, none of the clothes."""
    h, now = pose.h, pose.points()
    head = h.weights["head"] + 0.45 * h.weights["neck_01"]
    some = np.unique(h.faces[h.groups["body"]])
    told = []
    for paint, p, out, tri, colour in pieces:
        share = np.full(len(p), float(paint == "wool"))
        if paint == "skin":
            share = np.concatenate([head[some[np.argmin(((part[:, None] - now[some][None]) ** 2).sum(2), axis=1)]] for part in np.array_split(p, len(p) // 200 + 1)])
        told.append((paint, p, out, tri, np.c_[colour, share]))
    return told


def boots(pose):
    h, now = pose.h, pose.points()
    faces = h.faces[h.groups["body"]]
    foot = sum(h.weights[one + side] for one in ("foot_", "ball_") for side in "lr")
    low = h.points[:, 2] < 0.17
    points, made_of, _ = figure.cut_out(now, faces, ((foot[faces] > 0.02) | low[faces]).all(1))
    points = points + outwards(points, made_of) * 0.013
    points[:, 2] = np.maximum(points[:, 2], 0.0)
    p, out, tri = figure.arrays(figure.lighter("boots", points, made_of, 700))
    return ("skin", p, out, tri, np.tile(BOOT, (len(p), 1)))


if __name__ == "__main__":
    folder, most, which = kit.arguments("game/car/models/people", "16000", "hands,phone,fists")
    for name in which.split(","):
        kit.fresh()
        pose = {"hands": hands, "phone": phone, "fists": fists}[name]()
        pieces, middle = figure.dressed(pose, int(most), standing=True, padded=winter(pose))
        pieces.append(boots(pose))
        if name == "phone":
            a = pose.head["head"] + np.array([0.100, 0.055, 0.045])
            made = kit.thing("phone", [(a + np.array([x * 0.004, y * 0.036, z * 0.078]) @ np.eye(3)).tolist() for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], smooth=None)
            p, out, tri = figure.arrays(made)
            pieces.append(("skin", p, out, tri, np.tile((0.02, 0.02, 0.022), (len(p), 1))))
        many = figure.write(turning(pose, pieces), folder, "lad_" + name, 0.0)
        print("LAD", name, many, "triangles, eyes", np.round(skinned.to_game(middle), 3), "neck", np.round(skinned.to_game(pose.head["neck_01"]), 3))
