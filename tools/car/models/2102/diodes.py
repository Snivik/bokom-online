"""Tail lamps mended at home: the glass of the pylons is gone, and strips of diodes are stuck on a piece of plastic in their place.

    blender -b --factory-startup -P tools/car/models/2102/diodes.py -- <car.glb> game/car/models/diodes [picture.png]

`car.glb` is what car.py wrote. Out comes one object, `lamps_rear`, which the game puts in the place of the estate's own (CarKit: a
`load` may bring lamps). Everything else of the car is the ordinary estate. See docs/cars/2102/versions.md.

Such strips are cut after every third diode, and three hang on one resistor: when one dies, its two neighbours go too.
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "..")]
from glass import MM, tail  # noqa: E402  with estate and body, before everything of ../2101
import factory as f  # noqa: E402
import into_game  # noqa: E402
import kit  # noqa: E402
from shapes import block, curve, loft, outline, sweep  # noqa: E402

bpy = kit.bpy
BACK = (0, -1, 0)
FIELDS = (("brake", 0.683, 0.753, 4), ("tail", 0.762, 0.834, 3), ("turn", 0.843, 0.918, 3), ("tail", 0.930, 1.288, 2))  # z from and to, and how many strips beside each other
EVERY = 12.5 * MM  # from diode to diode
DEAD = {1: {("tail", 1, 1): (6, 9), ("tail", 0, 2): (0, 3)}, -1: {("tail", 1, 0): (15, 18), ("brake", 0, 3): (3, 6)}}  # side: field's name, its how-manieth, strip: from diode to diode
BARS = (0.757, 0.838, 0.922)  # z of the bright bars between the old glasses, which are part of the car and stand 11 mm high
KEPT = 0.677  # the glass for reversing was whole: below this everything stays


def paints():
    lit = {"tail": (0.42, 0.018, 0.012), "brake": (0.42, 0.018, 0.012), "turn": (0.60, 0.20, 0.015)}
    return {**{name: kit.paint("lens_diode_" + name, colour, 0.25) for name, colour in lit.items()}, "dead": kit.paint("lens_dead", (0.16, 0.10, 0.06), 0.3),
            "board": kit.paint("bucket", (0.33, 0.33, 0.30), 0.55), "strip": kit.paint("strip", (0.62, 0.60, 0.50), 0.5), "chip": kit.paint("chip", (0.02, 0.02, 0.02), 0.5),
            "tape": kit.paint("tape_blue", (0.012, 0.070, 0.300), 0.38), "red": kit.paint("wire_red", (0.35, 0.012, 0.010), 0.45), "black": kit.paint("wire_black", (0.012, 0.012, 0.013), 0.45)}


def edges(car):
    """x of the old glass's inner and outer edge at a height, from the glass itself."""
    at = np.concatenate([np.array([one.matrix_world @ v.co for v in one.data.vertices]) for name, one in car.items() if name in ("lamp_reverse_r", "lamp_brake_r", "lamp_tail_r", "lamp_turn_rear_r")])
    z = np.linspace(at[:, 2].min(), at[:, 2].max(), 40)
    near = [at[np.abs(at[:, 2] - one) < 0.012, 0] for one in z]
    return (lambda h: np.interp(h, z, [one.min() for one in near])), (lambda h: np.interp(h, z, [one.max() for one in near]))


def wrapped(inner, outer, at, slant, paint, rng, wide=18 * MM, over=5 * MM):
    """A turn of tape over lamp and frame. It is pulled tight over the bright edges and sinks in a little between them."""
    over_bar = min(abs(at - bar) for bar in BARS) < wide / 2
    share = np.linspace(-0.5, 0.5, 6)
    rows = []
    for s in np.linspace(0, 1, 15):
        z = at + slant * (s - 0.5) + share * wide * (1 + 0.05 * np.sin(7 * s + at * 90))
        l, r = inner(z) - 3.4 * MM - over, outer(z) + 3.4 * MM + over
        reach = min(s, 1 - s)
        high = np.interp(reach, [0, 0.03, 0.09, 0.16, 0.30, 0.5], [1.0, 4.5, 8.9, *([11.9] * 3 if over_bar else [8.9, 7.4, 7.0])]) * MM
        rows.append(tail(np.c_[l + (r - l) * s, z], high + rng.uniform(-0.25, 0.25, 6) * MM * (reach > 0.05)))
    return loft("tape", rows, paint, around=False, caps=False, look=BACK, smooth=60)


def wire(points, paint, thick=1.5 * MM):
    t = np.linspace(0, 2 * np.pi, 8, endpoint=False)
    return sweep("wire", curve(points, 0.006), np.c_[np.cos(t), np.sin(t)] * thick, paint, up=(0.3, 0.2, 1), smooth=60)


def lamp(inner, outer, pots, side):
    """Built on the right; for the left it is turned over afterwards. Each side was another evening, so nothing is the same."""
    rng, made, met = np.random.default_rng(40 + side), [], {}
    z = np.linspace(KEPT + 2 * MM, 1.296, 46)
    cut = lambda h, seed: 0.5 * MM * np.sin(h * 210 + seed) + 0.4 * MM * np.sin(h * 95 + 2 * seed)  # with scissors
    made.append(loft("board", [tail(np.c_[np.linspace(inner(h) + 0.6 * MM + cut(h, 1), outer(h) - 0.6 * MM + cut(h, 4), 5), np.full(5, h)], 3.2 * MM) for h in z], pots["board"], around=False, caps=False, look=BACK))
    for name, low, high, many in FIELDS:
        turn = met[name] = met.get(name, -1) + 1
        for k in range(many):
            a, b = low + rng.uniform(-1, 2) * MM, high + rng.uniform(-3, 1) * MM
            lean = rng.uniform(-1.3, 1.3) * MM
            x = lambda h: inner(h) + (outer(h) - inner(h)) * (k + 0.5) / many + lean * (2 * (h - a) / (b - a) - 1)
            line = np.linspace(a, b, max(3, int((b - a) / 0.02)))
            made.append(sweep("strip", tail(np.c_[x(line), line], 4.0 * MM), outline(-4 * MM, 4 * MM, -0.4 * MM, 0.4 * MM, 0.2 * MM, 1), pots["strip"], up=BACK))
            gone = DEAD[side].get((name, turn, k), (0, 0))
            for n, h in enumerate(np.arange(a + 5 * MM, b - 3 * MM, EVERY)):
                at, over = tail(np.array([[x(h), h], [x(h), h + 1 * MM]]), 5.3 * MM)
                up = f.unit(over - at)
                out = np.cross(up, (1, 0, 0))
                ways = [(1, 0, 0), out, up]
                made.append(block("diode", (5.0 * MM, 2.0 * MM, 5.0 * MM), at, pots["dead" if gone[0] <= n < gone[1] else name], 0, turn=ways))
                if n % 3 == 1:
                    made.append(block("chip", (1.6 * MM, 1.0 * MM, 2.6 * MM), at + up * EVERY / 2 - (out if out[1] < 0 else -out) * 0.9 * MM, pots["chip"], 0, turn=ways))
    for h, slant in {1: ((0.7575, 0.004), (0.924, -0.007), (1.118, 0.005), (1.288, 0.002)), -1: ((0.838, 0.006), (0.930, 0.003), (1.050, -0.012), (1.066, 0.008), (1.284, -0.003))}[side]:
        made.append(wrapped(inner, outer, h, slant, pots["tape"], rng))
    on = lambda x, h, high: tail(np.array([[x, h]]), high * MM)[0]
    if side < 0:  # the wires were too long, and hang out below
        for paint, by in (("red", 0.0), ("black", 0.005)):
            x = outer(0.70)
            made.append(wire([on(x - 0.014 - by, 0.755, 7), on(x - 0.008 - by, 0.715, 10), on(x + 0.001 - by, 0.660, 15), on(x - 0.010 - by, 0.585 + by, 17 + by * 400), on(x - 0.032, 0.562 + 2 * by, 16), on(x - 0.055 + by, 0.590, 11), on(x - 0.060 + by, 0.612, 3)], pots[paint]))
    else:  # and here they bridge a place where the strip had torn
        for paint, by in (("red", 0.0), ("black", 0.005)):
            x = (inner(1.0) + outer(1.0)) / 2 - 0.004 + by
            made.append(wire([on(x, 1.118, 6), on(x + 0.006, 1.085, 11), on(x + 0.012, 1.030 - by, 15), on(x + 0.004, 0.965 + by, 12), on(x - 0.002, 0.926, 6)], pots[paint]))
    return [f.mirrored(one) for one in made] if side < 0 else made


def look(car, others, whole, picture):
    """Pictures of both lamps on the car, to judge them before the game has them."""
    import corners
    for one in [*others, *(one for name, one in car.items() if name.startswith(("lamp_brake", "lamp_tail", "lamp_turn_rear", "lamp_reverse", "bulb_tail", "lamp_plate")))]:
        bpy.data.objects.remove(one)
    corners.studio(1.0)
    for name, x in (("right", 0.62), ("left", -0.62)):
        kit.shoot(picture.replace(".png", f"_{name}.png"), (x * 1.5, -3.6, 1.15), (x, -1.9, 0.95), (700, 1200), 110, samples=32)


def main():
    file, folder, picture = kit.arguments("", "game/car/models/diodes", "")
    kit.fresh()
    things, middle = into_game.opened(file)
    car = {one.name: one for one in things}
    inner, outer = edges(car)
    pots, pieces = paints(), []
    for name, one in car.items():
        for paint, places, light, number, bare in into_game.corners_of(one):
            if into_game.belongs(name, paint.name, places[:, 1].mean() > 0) != "lamps_rear":
                continue
            faces = places.reshape(-1, 3, 3)
            old = (faces[..., 2].mean(1) > KEPT) & (np.abs(faces[..., 0]).mean(1) > 0.45) & (not paint.name.startswith("mirror"))
            keep = np.repeat(~old, 3)
            if keep.any():
                pieces.append((paint, places[keep], light[keep], 0, bare[keep]))
    those = [one for side in (1, -1) for one in lamp(inner, outer, pots, side)]
    bpy.context.view_layer.update()
    pieces += [piece for one in those for piece in into_game.corners_of(one)]
    whole = into_game.merged("lamps_rear", pieces)
    print("lamps_rear: %d triangles" % len(whole.data.polygons))
    if picture:
        look(car, [*those, *(one for one in bpy.data.objects if one.type == "MESH" and one not in things and one not in those and one != whole)], whole, picture)
    where = np.array([v.co[:] for v in whole.data.vertices])
    whole.data.vertices.foreach_set("co", (where - middle).ravel())
    bpy.ops.object.select_all(action="DESELECT")
    whole.select_set(True)
    os.makedirs(folder, exist_ok=True)
    out = os.path.join(folder, "load.gltf")
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(out), export_format="GLTF_SEPARATE", use_selection=True, export_yup=True)
    kit.stamp(out)


if __name__ == "__main__":
    main()
