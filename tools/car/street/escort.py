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
    "curtain": ((0.110, 0.082, 0.048), 0, 0.85, 0, None),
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
        block(bag, (wide + 0.06, 0.27, 0.034), (0, y, top + 0.055), "ink", 0.012, fine=fine)
        for side, glass in ((-1, "blue_glass"), (1, "red_glass")):
            for k, (at, long) in enumerate(((0.195, 0.19), (0.420, 0.23))):
                block(bag, (long, 0.24, 0.082), (side * at, y, top + 0.114), glass, 0.020, fine=fine)
            tip = lambda p: np.stack([p[:, 0], p[:, 1] * (1 - 0.35 * (p[:, 0] * side > 0)), p[:, 2]], 1)
            block(bag, (0.10, 0.24, 0.082), (side * (wide / 2 - 0.045), y, top + 0.114), glass, 0.020, swell=tip, fine=fine)
            if fine:
                block(bag, (0.05, 0.16, 0.06), (side * 0.46, y, top + 0.018), "ink", 0.01)
        block(bag, (0.17, 0.235, 0.070), (0, y, top + 0.108), "alloy_dark", 0.016, fine=fine)
    return put


def bar_lamps(one, y, wide=1.18):
    top = roof_at(one, 0, y)
    return [((side * wide * 0.27, y, top + 0.114), (wide * 0.46, 0.246, 0.086), which, 5.2) for side, which in ((-1, BLUE), (1, RED))]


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


# --- The livery --------------------------------------------------------------------------------------

def words(bag, text, high, chart, skin, at, along, up, stuff="ring", narrow=0.86, far=0.005):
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
    flat = np.asarray(at, float) + p[:, :1] * np.asarray(along, float) + p[:, 1:] * np.asarray(up, float)
    places = lift(deeper(skin, -far), chart, flat)
    light = facing(skin, places)
    a, b, c = (places[list(k)] for k in zip(*faces))
    if np.sum(np.cross(b - a, c - a) * light[[f[0] for f in faces]]) < 0:
        faces = [f[::-1] for f in faces]
    bag.add(places, light, faces, stuff)


def patch(bag, one, chart, line, stuff, far=0.003):
    sheet(bag, deeper(one.skin, -far), chart, line, stuff, gap=0, hem=0, cell=0.3, turn=25, sag=0.004)


# The head of a drake, looking to +u, one unit high.
HEAD = [(-0.20, 0.0), (0.16, 0.0), (0.17, 0.16), (0.20, 0.32), (0.29, 0.42), (0.34, 0.56), (0.33, 0.72), (0.24, 0.90), (0.06, 0.99), (-0.13, 0.95), (-0.27, 0.80), (-0.30, 0.60), (-0.25, 0.40), (-0.20, 0.20)]
BILL = [(0.35, 0.69), (0.52, 0.60), (0.74, 0.55), (0.80, 0.49), (0.74, 0.44), (0.54, 0.45), (0.33, 0.49)]
RING = [(-0.215, -0.02), (0.175, -0.02), (0.170, -0.10), (-0.222, -0.10)]
BREAST = [(-0.225, -0.13), (0.172, -0.13), (0.26, -0.30), (-0.40, -0.30)]


def drake(bag, one, chart, at, high, along, eye=True):
    place = lambda line: soft([(at[0] + u * high * along, at[1] + v * high) for u, v in line], high * 0.03)
    for line, stuff in ((HEAD, "drake"), (BILL, "bill"), (RING, "ring"), (BREAST, "breast")):
        patch(bag, one, chart, place(line), stuff, 0.005)
    if eye:
        t = np.linspace(0, math.tau, 10, endpoint=False)
        patch(bag, one, chart, [(at[0] + (0.13 + 0.05 * math.cos(a)) * high * along, at[1] + (0.70 + 0.05 * math.sin(a)) * high) for a in t], "ring", 0.008)


def livery(head, strip, to, name, bonnet, tail, high=0.10, behind="drake"):
    """The drake on the front door, and behind its neck two boards along the side, one green and one orange, with the name of the service. `head` is where its
    neck ends and how big it is (y, z, size), `strip` from which height to which, `to` how far back, `name` where the middle of the name is, `bonnet` and `tail`
    where else it stands: how far ahead, and how high."""
    def put(one, bag, fine):
        w, half = one.wrap, Bag()
        at, z, size = head
        doors = [q[0][0] for q in (one.p["door_front"], one.p["door_mid"])]
        stops = [at - 0.26 * size - 0.03, *[g for g in doors if to < g < at - 0.3 * size], to]
        low, up = strip
        for a, b in zip(stops[:-1], stops[1:]):
            a, b = a - 0.010, b + 0.010
            for lo, hi, stuff in ((low, up, "drake"), (low - 0.060, low - 0.022, "bill")):
                patch(half, one, w, [w.s(a, lo), w.s(b, lo), w.s(b, hi), w.s(a, hi)], stuff)
        drake(half, one, w, w.s(at, z), size, -1, fine)
        bag.take(half.mirror())
        if not fine:
            return
        middle = w.s(name, (low + up) / 2)
        words(bag, "КРЯКВА", high, w, one.skin, middle, (-1, 0), (0, 1))  # on the right one reads towards the nose
        left = Bag()
        words(left, "КРЯКВА", high, w, one.skin, middle, (1, 0), (0, 1))
        bag.take(left, turn=np.diag([-1.0, 1.0, 1.0]))
        words(bag, "КРЯКВА", 0.17, car.TOP, one.skin, (0, bonnet), (-1, 0), (0, -1), "drake", far=0.011)
        words(bag, "КРЯКВА", 0.085, w, one.skin, (w.ends[4], tail), (-1, 0), (0, 1), behind, far=0.008)
    return put


def write_stuff(folder):
    with open(os.path.join(folder, "..", "escorts.json"), "w") as out:
        json.dump({"first": FIRST, "stuff": [[k, [*map(float, c)], float(p), float(r), float(m), st.SHINES.index(s)] for k, (c, p, r, m, s) in OWN.items()]}, out, indent=0)


# --- What a limousine shows off with -----------------------------------------------------------------

def curtains(panes):
    """Pleats behind these windows, drawn half."""
    def put(one, bag, fine):
        if not fine:
            return
        half, w = Bag(), one.wrap
        for i in panes:
            line = np.asarray(st.inset(soft([w.s(*q) for q in one.p["panes"][i]], 0.02), 0.004))
            low, high = line[:, 0].min(), line[:, 0].max()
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
    car.main(name, lines)
    folder = car.kit_arguments(os.path.join("game/car/street", name))
    if "draft" not in folder:
        write_stuff(folder[0])
