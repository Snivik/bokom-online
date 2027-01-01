"""One corner of a car that never was, made on every machine of the factory. car.test.mjs builds it and lets puzzle.mjs
measure it; it is also the shortest example of how a car is put together.

    blender -b --factory-startup -P tools/car/blender/factory_try.py -- <folder>
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import factory as f  # noqa: E402
import kit  # noqa: E402
import numpy as np  # noqa: E402

MM = 0.001
AHEAD, UP, RIGHT = (0, 1, 0), (0, 0, 1), (1, 0, 0)


def corner():
    red, chrome = kit.paint("paint_red", (0.42, 0.018, 0.012), 0.25, coat=0.6, both=True), kit.paint("chrome", (0.66, 0.665, 0.67), 0.12, metal=1.0)
    glass, amber = kit.paint("glass", (0.02, 0.03, 0.03), 0.05), kit.paint("lens_turn", (0.9, 0.2, 0.01), 0.3)

    # Large surfaces, with few numbers: the flank with a crease in it, the deck, and the round edge between them
    flank = f.Height("x", [(-1.2, 1.7), (0.3, 1.0)], [[0.74, 0.79, 0.80, 0.77], [0.75, 0.80, 0.81, 0.78], [0.75, 0.80, 0.81, 0.78], [0.70, 0.76, 0.77, 0.74]])
    deck = f.Height("z", [(-0.8, 0.8), (0.3, 1.7)], [[0.90, 0.90, 0.80], [0.95, 0.94, 0.85], [0.95, 0.94, 0.85], [0.90, 0.90, 0.80]])
    y = np.linspace(1.7, -1.2, 300)
    line = np.stack([0 * y + 0.8, y, np.interp(y, [-1.2, 1.7], [0.62, 0.60])], -1)
    side = f.crease(flank, line, "x", 6 * MM, 10 * MM)
    skin = f.meet(side, deck, r=12 * MM)
    fold, edge = f.rows_of_crease(side, line, "x", 10 * MM), f.rows_of_edge(side, deck, 12 * MM, line + [-0.01, 0, 0.29])

    # Lines that parts share lie on the metal once, and each part keeps two millimetres away from them
    slant = f.unit([0.8, 0, 0.6])
    door_gap, bonnet_gap = f.lay(skin, [(0.8, 0.35, 0.30), (0.8, 0.35, 0.85)], RIGHT), f.lay(skin, [(0.60, 0.352, 0.9), (0.60, 1.5, 0.9)], UP)
    angles = np.linspace(0, np.pi, 30)
    arch = f.lay(skin, [(0.8, 0.78 + 0.33 * np.cos(a), 0.30 + 0.33 * np.sin(a)) for a in angles], RIGHT)
    front, foot = f.lay(skin, [(0.8, 1.5, 0.74), (0.8, 1.5, 0.30), (0.8, 1.11, 0.30)], RIGHT), f.lay(skin, [(0.8, 0.45, 0.30), (0.8, 0.354, 0.30)], RIGHT)
    over = lambda along, high: f.onto(skin, np.array([(0.70 + 0.06 * np.cos(q), along, high + 0.05 * np.sin(q)) for q in np.linspace(np.pi / 2, 0, 12)]), slant)
    wing = f.press("wing_fr", skin, slant, np.concatenate([
        f.aside(skin, bonnet_gap, 2 * MM)[1:-1], over(1.5, 0.78)[1:-1], front[:-1], arch, foot[1:-1], f.aside(skin, door_gap, 2 * MM)[1:-1], over(0.352, 0.85)[::-1][1:-1]]), red, rows=fold + edge)
    rest = f.lay(side, [(0.8, 0.348, 0.858), (0.8, -0.6, 0.88), (0.8, -0.6, 0.30), (0.8, 0.348, 0.30)], RIGHT)
    door = f.press("door_fr", side, RIGHT, np.concatenate([f.aside(skin, door_gap, -2 * MM), rest[1:-1]]), red, rows=fold)
    inner = f.aside(skin, bonnet_gap, -2 * MM)
    f.press("bonnet", deck, UP, f.lay(deck, np.concatenate([inner, (inner * [-1, 1, 1])[::-1]]), UP, closed=True), red, even=True)

    f.roll("moulding_fr", f.lay(side, [(0.8, 0.33, 0.845), (0.8, -0.59, 0.866)], RIGHT), side, f.dome(14 * MM, 5 * MM, 1 * MM), chrome)
    f.pane("glass_side_fr", f.cornered([(0.76, 0.20, 0.93), (0.76, -0.55, 0.93), (0.62, -0.50, 1.36), (0.62, -0.10, 1.36)], 0.03), glass)
    lamp = f.onto(side, np.array([[0.8, 1.40, 0.72]]), RIGHT)[0]
    f.cast("lamp_turn_r", f.cornered([(-0.04, -0.02), (0.04, -0.02), (0.04, 0.02), (-0.04, 0.02)], 4 * MM), 12 * MM, amber, at=lamp - np.array([1.5 * MM, 0, 0]), out=f.facing(side, lamp[None])[0])
    f.bolt("bolt_r", lamp + f.facing(side, lamp[None])[0] * 10.5 * MM, f.facing(side, lamp[None])[0], chrome, 6 * MM, 2 * MM, "cross")
    for part in (wing, door):
        f.mirrored(part)

    # What no machine makes
    wrong = {
        "undercut": lambda: f.press("no", flank, UP, f.lay(flank, [(0.8, 0, 0.35), (0.8, 0.3, 0.35), (0.8, 0.3, 0.55), (0.8, 0, 0.55)], RIGHT, closed=True), red),
        "torn": lambda: f.meet(side, deck, r=0.5 * MM),
        "crooked gap": lambda: f.press("no", side, RIGHT, [(0.9, 0, 0.4), (0.9, 0.2, 0.4), (0.9, 0.2, 0.6)], red),
        "ripples": lambda: f.Height("x", [(0, 1), (0, 1)], np.zeros((20, 20))),
        "twisted pane": lambda: f.pane("no", [(0, 0, 0), (0, 1, 0), (0.05, 1, 1), (0, 0, 1)], glass),
        "bubble": lambda: f.cast("no", f.cornered([(-0.05, -0.05), (0.05, -0.05), (0.05, 0.05), (-0.05, 0.05)], 0.01), 0.02, amber, swell=0.03),
        "stuck in the mould": lambda: f.cast("no", f.cornered([(-0.05, -0.05), (0.05, -0.05), (0.05, 0.05), (-0.05, 0.05)], 0.01), 0.02, amber, lean=0),
        "folded strip": lambda: f.roll("no", f.cornered([(0, 0, 0), (0, 0.2, 0), (0, 0.2, 0.2)], [0, 0.004, 0], closed=False, step=0.001), RIGHT, f.bar(0.03, 0.004), chrome, step=0.002),
    }
    for name, make in wrong.items():
        try:
            make()
            print("MADE", name)
        except f.Cannot as no:
            print("REFUSED", name, "-", no)


if __name__ == "__main__":
    folder = sys.argv[sys.argv.index("--") + 1]
    kit.fresh()
    corner()
    kit.bpy.ops.export_scene.gltf(filepath=os.path.join(folder, "factory_try.glb"), export_format="GLB", export_yup=True)
