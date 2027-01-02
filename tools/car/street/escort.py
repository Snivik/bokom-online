"""What the cars of a motorcade have beyond the ordinary street cars: blue lamps, the livery of an invented escort service, and lines that are
made longer or shorter. The service is called Кряква, the mallard, because its cars quack: the head of a drake in green, its white ring, its
orange bill. No state has such a service, emblem or livery. See docs/cars/escorts/design.md.

Own materials have own numbers from FIRST on and go into game/car/street/escorts.json, so that they stay out of the way of the kit's table."""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import car  # noqa: E402
import street as st  # noqa: E402
from street import Bag, about, block, deeper, facing, lift, sheet, soft, tube, turned  # noqa: E402

FIRST = 48
OWN = {
    "drake": ((0.006, 0.105, 0.070), 0, 0.30, 0, "number"),
    "ring": ((0.72, 0.72, 0.70), 0, 0.35, 0, "number"),  # throws light back
    "bill": ((0.68, 0.235, 0.010), 0, 0.35, 0, "number"),
    "breast": ((0.105, 0.034, 0.018), 0, 0.35, 0, "number"),
    "blue_glass": ((0.014, 0.040, 0.300), 0, 0.06, 0, None),
    "red_glass": ((0.300, 0.010, 0.014), 0, 0.06, 0, None),
    "beam": ((0.060, 0.062, 0.066), 0, 0.42, 0.45, None),  # the steel they ram with
    "police": ((0.008, 0.050, 0.330), 0, 0.60, 0, "number"),
    "curtain": ((0.230, 0.170, 0.095), 0, 0.85, 0, None),
    "smoked": ((0.0022, 0.0024, 0.0028), 0, 0.04, 0, None),  # windows that nobody is to look through: number 57 in street_glass.gdshader
    "mirror": ((0.58, 0.60, 0.63), 0, 0.10, 0.95, "head"),  # of a headlamp
}
assert len(st.STUFF) <= FIRST and FIRST + len(OWN) <= st.SLOTS
_shared = st.stuff_list()
st.stuff_list = lambda: _shared  # stuff.json stays the table of everybody
st.STUFF.update(OWN)
st.NUMBER.update({name: FIRST + i for i, name in enumerate(OWN)})


# --- Longer and shorter ---------------------------------------------------------------------------

class Moved:
    """The paper round a car whose tail has been moved: whoever draws on its side in the old places draws in the new ones."""

    def __init__(self, wrap, move):
        self.wrap, self.move, self.ends = wrap, move, wrap.ends
        self.f, self.b = wrap.f, wrap.b

    def s(self, y, z):
        return self.wrap.s(self.move(y), z)


def stretched(lines, by, at=-0.5):
    """The same car with everything behind `at` moved back by `by` metres, or forward if that is below zero."""
    move = lambda y: y if y >= at else y - by
    gone = lambda y: at + by < y < at  # what lay in a piece that is taken out
    first = lambda key: [(move(a), *rest) for a, *rest in lines[key] if not gone(a)]
    second = lambda key: [(z, move(y)) for z, y in lines[key]]
    drawn = lambda f: (lambda w: f(Moved(w, move)))
    out = dict(lines)
    for key in ("plan", "crease", "bonnet", "cabin", "roof", "belt", "door_front", "door_mid", "door_rear", "band", "handles"):
        out[key] = first(key)
    for key in ("tail_line", "rear_screen"):
        out[key] = second(key)
    for key in ("panes", "more_doors"):
        if key in lines:
            out[key] = [[(move(a), b) for a, b in one] for one in lines[key]]
    for key in ("tail_lamp", "tail_planks"):
        out[key] = drawn(lines[key])
    for key in ("gate_dips", "tail_mouths"):
        out[key] = [drawn(one) for one in lines[key]]
    out["tail"], out["roof_back"], out["axles"] = lines["tail"] - by, move(lines["roof_back"]), (lines["axles"][0], lines["axles"][1] - by)
    if "deck_front" in lines:
        out["deck_front"] = move(lines["deck_front"])
    out["inside"] = lines["inside"] | {"bench": move(lines["inside"]["bench"])}
    if "rows" in lines["inside"]:
        out["inside"]["rows"] = [move(one) for one in lines["inside"]["rows"]]
    return out


# --- Lamps ------------------------------------------------------------------------------------------

BLUE, RED, LATE = 0, 1, 2  # and blue with the beat of the red one


def flashing(*lamps):
    """Facts for the game: each lamp is (place, size, which, how wide it glows), here in the metres of Blender."""
    return {"blue": {"at": [[*(round(float(v), 3) for v in (x, z, -y, a, c, b)), which, wide] for (x, y, z), (a, b, c), which, wide in lamps]}}


def roof_at(one, x, y):
    return float(lift(one.skin, car.TOP, [(abs(x), y)])[0][2])


def front_at(one, x, z):
    """How far ahead the nose is there."""
    return float(lift(one.skin, one.wrap, [one.wrap.f(abs(x), z)])[0][1])


def beacon(x, y):
    """A blue bucket on the roof, where the man beside the driver has put it."""
    def put(one, bag, fine):
        top = roof_at(one, x, y)
        steps = 20 if fine else 8
        turned(bag, [(0.0, 0.118), (0.040, 0.115), (0.056, 0.098), (0.062, 0.030)], "blue_glass", steps, at=(x, y, top - 0.004), axis="z")
        turned(bag, [(0.068, 0.034), (0.072, 0.0)], "ink", steps, at=(x, y, top - 0.004), axis="z")
    return put


def roof_bar(y, wide=1.18):
    """Our two boards once more: a black one, and the lamps on it."""
    def put(one, bag, fine):
        top = roof_at(one, 0, y)
        block(bag, (wide + 0.06, 0.27, 0.034), (0, y, top + 0.012), "ink", 0.012, fine=fine)
        for side, glass in ((-1, "blue_glass"), (1, "red_glass")):
            for k, (at, long) in enumerate(((0.195, 0.19), (0.420, 0.23))):
                block(bag, (long, 0.24, 0.082), (side * at, y, top + 0.070), glass, 0.020, fine=fine)
            tip = lambda p: np.stack([p[:, 0], p[:, 1] * (1 - 0.35 * (p[:, 0] * side > 0)), p[:, 2]], 1)
            block(bag, (0.10, 0.24, 0.082), (side * (wide / 2 - 0.045), y, top + 0.070), glass, 0.020, swell=tip, fine=fine)
            if fine:
                block(bag, (0.09, 0.20, 0.05), (side * (wide / 2 - 0.07), y, roof_at(one, wide / 2 - 0.07, y) + 0.012), "ink", 0.01)  # where the roof bends away under it
        block(bag, (0.17, 0.235, 0.070), (0, y, top + 0.064), "alloy_dark", 0.016, fine=fine)
    return put


def bar_lamps(one, y, wide=1.18):
    top = roof_at(one, 0, y)
    return [((side * wide * 0.27, y, top + 0.070), (wide * 0.46, 0.246, 0.086), which, 5.2) for side, which in ((-1, BLUE), (1, RED))]


def beacon_lamp(one, x, y):
    return (x, y, roof_at(one, x, y) + 0.066), (0.128, 0.128, 0.10), BLUE, 3.6


def hidden_lamps(one, x, z, wide=0.17):
    """Two lit boards behind the grille."""
    y = front_at(one, x, z) - 0.012
    return [((side * x, y, z), (wide, 0.012, 0.040), which, 2.6) for side, which in ((-1, BLUE), (1, LATE))]


def beams(rows, brackets, out=0.085, stuff="beam"):
    """Two steel beams before the nose. `rows`: height, width, how tall; `brackets`: how far from the middle, from and to which height."""
    def put(one, bag, fine):
        for z, wide, tall in rows:
            at = front_at(one, 0, z)
            block(bag, (wide, 0.085, tall), (0, at + out, z), stuff, 0.022, fine=fine)
            for side in (-1, 1):  # the ends bend back towards the wings
                block(bag, (0.24, 0.080, tall - 0.004), (side * (wide / 2 + 0.085), at + out - 0.033, z), stuff, 0.022, about("z", side * -20), fine=fine)
        x, low, high = brackets
        for side in (-1, 1):
            block(bag, (0.070, 0.09, high - low), (side * x, front_at(one, x, (low + high) / 2) + out - 0.050, (low + high) / 2), stuff, 0.02, fine=fine)
    return put


def rails(rows, stuff="beam", far=0.030):
    """The same boards along its sides."""
    def put(one, bag, fine):
        half, w, (fa, ra), reach = Bag(), one.wrap, one.p["axles"], one.p["arch"] + 0.10
        for z, tall in rows:
            line = soft([w.s(fa - reach, z - tall / 2), w.s(ra + reach, z - tall / 2), w.s(ra + reach, z + tall / 2), w.s(fa - reach, z + tall / 2)], 0.012)
            sheet(half, deeper(one.skin, -far if fine else -far * 0.4), w, line, stuff, gap=0, hem=far + 0.006, cell=0.2, turn=12, fine=fine)
        bag.take(half.mirror())
    return put


# --- The face of Амбар (docs/decisions/0008): round headlamps, slats in the shape of a roof, the barn on red ---------

def round_lamp(w, x, z, r, many=22):
    """What lights up of a round headlamp: all there is of it from afar, and the back of the housing near by. The lamp itself is made by `bulbs`."""
    return [([w.f(x + r * math.cos(a), z + r * math.sin(a)) for a in np.linspace(0, math.tau, many, endpoint=False)], "led_head", 0.043)]


def bulbs(rounds):
    """Round headlamps one can look into: a bright rim, a mirror like a bowl, and before its middle the cap over the bulb. `rounds`: how far out, how high, radius."""
    def put(one, bag, fine):
        if not fine:
            return
        steps = 12 if st.EASE[0] > 1 else 24
        for x, z, r in rounds:
            front = min(front_at(one, x + a * r, z + b * r) for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1))) - 0.007  # all of it behind the glass
            for side in (-1, 1):
                at = (side * x, front, z)
                turned(bag, [(r + 0.012, -0.010), (r + 0.009, 0.001), (r + 0.003, 0.003), (r, -0.002)], "chrome", steps, at=at, axis="y")
                turned(bag, [(r, -0.002), (r * 0.95, -0.011), (r * 0.82, -0.021), (r * 0.62, -0.029), (r * 0.40, -0.033), (r * 0.24, -0.034)], "mirror", steps, at=at, axis="y", smooth=60)
                turned(bag, [(r * 0.24, -0.034), (r * 0.24, -0.014), (r * 0.17, -0.008), (0.0, -0.006)], ["chrome", "led_head", "led_head"], steps // 2, at=at, axis="y")
    return put


def roof_slats(w, half, low, high, many, slope=0.28, thick=0.014, stuff="chrome", far=0.004):
    """Boards that rise from both sides to one ridge in the middle, cut off at the rim of the opening."""
    out, gap = [], (high - low + slope * half) / many
    for k in range(many + 1):
        z = low - slope * half + gap * (k + 0.5)
        x = np.linspace(0, half, 5)
        line = [*[(w.f(a, 0)[0], z + slope * (half - a)) for a in x], *[(w.f(a, 0)[0], z + slope * (half - a) + thick) for a in x[::-1]]]
        line = st.between(line, low + 0.002, high - 0.002, 1)
        if len(line) > 2 and np.ptp(np.asarray(line)[:, 0]) > 0.03:
            out.append((line, stuff, far))
    return out


def face(bag, places, stuff, way=(0, 1, 0)):
    """A flat convex piece."""
    n = len(places)
    bag.add(places, np.tile(way, (n, 1)).astype(float), [(0, k, k + 1) for k in range(1, n - 1)], stuff)


def badge(bag, y, z, high=0.085, x=0.0):
    """Our barn on red, as on the Öre, but so few lines that it reads from afar."""
    u = high / 82.0
    block(bag, (50 * u, 0.018, 82 * u), (x, y, z), "chrome", 0.005)
    face(bag, [(x + a * u, y + 0.0095, z + b * u) for a, b in ((-21, -37), (21, -37), (21, 37), (-21, 37))], "red_glass")
    for line in ([(-15, -20), (15, -20), (15, 4), (0, 20), (-15, 4)],):
        face(bag, [(x + a * u, y + 0.0105, z + b * u) for a, b in line], "ring")
    face(bag, [(x + a * u, y + 0.0115, z + b * u) for a, b in ((-6, -20), (6, -20), (6, 0), (-6, 0))], "red_glass")


def nose_badge(z, high):
    return lambda one, bag, fine: badge(bag, front_at(one, 0, z) + 0.006, z, high) if fine else None


def spare(z, r=0.385, wide=0.24, duck=True):
    """The spare wheel on the back door, in a steel cover with a duck's head on it: that is who overtakes you."""
    def put(one, bag, fine):
        y = one.p["tail"]
        steps = 36 if fine and st.EASE[0] == 1 else 18 if fine else 12
        rim = [(0.0, -wide), (r * 0.80, -wide), (r * 0.93, -wide + 0.02), (r, -wide + 0.06), (r, -0.02), (r * 0.9, 0.0)]
        turned(bag, rim[::-1], "beam", steps, at=(0, y - 0.005, z), axis="y")
        if fine and duck:
            back = y - 0.005 - wide - 0.002
            size = r * 0.95
            for line, stuff in ((HEAD, "drake"), (BILL, "bill"), (RING, "ring"), (BREAST, "breast")):
                line = [((a - 0.12) * size, back, z + (v - 0.36) * size) for a, v in line]
                centre = np.mean(line, 0)
                bag.add([tuple(centre), *line], np.tile((0, -1, 0), (len(line) + 1, 1)).astype(float), [(0, k + 1, (k + 1) % len(line) + 1) for k in range(len(line))], stuff)
    return put


def gable(half, low, eaves, ridge, slats=7, out=0.045):
    """A radiator like the front of a barn: posts, a roof that juts out over them, and boards within. Where others put a temple."""
    def put(one, bag, fine):
        y = front_at(one, 0, (low + eaves) / 2) + out
        deep, pitch = 0.11, math.atan2(ridge - eaves, half)
        face(bag, [(-half, y - 0.030, low), (half, y - 0.030, low), (half, y - 0.030, eaves), (0, y - 0.030, ridge), (-half, y - 0.030, eaves)], "dark")
        block(bag, (half * 2 + 0.04, deep, 0.035), (0, y - deep / 2 + 0.006, low), "chrome", 0.008, fine=fine)
        for side in (-1, 1):
            block(bag, (0.042, deep, eaves - low), (side * half, y - deep / 2 + 0.006, (low + eaves) / 2), "chrome", 0.008, fine=fine)
            long = math.hypot(half, ridge - eaves) + 0.045
            block(bag, (long, deep + 0.03, 0.040), (side * long / 2 * math.cos(pitch), y - deep / 2 + 0.014, ridge - long / 2 * math.sin(pitch) + 0.006), "chrome", 0.008, about("y", side * math.degrees(pitch)), fine=fine)
        if not fine:
            return
        rise, gap = (ridge - eaves) / half, (ridge - low) / (slats + 0.6)
        for k in range(1, slats + 1):
            top = low + gap * k + 0.005
            reach = half if top - rise * half > low else (top - low) / rise
            reach = min(reach, half) - 0.02
            long = reach / math.cos(pitch)
            for side in (-1, 1):
                if top < ridge - 0.02:
                    block(bag, (long, 0.020, 0.013), (side * reach / 2, y - 0.014, top - rise * reach / 2), "chrome", 0.004, about("y", side * math.degrees(pitch)), fine=False)
        badge(bag, y + 0.004, ridge - 0.135, 0.120)
    return put


# --- The livery --------------------------------------------------------------------------------------

def words(bag, text, high, chart, skin, at, along, up, stuff="ring", narrow=0.86, far=0.001, on=None, close=0.055):
    """Words that lie on the metal: `at` is their middle on the chart, `along` the way one reads, `up` the way up. The letters are those of Noto Sans Black (OFL)."""
    import bpy
    made = bpy.data.curves.new("words", "FONT")
    made.body, made.size, made.resolution_u = text, 1.0, 2
    made.font = bpy.data.fonts.load("/usr/share/fonts/noto/NotoSans-Black.ttf", check_existing=True)
    thing = bpy.data.objects.new("words", made)
    bpy.context.collection.objects.link(thing)
    mesh = thing.to_mesh()
    mesh.calc_loop_triangles()
    p = np.array([v.co[:2] for v in mesh.vertices]) * (high / 0.714)
    faces = [tuple(t.vertices) for t in mesh.loop_triangles]
    bpy.data.objects.remove(thing)
    p[:, 0] = (p[:, 0] - (p[:, 0].max() + p[:, 0].min()) / 2) * narrow
    p[:, 1] -= high / 2
    faces, p = smaller(faces, p, close)
    flat = np.asarray(at, float) + p[:, :1] * np.asarray(along, float) + p[:, 1:] * np.asarray(up, float)
    places = lift(deeper(skin, -0.008), chart, flat)
    light = facing(skin, places)
    a, b, c = (places[list(k)] for k in zip(*faces))
    if np.sum(np.cross(b - a, c - a) * light[[f[0] for f in faces]]) < 0:
        faces = [f[::-1] for f in faces]
    places = laid(on, places, light, far)
    bag.add(places, light, faces, stuff)


def smaller(faces, p, most):
    """Triangles without an edge longer than `most`, or they would cut through the bend of the metal. Only long edges are halved."""
    for _ in range(8):
        points, mids, new = list(p), {}, []
        def half(i, j):
            if np.linalg.norm(p[i] - p[j]) <= most:
                return None
            key = (min(i, j), max(i, j))
            if key not in mids:
                mids[key] = len(points)
                points.append((p[i] + p[j]) / 2)
            return mids[key]
        for f in faces:
            m = [half(f[k], f[(k + 1) % 3]) for k in range(3)]
            cut = sum(one is not None for one in m)
            if cut == 0:
                new.append(tuple(f))
            elif cut == 3:
                new += [(f[0], m[0], m[2]), (m[0], f[1], m[1]), (m[2], m[1], f[2]), tuple(m)]
            else:
                k = next(k for k in range(3) if m[k] is not None and (cut == 1 or m[(k + 1) % 3] is not None))
                a, b, c = f[k], f[(k + 1) % 3], f[(k + 2) % 3]
                if cut == 1:
                    new += [(a, m[k], c), (m[k], b, c)]
                else:
                    new += [(m[k], b, m[(k + 1) % 3]), (a, m[k], m[(k + 1) % 3]), (a, m[(k + 1) % 3], c)]
        faces, p = new, np.array(points)
        if not mids:
            break
    return faces, p


def laid(on, places, light, far):
    """These places moved on to what has been built so far, `far` above it: on the triangles themselves and not on the smooth surface that they stand for,
    or paint would float in one place and sink in another. `on` is a Bag, or None."""
    whole = on.whole() if on else None
    if whole is None:
        return places
    way = np.zeros(3)
    k = int(np.argmax(np.abs(light.mean(0))))
    way[k] = np.sign(light.mean(0)[k])
    i, j = [n for n in range(3) if n != k]
    at, normal, faces = whole[:3]
    tri = at[faces]
    low, high = places.min(0) - 0.01, places.max(0) + 0.01
    near = np.all((tri.max(1) >= low) & (tri.min(1) <= high), 1) & (normal[faces].mean(1) @ way > 0.3)
    tri = tri[near]
    out = places.copy()
    for n, q in enumerate(places):
        a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
        det = (b[:, i] - a[:, i]) * (c[:, j] - a[:, j]) - (c[:, i] - a[:, i]) * (b[:, j] - a[:, j])
        det = np.where(np.abs(det) < 1e-12, np.inf, det)
        u = ((q[i] - a[:, i]) * (c[:, j] - a[:, j]) - (c[:, i] - a[:, i]) * (q[j] - a[:, j])) / det
        v = ((b[:, i] - a[:, i]) * (q[j] - a[:, j]) - (q[i] - a[:, i]) * (b[:, j] - a[:, j])) / det
        hit = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & np.isfinite(det)
        if hit.any():
            deep = a[hit, k] + u[hit] * (b[hit, k] - a[hit, k]) + v[hit] * (c[hit, k] - a[hit, k])
            deep = deep[np.abs(deep - q[k]) < 0.025]  # the sheet itself, and not what lies within the car
            if len(deep):
                out[n, k] = (deep * way[k]).max() * way[k]
    return out + light * far


def patch(bag, one, chart, line, stuff, far=0.003, close=0.3):
    sheet(bag, deeper(one.skin, -far), chart, line, stuff, gap=0, hem=0, cell=close, turn=14, sag=0.0025)


# The head of a drake, looking to +u, one unit high.
HEAD = [(-0.20, 0.0), (0.16, 0.0), (0.17, 0.16), (0.20, 0.32), (0.29, 0.42), (0.34, 0.56), (0.33, 0.72), (0.24, 0.90), (0.06, 0.99), (-0.13, 0.95), (-0.27, 0.80), (-0.30, 0.60), (-0.25, 0.40), (-0.20, 0.20)]
BILL = [(0.35, 0.69), (0.52, 0.60), (0.74, 0.55), (0.80, 0.49), (0.74, 0.44), (0.54, 0.45), (0.33, 0.49)]
RING = [(-0.215, -0.02), (0.175, -0.02), (0.170, -0.10), (-0.222, -0.10)]
BREAST = [(-0.225, -0.13), (0.172, -0.13), (0.26, -0.30), (-0.40, -0.30)]


def drake(bag, one, chart, at, high, along, eye=True):
    place = lambda line: soft([(at[0] + u * high * along, at[1] + v * high) for u, v in line], high * 0.03)
    for line, stuff in ((HEAD, "drake"), (BILL, "bill"), (RING, "ring"), (BREAST, "breast")):
        patch(bag, one, chart, place(line), stuff, 0.009, 0.06)
    if eye:
        drake_eye(bag, one, chart, at, high, along)


def drake_eye(bag, one, chart, at, high, along):
    t = np.linspace(0, math.tau, 10, endpoint=False)
    patch(bag, one, chart, [(at[0] + (0.13 + 0.05 * math.cos(a)) * high * along, at[1] + (0.70 + 0.05 * math.sin(a)) * high) for a in t], "ring", 0.012, 0.06)


def livery(strip, to, name, bonnet, tail, emblem=0.15, big=0.48):
    """White with a blue board along the doors and three blue letters, as everybody here knows it, only that it says КРЯ and carries a duck. Under the blue runs a
    thin one in orange. `strip` from which height to which, `to` how far back, `name` where the middle of the letters is, `bonnet` and `tail` where else they stand,
    `big` how long they are on the bonnet: one sees them from ahead and flat, so they are drawn long, like words on a road."""
    def put(one, bag, fine):
        w, half, metal = one.wrap, Bag(), bag if fine else None
        def layer(far, draw):
            fresh = Bag()
            draw(fresh)
            for places, light, faces, kinds, extra in fresh.lists["body"]:
                half.lists["body"].append((laid(metal, places, light, far), light, faces, kinds, extra))
        doors = [q[0][0] for q in (one.p["door_front"], one.p["door_mid"])]
        low, up = strip
        stops = [doors[0], doors[1], to]
        for a, b in zip(stops[:-1], stops[1:]):
            a, b = a - 0.012, b + 0.012
            for lo, hi, stuff in ((low, up, "police"), (low - 0.045, low - 0.018, "bill")):
                line = [w.s(a, lo), w.s(b, lo), w.s(b, hi), w.s(a, hi)]
                layer(0.0015, lambda to_: patch(to_, one, w, line, stuff, 0.005, 0.07 if fine else 0.3))
        if fine:  # the duck in a white field on the front door
            at = (doors[0] + doors[1]) / 2 - 0.01
            z, r = (low + up) / 2, emblem
            t = np.linspace(0, math.tau, 28, endpoint=False)
            layer(0.0030, lambda to_: patch(to_, one, w, [w.s(at + r * math.cos(a), z + r * math.sin(a)) for a in t], "ring", 0.0055, 0.06))
            layer(0.0045, lambda to_: drake(to_, one, w, w.s(at + 0.03, z - r * 0.38), r * 1.12, -1, eye=False))
            layer(0.0060, lambda to_: drake_eye(to_, one, w, w.s(at + 0.03, z - r * 0.38), r * 1.12, -1))
        bag.take(half.mirror())
        if not fine:
            return
        middle, high = w.s(name, (low + up) / 2), (up - low) * 0.74
        right, left = Bag(), Bag()
        words(right, "КРЯ", high, w, one.skin, middle, (-1, 0), (0, 1), narrow=1.0, far=0.003, on=metal)  # on the right one reads towards the nose
        words(left, "КРЯ", high, w, one.skin, middle, (1, 0), (0, 1), narrow=1.0, far=0.003, on=metal)
        words(right, "КРЯ", big, car.TOP, one.skin, (0, bonnet), (-1, 0), (0, -1), "police", 1.0, on=metal, close=0.10)
        if tail:
            words(right, "КРЯ", 0.10, w, one.skin, (w.ends[4], tail), (-1, 0), (0, 1), "ring", 1.0, on=metal)
        bag.take(right)
        bag.take(left, turn=np.diag([-1.0, 1.0, 1.0]))
    return put


def write_stuff(folder):
    with open(os.path.join(folder, "..", "escorts.json"), "w") as out:
        json.dump({"first": FIRST, "stuff": [[k, [*map(float, c)], float(p), float(r), float(m), st.SHINES.index(s)] for k, (c, p, r, m, s) in OWN.items()]}, out, indent=0)


# --- What a limousine shows off with -----------------------------------------------------------------

def curtains(panes):
    """Pleats behind these windows, drawn half, and darkness behind them."""
    def put(one, bag, fine):
        if not fine:
            return
        half, w = Bag(), one.wrap
        for i in panes:
            line = np.asarray(st.inset(soft([w.s(*q) for q in one.p["panes"][i]], 0.02), 0.004))
            low, high = line[:, 0].min(), line[:, 0].max()
            sheet(half, deeper(one.skin, 0.080), w, line, "dark", gap=0, hem=0, cell=0.5, turn=40, sag=0.02)
            many = 1 if st.EASE[0] > 1 else max(int((high - low) * 0.5 / 0.045), 2)
            for a, b in ((low, low + (high - low) * 0.27), (high - (high - low) * 0.27, high)):
                edges = np.linspace(a, b, many + 1)
                for k in range(many):
                    piece = st.between(line, edges[k] + 1e-4, edges[k + 1] - 1e-4)
                    sheet(half, deeper(one.skin, 0.030 + 0.012 * (k % 2)), w, piece, "curtain", gap=0, hem=0, cell=0.5, turn=40, sag=0.02)
        bag.take(half.mirror())
    return put


def aerials(one, bag, fine):
    """Three of them on the boot, as nobody knows what they are for."""
    if not fine:
        return
    for x, long in ((-0.45, 0.62), (0.0, 0.40), (0.45, 0.62)):
        y = one.p["tail"] + 0.30
        foot = lift(one.skin, car.TOP, [(abs(x), y)])[0] * [1 if x >= 0 else -1, 1, 1]
        turned(bag, [(0.0, 0.040), (0.016, 0.034), (0.026, 0.0)], "ink", 10, at=tuple(foot), axis="z")
        tube(bag, [foot + [0, 0, 0.03], foot + [0, -0.06, long * 0.5], foot + [0, -0.15, long]], 0.0032, "ink", 4)


def main(name, lines):
    """As car.main, and the table of the materials that only these cars have."""
    if "rounds" in lines:
        lines = lines | {"extras": [*lines.get("extras", ()), bulbs(lines["rounds"])]}
    car.main(name, lines)
    folder = car.kit_arguments(os.path.join("game/car/street", name))
    if "draft" not in folder:
        write_stuff(folder[0])
