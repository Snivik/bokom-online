"""The passengers of the city bus: a child and a grown-up, sitting. One mesh each, and every part that moves is a material of its own, so that
the game can turn heads and lift arms in a shader (bus_folk.gdshader) and a whole bus full of them is two draws. Stylised like the other
people of the game: big folds, a knitted hat, a face that reads through a window at ten metres.

    blender -b --factory-startup -P tools/car/street/bus/folk.py -- game/car/street/bus
    blender -b --factory-startup -P tools/car/street/bus/folk.py -- x look

They sit on (0, 0, 0), look along +Y, arms hang down. Writes folk.gltf and folk.json (the table of materials, and where shoulders, elbows and necks are)."""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "blender"))
import street as st  # noqa: E402
from street import Bag, turned, tube, block  # noqa: E402

# name -> colour, roughness, which part of the body it moves with, whose dye it takes
PARTS = ["still", "head", "right", "left", "legs", "phone", "calm", "laugh", "pom", "plait"]
DYES = ["", "coat", "hat", "skin", "hair", "scarf"]
FOLK = {
    "coat": ((1, 1, 1), 0.85, "still", "coat"), "scarf": ((1, 1, 1), 0.95, "still", "scarf"), "legs": ((0.030, 0.034, 0.050), 0.9, "legs", ""),
    "sleeve_r": ((1, 1, 1), 0.85, "right", "coat"), "mitten_r": ((1, 1, 1), 0.95, "right", "hat"), "sleeve_l": ((1, 1, 1), 0.85, "left", "coat"), "mitten_l": ((1, 1, 1), 0.95, "left", "hat"),
    "face": ((1, 1, 1), 0.6, "head", "skin"), "cheek": ((1.0, 0.52, 0.45), 0.6, "head", "skin"), "hair": ((1, 1, 1), 0.7, "head", "hair"), "plait": ((1, 1, 1), 0.7, "plait", "hair"),
    "hat": ((1, 1, 1), 0.95, "head", "hat"), "rim": ((0.85, 0.83, 0.78), 0.95, "head", ""), "pom": ((0.90, 0.88, 0.84), 0.95, "pom", ""),
    "eye": ((0.010, 0.009, 0.010), 0.15, "head", ""), "glint": ((0.95, 0.95, 0.95), 0.3, "head", ""), "calm": ((0.28, 0.07, 0.06), 0.6, "calm", ""), "laugh": ((0.20, 0.015, 0.02), 0.5, "laugh", ""), "teeth": ((0.9, 0.88, 0.84), 0.4, "laugh", ""),
    "phone": ((0.012, 0.012, 0.014), 0.3, "phone", ""), "shine": ((0.45, 0.65, 1.0), 0.3, "phone", ""),
}
st.STUFF.clear()
st.STUFF.update({name: (one[0], 0, one[1], 0, None) for name, one in FOLK.items()})
st.NUMBER.clear()
st.PRINTED.clear()
st.NUMBER.update({name: i for i, name in enumerate(st.STUFF)})


def ball(bag, at, r, stuff, steps=12, rows=7, squash=(1, 1, 1), low=-90, high=90):
    """A round thing, or a slice of one, from `low` to `high` degrees of latitude."""
    one = Bag()
    a = np.radians(np.linspace(low, high, rows))
    turned(one, [(max(r * math.cos(t), 0.0), r * math.sin(t)) for t in a], stuff, steps, axis="z", smooth=60)
    bag.take(one, at, np.diag(np.asarray(squash, float)))


def lathe(bag, line, stuff, at=(0, 0, 0), deep=1.0, steps=12):
    one = Bag()
    turned(one, line, stuff, steps, axis="z", smooth=60)
    bag.take(one, at, np.diag([1.0, deep, 1.0]))


def arm(bag, shoulder, upper, fore, thick, side):
    """Hanging straight down; the game bends it at the elbow."""
    x, y, z = shoulder
    sleeve, glove = "sleeve_" + side, "mitten_" + side
    long = upper + fore
    path = [(x, y, z + 0.02), (x, y, z - upper * 0.5), (x, y, z - upper * 0.92), (x, y, z - upper * 1.08), (x, y, z - upper - fore * 0.5), (x, y, z - long)]
    tube(bag, path, thick, sleeve, 8)
    ball(bag, (x, y, z + 0.01), thick * 1.12, sleeve, 8, 5)
    lathe(bag, [(thick * 1.16, -0.022), (thick * 1.22, 0.0), (thick * 1.16, 0.022), (thick * 0.9, 0.026)], glove, (x, y, z - long), steps=8)
    ball(bag, (x, y, z - long - thick * 1.25), thick * 1.30, glove, 10, 6, (0.95, 0.62, 1.2))
    sign = -1 if side == "r" else 1
    ball(bag, (x + sign * thick * 1.15, y, z - long - thick * 0.85), thick * 0.55, glove, 7, 5, (1.0, 0.8, 1.3))


def figure(child):
    """Measures of a child of eight, its head a little too big; or of somebody grown up."""
    bag = Bag()
    s = 1.0 if child else 1.34
    wide = 1.0 if child else 0.93
    top = 0.37 * s
    # A quilted jacket: rolls one over the other
    line, rolls = [(0.0, -0.01), (0.118 * s, 0.0)], 4
    for i in range(rolls):
        z0, z1 = top * i / rolls * 0.97, top * (i + 1) / rolls * 0.97
        out = (0.158, 0.160, 0.152, 0.122)[i] * s
        line += [(out * 0.97, z0 + (z1 - z0) * 0.25), (out, z0 + (z1 - z0) * 0.55), (out * 0.93, z1)]
    line += [(0.060 * s, top + 0.012), (0, top + 0.014)]
    lathe(bag, line, "coat", deep=0.74, steps=14)
    lathe(bag, [(0.062, -0.03), (0.088, -0.018), (0.095, 0.004), (0.082, 0.026), (0.055, 0.03)], "scarf", (0, 0.004, top + 0.012), 0.95)
    block(bag, (0.055, 0.03, 0.13), (0.045, 0.094 * s + 0.010, top - 0.060), "scarf", 0.012, st.about("x", 14), fine=False)
    # The head
    r = 0.122 if child else 0.112
    h = np.array([0, 0.012, top + 0.125 + (0 if child else 0.015)])
    ball(bag, h, r, "face", 16, 10, (1.0, 0.96, 1.02 if child else 1.14))
    ball(bag, h + [0, -0.016, 0.012], r * 1.035, "hair", 14, 8, (1.0, 0.95, 1.02 if child else 1.1), -38, 90)
    face = lambda x, z: h + [x, 0.96 * math.sqrt(max(r * r - x * x - (z / 1.05) ** 2, 0)), z]
    for k in (-1, 1):
        ball(bag, face(k * 0.044, 0.008) + [0, -0.004, 0], 0.0165 if child else 0.0125, "eye", 8, 6, (0.95, 0.55, 1.30))
        ball(bag, face(k * 0.044 + 0.005, 0.015) + [0, 0.0055, 0], 0.0048, "glint", 5, 4)
        tube(bag, [face(k * 0.026, 0.043) + [0, 0.001, 0], face(k * 0.045, 0.050) + [0, 0.001, 0], face(k * 0.064, 0.043) + [0, 0.001, 0]], 0.0042, "hair", 4)
        if child:
            ball(bag, face(k * 0.068, -0.028) + [0, -0.006, 0], 0.020, "cheek", 8, 5, (1, 0.5, 0.85))
    ball(bag, face(0, -0.016) + [0, 0.002, 0], 0.0135 if child else 0.016, "cheek" if child else "face", 7, 5)
    tube(bag, [face(-0.020, -0.052) + [0, 0.001, 0], face(0, -0.054) + [0, 0.001, 0], face(0.020, -0.052) + [0, 0.001, 0]], 0.0042, "calm", 4)
    ball(bag, face(0, -0.054) + [0, -0.003, 0], 0.030, "laugh", 10, 6, (1.15, 0.35, 0.85))
    ball(bag, face(0, -0.043) + [0, 0.001, 0], 0.022, "teeth", 8, 4, (1.15, 0.35, 0.42))
    # A knitted hat with a turned-up rim, and for some a pompom
    hz = h + [0, -0.010, 0.036]
    lathe(bag, [(r * 1.00, -0.006), (r * 1.13, 0.000), (r * 1.15, 0.022), (r * 1.06, 0.044), (r * 0.96, 0.046)], "rim" if child else "hat", hz, 0.98, 14)
    lathe(bag, [(r * 1.03, 0.040), (r * 1.00, 0.068), (r * 0.80, 0.104), (r * 0.45, 0.128), (0, 0.134)], "hat", hz, 0.98, 14)
    ball(bag, hz + [0, 0, 0.158], 0.043, "pom", 9, 6)
    for k in (-1, 1):  # two plaits
        tube(bag, [h + [k * 0.108, -0.01, -0.03], h + [k * 0.128, 0.02, -0.09], h + [k * 0.122, 0.05, -0.155], h + [k * 0.115, 0.055, -0.20]], 0.019, "plait", 6)
    # Arms and legs
    shoulder, upper, fore = (0.142 * s * wide, 0.0, top - 0.055 * s), 0.155 * s, 0.150 * s
    for k, side in ((1, "r"), (-1, "l")):
        arm(bag, (k * shoulder[0], shoulder[1], shoulder[2]), upper, fore, 0.041 * (1 if child else 1.22), side)
        tube(bag, [(k * 0.065 * s, 0.02, 0.045), (k * 0.070 * s, 0.17 * s, 0.050), (k * 0.070 * s, 0.27 * s, 0.040), (k * 0.070 * s, 0.30 * s, -0.01), (k * 0.070 * s, 0.30 * s, -0.20 * s), (k * 0.070 * s, 0.30 * s, -0.31 * s)], 0.054 * (1 if child else 1.15), "legs", 7)
    turn = st.about("x", 38)
    at = np.array([0, 0.225 * s, 0.150 * s])
    block(bag, (0.070, 0.009, 0.140), at, "phone", 0.003, turn, fine=False)
    block(bag, (0.060, 0.002, 0.124), at + turn @ [0, -0.0056, 0], "shine", 0.0005, turn, fine=False)
    return bag, {"shoulder": [round(shoulder[0], 4), round(shoulder[2], 4), 0.0], "elbow": round(shoulder[2] - upper, 4), "neck": [0, round(top + 0.03, 4), 0], "eyes": round(float(h[2]), 3)}


def snowless():
    """The kit asks for these two when it writes."""
    st.NUMBER.update({"snow": 90, "swept": 91})


def main():
    given = sys.argv[sys.argv.index("--") + 1:]
    things, facts = {}, {"parts": PARTS, "dyes": DYES, "stuff": [[name, *one[0], one[1], PARTS.index(one[2]), DYES.index(one[3])] for name, one in FOLK.items()]}
    for name, child in (("child", True), ("grown", False)):
        things[name], facts[name] = figure(child)
        print("COUNT", name, things[name].count())
    if "look" in given:
        kit = st.kit
        kit.fresh()
        kit.stage()
        paints = st.paints_for()
        for name, x in (("child", -0.35), ("grown", 0.35)):
            tint = {"face": (0.62, 0.38, 0.28), "cheek": (0.62, 0.22, 0.17), "coat": (0.5, 0.05, 0.04), "sleeve_r": (0.5, 0.05, 0.04), "sleeve_l": (0.5, 0.05, 0.04), "hat": (0.04, 0.2, 0.5), "mitten_r": (0.04, 0.2, 0.5), "mitten_l": (0.04, 0.2, 0.5), "hair": (0.10, 0.04, 0.02), "plait": (0.10, 0.04, 0.02), "scarf": (0.7, 0.5, 0.05)}
            for part, colour in tint.items():
                paints[st.NUMBER[part]].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*colour, 1)
            st.to_mesh(name, things[name].whole(), paints).location = (x, 0, 0.6)
        folder = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "captures", "street"))
        kit.shoot(os.path.join(folder, "folk.png"), (0.5, 3.0, 1.35), (0, 0, 0.88), (1280, 800), 75, samples=32)
        return
    snowless()
    st.write(os.path.join(given[0], "folk.gltf"), things)
    with open(os.path.join(given[0], "folk.json"), "w") as out:
        json.dump(facts, out)


if __name__ == "__main__":
    main()
