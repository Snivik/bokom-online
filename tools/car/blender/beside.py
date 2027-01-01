"""Photo and model through the same camera, side by side, for any place on the photo.

    blender -b --factory-startup -P tools/car/blender/beside.py -- <id> <car.glb> <sheet.jpg> <photo,x,y,wide,high ...>
    blender -b --factory-startup -P tools/car/blender/beside.py -- <id> <car.glb> <sheet.jpg> front|side|rear|car_all

x, y, wide and high are in the photo's own dots. docs/cars/<id>/outside_cameras.json holds the cameras and the views by name. A
camera is three numbers for how it is turned, three for where it stands, the lens, how the lens bends straight lines, and how
far the picture was cropped off its middle; points_off says how far the known points are off, in dots and in millimetres. The
cars on the photos sit on their springs differently, so each camera belongs to the body, not to the ground.
The sheet shows photos, so it stays on this computer.
"""
import json
import os
import sys

import numpy as np
import OpenImageIO as oiio

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
from sight import turned  # noqa: E402

MARGIN = 1.12  # the render is a little wider than the photo, or bending it like the lens would leave empty corners
WIDE = 1500  # dots of each picture on a sheet
SUN = {"front": (38, 60), "rear": (38, 240), "side": (42, 120), "car_all": (42, 60)}  # how high, and from where


class Camera:
    def __init__(self, one):
        c = np.array(one["camera"], float)
        self.wide, self.high = one["size"]
        self.turn, self.place, self.lens, self.bend, self.shift = turned(c[:3]), c[3:6], np.exp(c[6]), c[7], c[8]

    def dots(self, places):
        """Where places in space are seen on the photo."""
        seen = (np.asarray(places) - self.place) @ self.turn.T
        flat = seen[:, :2] / seen[:, 2:]
        flat = flat * (1 + self.bend * (flat**2).sum(1))[:, None]
        return flat * self.lens + [self.wide / 2, self.high / 2 + self.shift]

    def straight(self, flat):
        """Takes the bend of the lens out again."""
        out = flat
        for _ in range(12):
            out = flat / (1 + self.bend * (out**2).sum(-1))[..., None]
        return out

    def rays(self, dots):
        flat = self.straight((np.asarray(dots, float) - [self.wide / 2, self.high / 2 + self.shift]) / self.lens)
        ways = np.c_[flat, np.ones(len(flat))] @ self.turn
        return self.place[None].repeat(len(ways), 0), ways / np.linalg.norm(ways, axis=1)[:, None]

    def millimetres(self, places):
        """How much one dot of the photo is worth at these places."""
        return ((places - self.place) @ self.turn.T)[:, 2] / self.lens * 1000

    def as_the_lens(self, render, much):
        """A render, bent as the lens of the photo bends, `much` dots for each dot of the photo."""
        u, v = np.meshgrid((np.arange(round(self.wide * much)) + 0.5) / much, (np.arange(round(self.high * much)) + 0.5) / much)
        flat = self.straight(np.stack([(u - self.wide / 2) / self.lens, (v - self.high / 2 - self.shift) / self.lens], -1))
        x = (flat[..., 0] * self.lens + self.wide * MARGIN / 2) * much - 0.5
        y = (flat[..., 1] * self.lens + self.high * MARGIN / 2 + self.shift) * much - 0.5
        i, j = np.clip(x.astype(int), 0, render.shape[1] - 2), np.clip(y.astype(int), 0, render.shape[0] - 2)
        p, q = np.clip(x - i, 0, 1)[..., None], np.clip(y - j, 0, 1)[..., None]
        return render[j, i] * (1 - p) * (1 - q) + render[j, i + 1] * p * (1 - q) + render[j + 1, i] * (1 - p) * q + render[j + 1, i + 1] * p * q


def told(car):
    """What outside_cameras.json says: {"photos": name -> camera, "views": name -> places on photos}."""
    return json.load(open(os.path.join(ROOT, "docs", "cars", car, "outside_cameras.json")))


def scaled(picture, wide, high):
    region = oiio.ROI(0, wide, 0, high, 0, 1, 0, 3)
    return oiio.ImageBufAlgo.resize(oiio.ImageBuf(np.ascontiguousarray(picture[..., :3].astype(np.float32))), roi=region).get_pixels(oiio.FLOAT)


def render(camera, x, y, w, h, file, samples=48):
    """The model as the photo shows it, only the part x, y, w, h."""
    import kit
    c, scene = camera, kit.bpy.context.scene
    much = min(1.6, WIDE / w)
    size = (round(c.wide * MARGIN * much), round(c.high * MARGIN * much))
    pad = [(c.wide * (MARGIN - 1) / 2 + a) / (c.wide * MARGIN) for a in (x - 0.03 * c.wide, x + w + 0.03 * c.wide)], [(c.high * (MARGIN - 1) / 2 + a) / (c.high * MARGIN) for a in (y - 0.03 * c.wide, y + h + 0.03 * c.wide)]
    scene.render.use_border = True
    scene.render.border_min_x, scene.render.border_max_x = (min(max(v, 0), 1) for v in pad[0])
    scene.render.border_max_y, scene.render.border_min_y = (1 - min(max(v, 0), 1) for v in pad[1])
    kit.through(file, c.place.tolist(), c.turn.tolist(), c.lens / (c.wide * MARGIN), size, c.shift / (c.wide * MARGIN), samples=samples)
    scene.render.use_border = False
    whole = c.as_the_lens(oiio.ImageBuf(file).get_pixels(oiio.FLOAT), much)
    return whole[round(y * much) : round((y + h) * much), round(x * much) : round((x + w) * much), :3]


def sheet(car, views, cameras, file):
    rows, folder = [], os.path.dirname(os.path.abspath(file))
    for name, x, y, w, h in views:
        high = round(WIDE * h / w)
        photo = oiio.ImageBuf(os.path.join(ROOT, "reference/cars", car, "photos", name + ".jpg")).get_pixels(oiio.FLOAT, oiio.ROI(x, x + w, y, y + h))
        model = render(cameras[name], x, y, w, h, os.path.join(folder, f"{name}_{x}_{y}.png"))
        rows += [np.concatenate([scaled(photo, WIDE, high), np.ones((high, 12, 3), np.float32), scaled(model, WIDE, high)], 1), np.ones((12, 2 * WIDE + 12, 3), np.float32)]
    out = oiio.ImageBuf(np.ascontiguousarray(np.concatenate(rows[:-1]).astype(np.float32)))
    out.specmod()["CompressionQuality"] = 90
    out.write(file, "uint8")
    print("SHEET", file)


if __name__ == "__main__":
    import kit
    car, file, out, *which = kit.arguments()
    known = told(car)
    kit.fresh()
    kit.bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
    views = known["views"].get(which[0]) or [(one.split(",")[0], *map(int, one.split(",")[1:])) for one in which]
    kit.stage(sun=SUN.get(which[0], (42, 120)), strength=0.35)
    sheet(car, views, {name: Camera(one) for name, one in known["photos"].items()}, os.path.abspath(out))
