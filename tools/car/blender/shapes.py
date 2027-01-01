"""Shapes for the small things of a car, for every car: turned on a lathe, dragged along a line, laid between outlines.

The machines of factory.py come first, since they refuse what nobody could make. This is for what is cast or turned in
one piece and has more than one section: a lamp's bowl, a handle, the end of a bumper.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

bpy, bmesh = kit.bpy, kit.bmesh


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


class Metal:
    """Where the painted metal is. Every part that sits on it asks here instead of carrying its own numbers. `outside`
    says how many metres a place lies outside of it, on the right side of the car."""

    def __init__(self, outside):
        self.outside = outside

    def along(self, start, way):
        """From places outside along a direction until the metal is met."""
        places, way = np.array(start, float), np.asarray(way, float)
        for _ in range(200):
            step = np.clip(self.outside(places), -0.03, 0.03)
            places = places + way * step[:, None] * 0.7
            if np.abs(step).max() < 2e-7:
                break
        return places

    def front(self, x, z):
        x, z = np.broadcast_arrays(np.atleast_1d(np.asarray(x, float)), z)
        return self.along(np.stack([np.abs(x), 0 * x + 1.85, z], 1), (0, -1, 0))[:, 1]

    def rear(self, x, z):
        x, z = np.broadcast_arrays(np.atleast_1d(np.asarray(x, float)), z)
        return self.along(np.stack([np.abs(x), 0 * x - 2.30, z], 1), (0, 1, 0))[:, 1]

    def side(self, y, z):
        y, z = np.broadcast_arrays(np.atleast_1d(np.asarray(y, float)), z)
        return self.along(np.stack([0 * y + 0.95, y, z], 1), (-1, 0, 0))[:, 0]

    def top(self, x, y):
        x, y = np.broadcast_arrays(np.atleast_1d(np.asarray(x, float)), y)
        return self.along(np.stack([np.abs(x), y, 0 * y + 1.60], 1), (0, 0, -1))[:, 2]

    def out(self, places, h=1e-4):
        """Which way the metal looks."""
        places = np.atleast_2d(np.asarray(places, float))
        return unit(np.stack([self.outside(places + h * axis) - self.outside(places - h * axis) for axis in np.eye(3)], 1))


# --- Shapes ----------------------------------------------------------------------------------------------

def solid(made):
    """Turn all faces of a closed thing to the outside."""
    mesh = bmesh.new()
    mesh.from_mesh(made.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=2e-6)
    bmesh.ops.dissolve_degenerate(mesh, edges=mesh.edges, dist=2e-6)
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(made.data)
    mesh.free()
    return made


def loft(name, rows, paint, around=True, closed=False, caps=True, smooth=35.0, look=None):
    """Skin over rows of places that have the same number each. `around` joins the ends of each row, `closed` the last
    row with the first, `caps` closes both ends. An open sheet looks towards the place or direction `look`."""
    rows = np.asarray(rows, float)
    n, m = rows.shape[:2]
    faces = []
    for i in range(n if closed else n - 1):
        k = (i + 1) % n
        faces += [(i * m + j, i * m + (j + 1) % m, k * m + (j + 1) % m, k * m + j) for j in range(m if around else m - 1)]
    if around and caps and not closed:
        faces += [tuple(range(m)), tuple((n - 1) * m + j for j in reversed(range(m)))]
    made = kit.thing(name, rows.reshape(-1, 3).tolist(), faces, paint, None)
    if look is None:
        solid(made)
    else:
        clean(made)
        ways = np.array([p.normal[:] for p in made.data.polygons]) * np.array([p.area for p in made.data.polygons])[:, None]
        aim = np.asarray(look, float) if len(look) == 3 else np.array([p.center[:] for p in made.data.polygons]) - look[1:]
        if (ways * aim).sum() < 0:
            made.data.flip_normals()
    if smooth:
        made.data.set_sharp_from_angle(angle=math.radians(smooth))
    made.data.shade_smooth()
    if smooth:
        made.data.set_sharp_from_angle(angle=math.radians(smooth))
    return made


def clean(made):
    mesh = bmesh.new()
    mesh.from_mesh(made.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=2e-6)
    bmesh.ops.dissolve_degenerate(mesh, edges=mesh.edges, dist=2e-6)
    mesh.to_mesh(made.data)
    mesh.free()


def sweep(name, path, section, paint, up=(0, 0, 1), closed=False, caps=True, smooth=35.0):
    """Drag a closed outline along a path. The outline is drawn in (left, up) as seen when going along the path, and may
    be another one at each point of it. `up` too may differ from point to point."""
    path = np.asarray(path, float)
    way = unit((np.roll(path, -1, 0) - np.roll(path, 1, 0)) if closed else np.gradient(path, axis=0))
    left = unit(np.cross(np.broadcast_to(np.asarray(up, float), path.shape), way))
    above = np.cross(way, left)
    section = np.broadcast_to(np.asarray(section, float), (len(path), *np.asarray(section).shape[-2:]))
    return loft(name, path[:, None] + left[:, None] * section[..., :1] + above[:, None] * section[..., 1:], paint, closed=closed, caps=caps, smooth=smooth)


def lathe(name, line, at, paint, way=(0, 1, 0), steps=64, closed=False, look=None, smooth=35.0):
    """A shape as from a lathe: (radius, how far along the axis). The axis goes through `at` towards `way`."""
    way = unit(np.asarray(way, float))
    one = unit(np.cross(way, (0, 0, 1) if abs(way[2]) < 0.9 else (0, 1, 0)))
    two = np.cross(way, one)
    turn = np.linspace(0, math.tau, steps, endpoint=False)
    round_ = np.cos(turn)[:, None] * one + np.sin(turn)[:, None] * two
    rows = [np.asarray(at, float) + way * far + round_ * radius for radius, far in line]
    return loft(name, rows, paint, closed=closed, caps=look is None, smooth=smooth, look=look)


def block(name, size, at, paint, edge=0.001, steps=2, turn=None):
    """A box with broken edges. `turn` has as rows where its own three directions point."""
    x, y, z = np.array(size) / 2
    corners = np.array([(a, b, c) for a in (-x, x) for b in (-y, y) for c in (-z, z)])
    made = kit.thing(name, corners.tolist(), [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], paint, None)
    solid(made)
    if edge:
        kit.change(made, "BEVEL", width=min(edge, 0.45 * min(size)), segments=steps, limit_method="NONE")
        kit.settle(made)
    places = np.array([v.co[:] for v in made.data.vertices]) @ (np.eye(3) if turn is None else np.array(turn)) + at
    made.data.vertices.foreach_set("co", places.ravel())
    made.data.update()
    made.data.shade_smooth()
    made.data.set_sharp_from_angle(angle=math.radians(35))
    return made


def spread(line, step):
    """Points at even distances along a line of places."""
    line = np.asarray(line, float)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    t = np.linspace(0, far[-1], max(2, round(far[-1] / step) + 1))
    return np.stack([np.interp(t, far, line[:, k]) for k in range(line.shape[1])], 1)


def curve(points, step=0.01):
    """A soft line through points (centripetal, so that it does not swing out), with even steps."""
    p = np.asarray(points, float)
    p = np.r_[[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        t0, t1 = 0.0, np.linalg.norm(b - a)**0.5
        t2 = t1 + np.linalg.norm(c - b)**0.5
        t3 = t2 + np.linalg.norm(d - c)**0.5
        t = np.linspace(t1, t2, 24, endpoint=False)[:, None]
        ab, bc, cd = (a * (t1 - t) + b * (t - t0)) / (t1 - t0), (b * (t2 - t) + c * (t - t1)) / (t2 - t1), (c * (t3 - t) + d * (t - t2)) / (t3 - t2)
        abc, bcd = (ab * (t2 - t) + bc * (t - t0)) / (t2 - t0), (bc * (t3 - t) + cd * (t - t1)) / (t3 - t1)
        out.append((abc * (t2 - t) + bcd * (t - t1)) / (t2 - t1))
    return spread(np.concatenate([*out, p[-2:-1]]), step)


def group(name, those, origin=(0, 0, 0)):
    """One object out of several, turning round `origin`."""
    made = kit.join(name, those) if len(those) > 1 else those[0]
    made.name = made.data.name = name
    if any(origin):
        places = np.array([v.co[:] for v in made.data.vertices]) - origin
        made.data.vertices.foreach_set("co", places.ravel())
        made.location = origin
    return made


def outline(x0, x1, z0, z1, r, many=5):
    """A box with round corners as a closed line, against the clock."""
    out = []
    for x, z, start in ((x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90), (x0 + r, z0 + r, 180), (x1 - r, z0 + r, 270)):
        turn = np.radians(start + 90 * np.arange(many + 1) / many)
        out.append(np.stack([x + r * np.cos(turn), z + r * np.sin(turn)], 1))
    return np.concatenate(out)


def beside(line):
    """How far flat places lie from a closed line, negative inside."""
    a, b = np.asarray(line, float), np.roll(line, -1, 0)
    way = b - a

    def far(places):
        places = np.asarray(places, float)
        off = places[:, None] - a
        t = np.clip((off * way).sum(2) / np.maximum((way**2).sum(1), 1e-15), 0, 1)
        near = np.linalg.norm(off - t[..., None] * way, axis=2).min(1)
        above = (a[:, 1] > places[:, None, 1]) != (b[:, 1] > places[:, None, 1])
        x = a[:, 0] + (places[:, None, 1] - a[:, 1]) * way[:, 0] / np.where(way[:, 1] == 0, 1e-15, way[:, 1])
        within = (above & (places[:, None, 0] < x)).sum(1) % 2 == 1
        return np.where(within, -near, near)
    return far
