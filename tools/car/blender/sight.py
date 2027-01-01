"""Where several photos of one thing were taken from, worked out together, and measuring on them afterwards.

    blender -b --factory-startup -P tools/car/blender/sight.py -- docs/cars/<id>/inside_points.json docs/cars/<id>/inside_cameras.json

One photo of a cabin shows too little of the body to be placed alone. But the same screw on three photos ties them together, and
the edges of windows and pillars, which the body already has, tie them all to the car. The first file holds what was read off
the photos, in their own dots:

    "photos"  name -> size, a guess where its eye is and what it looks at, a guess of its lens in dots, how far to trust it
    "points"  name -> photo -> dots. The same place on every photo that shows it.
    "lines"   photo -> line of the body -> places somewhere along it
    "apart"   [point, point, metres]: distances that are known, such as the length of a wiper blade

tools/car/models/<id>/known.py gives the lines of the body: lines() -> name -> places in metres, and may give pulls(points)
-> more that should be nought, such as how far a wiper is from the glass. The second file gets a camera for each photo and the
place of every point. Sight reads it for measuring.
"""
import importlib
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MANY = 10  # numbers of a camera: three for its turn, three for its place, the lens, how it bends lines, and its middle


def unit(v):
    return np.asarray(v, float) / np.linalg.norm(v)


def turned(v):
    a = np.linalg.norm(v) + 1e-12
    x, y, z = v / a
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def looking(eye, at):
    """The turn of a camera that stands at `eye` upright and looks at `at`."""
    ahead = unit(np.asarray(at, float) - eye)
    right = unit(np.cross(ahead, [0, 0, 1]))
    r = np.array([right, np.cross(ahead, right), ahead])
    a = np.arccos((np.trace(r) - 1) / 2)
    return a / (2 * np.sin(a)) * np.array([r[2, 1] - r[1, 2], r[0, 2] - r[2, 0], r[1, 0] - r[0, 1]])


def seen(camera, places, size):
    """Dots of a photo for places in metres."""
    s = (np.asarray(places, float) - camera[3:6]) @ turned(camera[:3]).T
    q = s[..., :2] / s[..., 2:]
    q = q * (1 + camera[7] * (q**2).sum(-1, keepdims=True))
    return q * np.exp(camera[6]) + np.array(size) / 2 + camera[8:10]


def least(wrong, x, rounds, step=1e-6, enough=1e-6, at_least=0):
    """Levenberg and Marquardt's way to the least sum of squares."""
    mu, r = 1e-2, wrong(x)
    best = r @ r
    for turn in range(rounds):
        slope = np.stack([(wrong(x + step * e) - r) / step for e in np.eye(len(x))], 1)
        a, g, gain = slope.T @ slope, slope.T @ r, None
        for _ in range(8):
            try:
                there = x + np.linalg.solve(a + mu * np.diag(np.diag(a) + 1e-6), -g)
            except np.linalg.LinAlgError:
                mu *= 4
                continue
            new = wrong(there)
            if new @ new < best:
                gain, x, r, best, mu = best - new @ new, there, new, new @ new, max(mu / 4, 1e-9)
                break
            mu *= 4
        if gain is None or (gain < enough * best and turn >= at_least):
            break
    return x, best


def beside(line, places):
    """How far dots lie from a line of dots, to its left or right."""
    a, b = line[:-1], line[1:]
    out = []
    for t in np.asarray(places, float):
        w = b - a
        u = np.clip(((t - a) * w).sum(1) / (w**2).sum(1), 0, 1)
        d = t - (a + w * u[:, None])
        k = (d**2).sum(1).argmin()
        n = np.array([-w[k, 1], w[k, 0]]) / np.linalg.norm(w[k])
        out.append(d[k] @ n if 0 < u[k] < 1 else np.linalg.norm(d[k]))
    return np.array(out)


def solve(told, body, pulls=lambda points: []):
    """Cameras and points, from what is in the first file."""
    photos, names = list(told["photos"]), list(told["points"])
    about = [told["photos"][p] for p in photos]
    sizes = [np.array(one["size"], float) for one in about]
    guess = np.concatenate([np.r_[looking(one["eye"], one["at"]), one["eye"], np.log(one.get("lens", 800.0)), 0, 0, 0] for one in about])
    dots = [(photos.index(p), i, np.array(uv, float)) for i, n in enumerate(names) for p, uv in told["points"][n].items()]
    which, what, uv = np.array([d[0] for d in dots]), np.array([d[1] for d in dots]), np.array([d[2] for d in dots])
    trust = np.array([one.get("trust", 1.0) for one in about])
    middle = np.array([one["at"] for one in about], float).mean(0)
    start = np.array([np.mean([about[photos.index(p)]["at"] for p in told["points"][n]], 0) for n in names])
    many = len(photos) * MANY

    def wrong(x, plain=False):
        cameras, points = x[:many].reshape(-1, MANY), x[many:].reshape(-1, 3)
        at_points = np.concatenate([(seen(cameras[k], points[what[which == k]], sizes[k]) - uv[which == k]).ravel() * (1 if plain else trust[k]) for k in range(len(photos))])
        at_lines = [beside(seen(cameras[photos.index(p)], body[line], sizes[photos.index(p)]), places) for p, them in told.get("lines", {}).items() for line, places in them.items()]
        at_lines = np.concatenate(at_lines) if at_lines else np.zeros(0)
        if plain:
            return at_points, at_lines
        cautious = [np.r_[c[7] / 0.05, (c[6] - np.log(one.get("lens", 800.0))) / 0.25, c[8:10] / 4] for c, one in zip(cameras, about)]
        where = dict(zip(names, points))
        rulers = [(np.linalg.norm(where[a] - where[b]) - far) / 0.0015 for a, b, far in told.get("apart", [])]
        near = (points - middle).ravel() / 4.0  # so that a point seen only once does not run away
        soft = lambda r, much: r / np.sqrt(np.sqrt(1 + (r / much) ** 2))
        return np.r_[soft(at_points, 4), soft(at_lines, 6) * 0.4, np.concatenate(cautious), rulers, pulls(where), near * 0.05]

    # Straight from the guesses first, with every point somewhere in front of the cameras; then all together
    x, best = least(wrong, np.r_[guess, start.ravel()], 200, enough=1e-5, at_least=15)
    at_points, at_lines = wrong(x, True)
    print(f"SIGHT points {np.sqrt((at_points**2).mean()):.2f} dots, lines {np.sqrt((at_lines**2).mean()) if len(at_lines) else 0:.2f} dots off")
    k0 = 0
    worst = {}
    for k in range(len(photos)):
        those = np.flatnonzero(which == k)
        for i, far in zip(those, np.hypot(*at_points[k0 : k0 + 2 * len(those)].reshape(-1, 2).T)):
            worst.setdefault(names[what[i]], {})[photos[k]] = round(float(far), 1)
        k0 += 2 * len(those)
    for name, those in sorted(worst.items(), key=lambda one: -max(one[1].values()))[:8]:
        print("SIGHT worst", name, those)
    cameras = {p: {"size": about[k]["size"], "camera": x[k * MANY : (k + 1) * MANY].round(6).tolist()} for k, p in enumerate(photos)}
    return {"photos": cameras, "points": {n: v.round(5).tolist() for n, v in zip(names, x[many:].reshape(-1, 3))}}


class Sight:
    """Measuring on photos whose cameras are known. Dots of the photos in, metres in the car out."""

    def __init__(self, file):
        told = json.load(open(file))
        self.cameras = {p: np.array(one["camera"]) for p, one in told["photos"].items()}
        self.sizes = {p: one["size"] for p, one in told["photos"].items()}
        self.points = {n: np.array(v) for n, v in told["points"].items()}

    def seen(self, photo, places):
        return seen(self.cameras[photo], places, self.sizes[photo])

    def rays(self, photo, dots):
        c = self.cameras[photo]
        bent = (np.atleast_2d(np.array(dots, float)) - np.array(self.sizes[photo]) / 2 - c[8:10]) / np.exp(c[6])
        q = bent.copy()
        for _ in range(15):
            q = bent / (1 + c[7] * (q**2).sum(1, keepdims=True))
        d = np.c_[q, np.ones(len(q))] @ turned(c[:3])
        return c[3:6], d / np.linalg.norm(d, axis=1)[:, None]

    def on(self, photo, dots, axis, value):
        """Places known to lie in a plane, such as a front face: `axis` is x, y or z."""
        eye, way = self.rays(photo, dots)
        k = "xyz".index(axis)
        return eye + way * ((value - eye[k]) / way[:, k])[:, None]

    def meet(self, **dots):
        """One place seen on several photos, and by how many dots each of them disagrees."""
        a, b = np.zeros((3, 3)), np.zeros(3)
        for photo, uv in dots.items():
            eye, way = self.rays(photo, uv)
            m = np.eye(3) - np.outer(way[0], way[0])
            a, b = a + m, b + m @ eye
        place = np.linalg.solve(a, b)
        return place, [round(float(np.hypot(*(self.seen(p, place) - uv))), 1) for p, uv in dots.items()]

    def along(self, photo, line, other, its_line, step=8):
        """A curve seen on two photos: each place of the first, found on the second where its ray crosses the curve there."""
        line, its_line = np.array(line, float), np.array(its_line, float)
        far = np.r_[0, np.cumsum(np.hypot(*np.diff(line, axis=0).T))]
        t = np.arange(0, far[-1] + 1e-6, step)
        out = []
        for uv in np.c_[np.interp(t, far, line[:, 0]), np.interp(t, far, line[:, 1])]:
            eye, way = self.rays(photo, uv)
            s = np.linspace(0.2, 2.0, 600)
            track, best = self.seen(other, eye + way[0] * s[:, None]), None
            for u, v in zip(its_line[:-1], its_line[1:]):
                w = v - u
                f = (track - u) @ (np.array([-w[1], w[0]]) / np.hypot(*w))
                for i in np.flatnonzero(f[:-1] * f[1:] <= 0):
                    h = f[i] / (f[i] - f[i + 1])
                    if -0.02 <= (track[i] + (track[i + 1] - track[i]) * h - u) @ w / (w @ w) <= 1.02:
                        best = eye + way[0] * (s[i] + (s[i + 1] - s[i]) * h)
            if best is not None:
                out.append(best)
        return np.array(out)

    def through(self, photo):
        """What kit.through wants to know to render as this photo was taken: place, turn, lens and shift."""
        c, wide = self.cameras[photo], self.sizes[photo][0]
        return {"place": c[3:6], "turn": turned(c[:3]), "lens": float(np.exp(c[6])) / wide, "shift": c[9] / wide}


if __name__ == "__main__":
    file, out = sys.argv[sys.argv.index("--") + 1 :][:2]
    model = os.path.join(HERE, "..", "models", os.path.basename(os.path.dirname(os.path.abspath(file))))
    sys.path[:0] = [HERE, model]
    known = importlib.import_module("known")
    found = solve(json.load(open(file)), known.lines(), getattr(known, "pulls", lambda points: []))
    with open(out, "w") as f:
        f.write('{\n\t"photos": {\n' + ",\n".join(f"\t\t{json.dumps(p)}: {json.dumps(one)}" for p, one in found["photos"].items()) + '\n\t},\n\t"points": {\n' + ",\n".join(f"\t\t{json.dumps(p)}: {json.dumps(one)}" for p, one in found["points"].items()) + "\n\t}\n}\n")
