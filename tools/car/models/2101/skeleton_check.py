"""How well the lines of skeleton.py lie on the photos, as a table in millimetres and as a sheet to look at.

    <Blender's own Python> skeleton_check.py          the table
    <Blender's own Python> skeleton_check.py sheet    and reference/cars/2101/renders/skeleton.jpg

SCRATCH says where the sheet's pieces go.

skeleton_dots.json holds the edges as they were read off the photos, in dots of each photo. Readings marked `fresh`
had no part in finding the numbers, so they show whether the lines hold on a photo they have not seen.
"""
import json
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import beside  # noqa: E402
import skeleton  # noqa: E402

PHOTOS = beside.told("2101")["photos"]
CAR = os.path.join(beside.ROOT, "reference", "cars", "2101")

# Lines that go across the car are seen on both sides of its middle.
ACROSS = {"screen", "back", "bonnet_front", "bonnet_rear", "boot_front", "boot_rear", "grille"}
FRONT = {"bonnet_middle", "bonnet_rear", "bonnet_side", "bonnet_front", "seam_scuttle", "ring", "grille", "screen",
         "pillar_a_front"}
REAR = {"boot_middle", "boot_front", "boot_side", "boot_rear", "seam_deck", "seam_tail", "tail_middle", "wing_end", "back",
        "pillar_c_rear", "strip_c"}
COLOURS = {"gap": "#00e5ff", "bonnet": "#00e5ff", "boot": "#00e5ff", "flap": "#00e5ff", "seam": "#7dff5a",
           "window": "#ffe100", "bar": "#ffe100", "screen": "#ffe100", "back": "#ffe100", "pillar": "#ff8a00",
           "arch": "#ff4fd8", "gutter": "#ff4fd8", "strip": "#ff4fd8", "ring": "#ffe100", "grille": "#ffe100"}


def camera(name):
    one = beside.Camera(PHOTOS[name])
    return one, 1 if one.place[0] > 0 else -1


def misses(dots, line, one, side):
    """Millimetres from each dot to the line, square to it, measured where the line is."""
    places = line * [side, 1, 1]
    seen, worth = one.dots(places), one.millimetres(places)
    a, way = seen[:-1], np.diff(seen, axis=0)
    off = np.asarray(dots, float)[:, None] - a
    t = np.clip((off * way).sum(2) / ((way**2).sum(1) + 1e-12), 0, 1)
    far = np.linalg.norm(off - t[..., None] * way, axis=2)
    near, row = far.argmin(1), np.arange(len(far))
    way, off = way[near], off[row, near]
    return np.abs(way[:, 0] * off[:, 1] - way[:, 1] * off[:, 0]) / (np.linalg.norm(way, axis=1) + 1e-9) * worth[near]


def table():
    lines, out = skeleton.lines(), {}
    for one in json.load(open(os.path.join(HERE, "skeleton_dots.json"))):
        eye, side = camera(one["photo"])
        sides = [one["side"] or side] + ([-side] if one["line"] in ACROSS and not one["side"] else [])
        r = np.min([misses(one["dots"], lines[one["line"]], eye, s) for s in sides], axis=0)
        out.setdefault(one["line"], {}).setdefault(one["photo"] + ("*" if one["fresh"] else ""), []).append(r)
    rms = lambda r: float(np.sqrt(np.mean(np.concatenate(r)**2)))
    for name in skeleton.LINES:
        if name in out:
            row = out[name]
            print(f"{name:16}{rms([v for k in row for v in row[k]]):5.1f}   " + "  ".join(f"{k} {rms(row[k]):.1f}" for k in sorted(row)))
    print("mean miss in mm for each line, then photo by photo. * had no part in finding the line")


def picture(name, box, wide, out, thick=2.0, without=(), both=False, plain=False):
    """A piece of a photo with the lines over it. The box is in dots of the photo: left, top, right, bottom."""
    eye, side = camera(name)
    x, y = max(0, box[0]), max(0, box[1])
    right, low = min(eye.wide, box[2]), min(eye.high, box[3])
    k, draw = wide / (right - x), []
    for label, line in skeleton.lines().items():
        if plain or label in without:
            continue
        for s in {side, -side if both or label in ACROSS or label in ("ring", "bonnet_side", "boot_side") else side}:
            if not both and s != side and label == "back":
                continue  # its far end hides behind the pillar
            seen = " ".join(f"{a:.1f},{b:.1f}" for a, b in (eye.dots(line * [s, 1, 1]) - [x, y]) * k)
            colour = COLOURS.get(label.split("_")[0], "#ffffff")
            for ink, more in (("rgba(0,0,0,0.55)", 1.6), (colour, 0)):
                draw.append(f"push graphic-context fill none stroke {ink} stroke-width {thick + more} polyline {seen} pop graphic-context")
    draw.append(f"push graphic-context font-size {wide // 45} fill black text 15,{wide // 40 + 2} '{name}' fill white text 13,{wide // 40} '{name}' pop graphic-context")
    orders = out + ".mvg"
    with open(orders, "w") as f:
        f.write("\n".join(draw))
    photo = os.path.join(CAR, "photos", name + ".jpg")
    crop = f"{round(right - x)}x{round(low - y)}+{round(x)}+{round(y)}"
    subprocess.run(["magick", photo, "-crop", crop, "+repage", "-resize", f"{wide}x", "-draw", "@" + orders, "-quality", "92", out], check=True)
    os.remove(orders)
    return out


def sheet(scratch):
    os.makedirs(scratch, exist_ok=True)
    big = [("p353", (150, 380, 4487, 2500), REAR), ("p364", (0, 100, 4688, 3000), FRONT | {"arch_front", "flap"}),
           ("p019", (320, 60, 1640, 1130), REAR | {"window_rear", "bar_rear", "pillar_c_front", "gap_door_rear", "arch_rear", "flap", "wing_low_rear"}),
           ("p131", (0, 190, 1920, 1140), FRONT | {"arch_front", "flap"}), ("p196", (90, 90, 1130, 560), FRONT & REAR),
           ("p198", (230, 60, 1000, 720), set(skeleton.LINES) - FRONT - {"wing_edge", "gutter", "pillar_a_rear"})]
    close = [("p353", (1560, 640, 2460, 1300)), ("p353", (2520, 1330, 3420, 2060)), ("p364", (1150, 250, 2650, 1700)),
             ("p353", (1020, 860, 1520, 1230))]
    made = [picture(n, box, 1900, f"{scratch}/big_{i}.jpg", 3.0, hidden, n == "p198") for i, (n, box, hidden) in enumerate(big)]
    for i, (n, box) in enumerate(close):
        hidden = REAR if n == "p353" else FRONT | {"flap"}
        made += [picture(n, box, 1900, f"{scratch}/plain_{i}.jpg", plain=True), picture(n, box, 1900, f"{scratch}/close_{i}.jpg", 2.0, hidden)]
    out = os.path.join(CAR, "renders", "skeleton.jpg")
    rows = [["(", *made[i:i + 2], "-background", "#202020", "+append", ")"] for i in range(0, len(made), 2)]
    subprocess.run(["magick", *(v for row in rows for v in row), "-background", "#202020", "-append", "-quality", "88", out], check=True)
    print(out)


if __name__ == "__main__":
    table()
    if "sheet" in sys.argv:
        sheet(os.environ.get("SCRATCH", os.path.join(CAR, "renders", "skeleton_pieces")))
