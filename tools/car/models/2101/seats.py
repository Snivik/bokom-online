"""Seats: two in front, with low backs as in 1974, and the bench behind.

    make(paints) -> all of them. The right front one is there because Shift swaps drivers, and its back is an object of
    its own, "seat_fr_back", for the hand that lies on it when one looks back.

Each cushion is sewn the way a real one is: a fluted field in the middle, a bolster round it with a double seam, piping
along the edge, and a skirt that goes round the frame. `padded` lays the grid along the seams, so they stay crisp.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import cabin as c  # noqa: E402
import kit  # noqa: E402
from inner import floor_z, tunnel_z  # noqa: E402
from shapes import block, curve, group, loft, spread, sweep, unit  # noqa: E402

MM = 0.001
RING = [0, 0.035, 0.09, 0.18, 0.29, 0.38, 0.415, 0.45, 0.485, 0.52, 0.555, 0.66, 0.79, 0.90, 0.965, 1.0]


def groove(far, wide):
    """1 on a seam, and 0 from `wide` on: cloth that is drawn down by a thread."""
    return np.clip(1 - np.abs(far) / wide, 0, 1) ** 1.6


def by_share(line, shares):
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    return np.stack([np.interp(np.asarray(shares) * far[-1], far, line[:, k]) for k in range(line.shape[1])], 1)


def padded(name, chart, paint, field, outline, edge, skirt, flutes=8, cross=0.62, dish=0.022, crown=0.015, puff=0.006, seams=True, cover=None):
    """One cushion. `chart(u, v, high)` puts a place of the flat pattern into the car. `field` is the fluted middle:
    half its width, where it begins and ends, and how round its far corners are. `outline` gives four lines of (u, v):
    left side, far side, right side, near side, each going round with the clock. `edge(u, v)` is how high the piping runs, `skirt`
    the way down from it: (how far out, how far down, and what share of the outline is left). `cover` closes the far side
    with a panel of its own, that much fuller in the middle, and pipes the seam at the last but one line of the skirt."""
    half, near, far, corner = field
    u = np.concatenate([[k + a for a in (0, 0.10, 0.5, 0.90)] for k in range(flutes)] + [[flutes]]) / flutes * 2 - 1
    t = np.unique(np.r_[np.linspace(0, 1, 13), cross - 0.03, cross - 0.012, cross, cross + 0.012, cross + 0.03] if cross else np.linspace(0, 1, 13))
    end = far - corner * np.abs(u) ** 7
    grid_u = np.broadcast_to(u * half, (len(t), len(u)))
    grid_v = near + (end - near) * t[:, None]
    # The fluted field lies in a dish. Every flute is a small pillow
    deep = np.abs((u * flutes / 2 + flutes / 2 + 0.5) % 1 - 0.5) / flutes * 2 * half
    high = -dish + puff * (1 - u**2) - 0.0042 * groove(deep, 0.007) - (0.0045 * groove((t[:, None] - cross) * (far - near), 0.008) if cross else 0)
    high = high - 0.004 * groove((1 - np.abs(u)) * half, 0.006) - 0.004 * groove((1 - t[:, None]) * (far - near), 0.006)
    corners = [grid_u, grid_v, edge(grid_u, grid_v) + high]
    rows, columns = grid_u.shape
    index = np.arange(rows * columns).reshape(rows, columns)
    # Round it: up the left side, along the far end, down the right side, back along the near end
    loop = np.concatenate([index[:-1, 0], index[-1, :-1], index[:0:-1, -1], index[0, :0:-1]])
    inner = np.stack([corners[0].ravel()[loop], corners[1].ravel()[loop]], 1)
    sides = [(rows, 0), (columns, 1), (rows, 2), (columns, 3)]
    shares = [t, (u + 1) / 2, 1 - t[::-1], (1 - u[::-1]) / 2]
    outer = np.concatenate([by_share(np.asarray(outline[k], float), shares[k])[:-1] for _, k in sides])
    points, faces = [np.stack(corners, -1).reshape(-1, 3)], []
    for r in range(rows - 1):
        faces += [(index[r, k], index[r, k + 1], index[r + 1, k + 1], index[r + 1, k]) for k in range(columns - 1)]
    before, many, count = loop, len(loop), rows * columns
    for r in RING[1:]:
        flat = inner + (outer - inner) * r
        rise = -dish * (1 - r) ** 1.5 + crown * np.sin(np.pi * r**0.85) ** 0.9 - 0.004 * groove(r * 0.12, 0.006)
        if seams:
            rise = rise - 0.0022 * (groove((r - 0.415) * 0.12, 0.0045) + groove((r - 0.52) * 0.12, 0.0045))
        points.append(np.c_[flat, edge(flat[:, 0], flat[:, 1]) + rise])
        ring = np.arange(count, count + many)
        faces += [(before[k], before[(k + 1) % many], ring[(k + 1) % many], ring[k]) for k in range(many)]
        before, count = ring, count + many
    way = unit(np.roll(outer, -1, 0) - np.roll(outer, 1, 0))
    aside = np.stack([-way[:, 1], way[:, 0]], 1)
    top = edge(outer[:, 0], outer[:, 1])
    middle = np.array([0, (near + far) / 2])
    for out, down, *left in skirt:  # what is left of the outline, where the cover closes behind
        flat = middle + (outer + aside * out - middle) * (left[0] if left else 1.0)
        points.append(np.c_[flat, np.full(many, top.mean()) - down if left else top - down])
        ring = np.arange(count, count + many)
        faces += [(before[k], before[(k + 1) % many], ring[(k + 1) % many], ring[k]) for k in range(many)]
        before, count = ring, count + many
    if cover is not None:  # stretched between the four sides, so it has no point where all the folds would meet
        ring = np.concatenate([before, before[:1]])
        rim = np.concatenate(points)[ring]
        a, b = rows - 1, columns - 1
        left, far_side, right, near_side = [0, a], [a, a + b], [a + b, 2 * a + b], [2 * a + b, 2 * a + 2 * b]
        cells = np.empty((rows, columns), int)
        cells[1:-1, 1:-1] = np.arange(count, count + (rows - 2) * (columns - 2)).reshape(rows - 2, columns - 2)
        cells[:, 0], cells[-1, :] = ring[left[0]:left[1] + 1], ring[far_side[0]:far_side[1] + 1]
        cells[:, -1], cells[0, :] = ring[right[0]:right[1] + 1][::-1], ring[near_side[0]:near_side[1] + 1][::-1]
        sides_of = lambda one: rim[one[0]:one[1] + 1]
        x, y = ((u + 1) / 2)[None, :, None], t[:, None, None]
        l, f, r_, n = sides_of(left)[:, None], sides_of(far_side)[None], sides_of(right)[::-1][:, None], sides_of(near_side)[::-1][None]
        flat = (1 - x) * l + x * r_ + (1 - y) * n + y * f - ((1 - x) * (1 - y) * l[0, 0] + x * (1 - y) * r_[0, 0] + (1 - x) * y * l[-1, 0] + x * y * r_[-1, 0])
        full = (np.sin(np.pi * x) * np.sin(np.pi * y))[..., 0] ** 0.45
        flat[..., 2] -= cover * full
        points.append(flat[1:-1, 1:-1].reshape(-1, 3))
        faces += [(cells[r + 1, k], cells[r + 1, k + 1], cells[r, k + 1], cells[r, k]) for r in range(a) for k in range(b)]
    p = np.concatenate(points)
    placed = chart(p[:, 0], p[:, 1], p[:, 2])
    made = kit.thing(name, placed.tolist(), [tuple(int(k) for k in face[::-1]) for face in faces], paint, 40)
    ways = np.array([one.normal[:] for one in made.data.polygons[: (rows - 1) * (columns - 1)]]).mean(0)
    if ways @ (chart(0, near, 1.0) - chart(0, near, 0.0)) < 0:
        made.data.flip_normals()
    cord = np.stack([np.cos(np.linspace(0, 2 * np.pi, 8, endpoint=False)), np.sin(np.linspace(0, 2 * np.pi, 8, endpoint=False))], 1) * 3.3 * MM
    line = spread(np.concatenate([outer + aside * 1.0 * MM, outer[:1] + aside[:1] * MM]), 0.014)[:-1]
    line = chart(line[:, 0], line[:, 1], edge(line[:, 0], line[:, 1]) + 0.6 * MM)
    piping = sweep("piping", line, cord, paint, up=unit(chart(0, near, 1.0) - chart(0, near, 0.0)), closed=True, smooth=80)
    if cover is None:
        return [made, piping]
    out, down = skirt[-2][:2]
    line = spread(np.concatenate([outer + aside * out, outer[:1] + aside[:1] * out]), 0.014)[:-1]
    return [made, piping, sweep("piping", chart(line[:, 0], line[:, 1], edge(line[:, 0], line[:, 1]) - down), cord * 0.85, paint, up=unit(chart(0, near, 1.0) - chart(0, near, 0.0)), closed=True, smooth=80)]


def cushion(side, paints):
    """Its middle lies at x = 0.33. The piping climbs from the back to the front, as on the photos."""
    rise = [(-0.19, 0.523), (-0.13, 0.535), (-0.04, 0.557), (0.06, 0.580), (0.17, 0.600), (0.26, 0.609), (0.31, 0.606)]
    edge = lambda u, v: c.soft(v, rise)
    chart = lambda u, v, high: np.stack(np.broadcast_arrays(side * 0.330 + np.asarray(u, float), v, high), -1)
    left = curve([(-0.236, -0.178), (-0.250, -0.08), (-0.257, 0.05), (-0.256, 0.13), (-0.243, 0.215), (-0.222, 0.256)], 0.004)
    front = curve([(-0.222, 0.256), (-0.195, 0.281), (-0.155, 0.296), (-0.08, 0.304), (0, 0.306), (0.08, 0.304), (0.155, 0.296), (0.195, 0.281), (0.222, 0.256)], 0.004)
    outline = [left, front, left[::-1] * [-1, 1], np.array([(0.236, -0.178), (-0.236, -0.178)])]
    skirt = [(2 * MM, 4 * MM), (7 * MM, 16 * MM), (11 * MM, 45 * MM), (9 * MM, 90 * MM), (0, 130 * MM), (-10 * MM, 160 * MM), (-26 * MM, 172 * MM)]
    made = padded("cushion", chart, paints["skin_tan"], (0.120, -0.172, 0.180, 0.022), outline, edge, skirt)
    # The black shield along the door side covers rail and frame
    rows = []
    for y in np.linspace(-0.175, 0.215, 14):
        k = np.interp(y, [-0.175, -0.13, 0.15, 0.215], [0.4, 1, 1, 0.55])
        x = side * (0.330 + np.interp(y, [-0.175, 0, 0.13, 0.215], [0.243, 0.262, 0.262, 0.240]))
        low, high = 0.352, 0.375 + 0.052 * k
        rows.append([(x - side * 0.022, y, high - 0.004), (x - side * 0.006, y, high), (x + side * 0.004, y, high - 0.004), (x + side * 0.006, y, (low + high) / 2), (x + side * 0.001, y, low), (x - side * 0.022, y, low)])
    made.append(loft("shield", rows, paints["plastic"], smooth=45))
    for x in (-0.19, 0.19):  # the rails on their feet
        foot = lambda y: float(floor_z(y)) + 0.008
        made.append(block("rail", (0.030, 0.46, 0.016), (side * 0.330 + x, 0.03, 0.346), paints["enamel_black"], 0.002))
        for y in (-0.16, 0.22):
            made.append(block("foot", (0.036, 0.040, 0.338 - foot(y)), (side * 0.330 + x, y, (0.338 + foot(y)) / 2), paints["enamel_black"], 0.003))
    pan = block("pan", (0.44, 0.40, 0.022), (side * 0.330, 0.03, 0.372), paints["enamel_black"], 0.004)
    return group(f"seat_f{'l' if side < 0 else 'r'}", [*made, pan])


def lean(foot, angle):
    """A chart for a back: u aside, v up along it, high towards the front."""
    a = np.radians(angle)
    up, out = np.array([0, -np.sin(a), np.cos(a)]), np.array([0, np.cos(a), np.sin(a)])
    return lambda u, v, high: np.asarray(foot, float) + np.stack(np.broadcast_arrays(np.asarray(u, float), 0.0, 0.0), -1) + np.asarray(v, float)[..., None] * up + np.asarray(high, float)[..., None] * out


def back(side, paints):
    """The low back, a hand's breadth under the shoulders, which one can lay an arm over."""
    chart = lean((side * 0.330, -0.140, 0.512), 21.0)
    edge = lambda u, v: 0.030 + 0.020 * np.sin(np.pi * np.clip(np.asarray(v, float) / 0.50, 0, 1)) - 0.10 * np.maximum(np.asarray(v, float) - 0.40, 0) ** 1.3 + 0 * np.asarray(u, float)
    left = curve([(-0.205, 0.0), (-0.236, 0.045), (-0.252, 0.14), (-0.255, 0.25), (-0.249, 0.36), (-0.236, 0.435)], 0.004)
    top = curve([(-0.236, 0.435), (-0.218, 0.468), (-0.185, 0.484), (-0.10, 0.490), (0, 0.492), (0.10, 0.490), (0.185, 0.484), (0.218, 0.468), (0.236, 0.435)], 0.004)
    outline = [left, top, left[::-1] * [-1, 1], np.array([(0.205, 0.0), (-0.205, 0.0)])]
    skirt = [(2 * MM, 5 * MM), (5 * MM, 18 * MM), (6 * MM, 45 * MM), (4 * MM, 70 * MM), (0, 83 * MM), (-5 * MM, 85.5 * MM)]
    made = padded("back", chart, paints["skin_tan"], (0.125, 0.012, 0.372, 0.020), outline, edge, skirt, cross=0.56, dish=0.020, cover=0.012)
    made = group(f"seat_f{'l' if side < 0 else 'r'}_back", made)
    hinge = np.array([side * 0.330, -0.150, 0.470])
    made.data.transform(kit.Matrix.Translation((-hinge).tolist()))
    made.location = hinge
    return made


def bench(paints):
    """The rear seat. Its cushion gives way to the wheel arches behind."""
    rise = [(-1.15, 0.490), (-1.0, 0.505), (-0.85, 0.525), (-0.70, 0.540), (-0.60, 0.535)]
    chart = lambda u, v, high: np.stack(np.broadcast_arrays(np.asarray(u, float), v, high), -1)
    left = curve([(-0.478, -1.140), (-0.486, -1.02), (-0.492, -0.90), (-0.520, -0.845), (-0.590, -0.805), (-0.622, -0.76), (-0.630, -0.70), (-0.622, -0.645)], 0.005)
    front = curve([(-0.622, -0.645), (-0.605, -0.620), (-0.56, -0.606), (-0.40, -0.600), (0, -0.598), (0.40, -0.600), (0.56, -0.606), (0.605, -0.620), (0.622, -0.645)], 0.006)
    outline = [left, front, left[::-1] * [-1, 1], np.array([(0.478, -1.140), (-0.478, -1.140)])]
    skirt = [(2 * MM, 4 * MM), (7 * MM, 18 * MM), (9 * MM, 60 * MM), (4 * MM, 120 * MM), (-6 * MM, 200 * MM), (-8 * MM, 225 * MM)]
    made = padded("cushion", chart, paints["skin_tan"], (0.420, -1.135, -0.715, 0.025), outline, lambda u, v: c.soft(v, rise), skirt, flutes=26, cross=0.60, dish=0.018)
    seat = group("seat_rear", made)
    for one in seat.data.vertices:  # it stands on the floor, which climbs under it
        rests = float(floor_z(one.co.y) + tunnel_z(one.co.x, one.co.y)) + 6 * MM
        if one.co.z < rests:
            one.co.z = rests + 0.02 * (one.co.z - rests)
    chart = lean((0, -1.085, 0.500), 20.0)
    edge = lambda u, v: 0.030 + 0.018 * np.sin(np.pi * np.clip(np.asarray(v, float) / 0.46, 0, 1)) + 0 * np.asarray(u, float)
    left = curve([(-0.478, 0.0), (-0.484, 0.07), (-0.500, 0.13), (-0.570, 0.175), (-0.612, 0.215), (-0.622, 0.27), (-0.617, 0.35), (-0.603, 0.405)], 0.005)
    top = curve([(-0.603, 0.405), (-0.585, 0.432), (-0.545, 0.444), (-0.3, 0.448), (0, 0.449), (0.3, 0.448), (0.545, 0.444), (0.585, 0.432), (0.603, 0.405)], 0.006)
    outline = [left, top, left[::-1] * [-1, 1], np.array([(0.478, 0.0), (-0.478, 0.0)])]
    skirt = [(2 * MM, 5 * MM), (5 * MM, 18 * MM), (5 * MM, 50 * MM), (0, 80 * MM), (-20 * MM, 90 * MM), (-20 * MM, 90 * MM, 0.02)]
    made = padded("back", chart, paints["skin_tan"], (0.420, 0.012, 0.345, 0.022), outline, edge, skirt, flutes=26, cross=0.55, dish=0.016)
    return [seat, group("seat_rear_back", made)]


def make(paints):
    return [cushion(-1, paints), cushion(1, paints), back(-1, paints), back(1, paints), *bench(paints)]
