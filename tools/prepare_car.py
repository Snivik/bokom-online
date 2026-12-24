#!/usr/bin/env python3
"""Turn a downloaded car model into a light one for the game.

    python3 -I tools/prepare_car.py <name> <unpacked model folder>

Reads scene.gltf, drops what nobody sees, scales the car to its real length,
turns it to face -Z with its middle at the origin, and merges it into a few
named parts (see PARTS below). Flat colours share one small palette picture, so
a car costs few draw calls. Writes game/car/models/<name>/. The source folder is
only read. Needs macOS `sips` to shrink pictures; no other dependencies.
"""
import fnmatch, json, math, os, shutil, struct, subprocess, sys, zlib

# Parts every car has: body, inside, glass, lamps_front, lamps_rear, wheel.
# Rules are tried in order: (part, node patterns, material patterns). Part None drops it.
# "pivot" parts are kept separate so the game can move them.
CARS = {
    "2105": {
        "length": 4.13,
        "rules": [
            (None, "*", "engine* suspension* tubes wires under rearlight2 Material headlight2 turnsignals2"),
            (None, "Plane.055_* Plane.056_* Cylinder.033_* Plane.069_* Plane.046_*", "*"),
            ("wheel", "*", "wheels"),
            ("glass_front", "Plane.043_*", "glass1"),
            ("glass_side", "Plane.033_* Plane.035_* Plane.057_* Plane.034_*", "glass1"),
            ("glass_back", "*", "glass1"),
            ("lamps_front", "*", "headlight1 turnsignals"),
            ("lamps_rear", "*", "rearlight1"),
            ("steering", "Cylinder.027_* Cube.038_* Cube.037_* Plane.030_*", "*"),
            ("mirror", "Cube.052_*", "*"),
            ("mirror_faces", "*", "stuff"),
            ("wipers", "Cube.070_* Cube.071_* Cube.072_* Cube.073_*", "*"),
            ("cluster", "Plane.022_* Plane.028_* Cube.054_*", "*"),
            ("knobs", "Cube.043_*", "*"),
            ("bonnet", "Cube.005_*", "*"),
            ("doors", "Cube.002_* Cube.003_* Cube.080_* Cube.081_*", "*"),
            ("inside", "*", "salon* doorcards chairs plastic2 Material.001 material_0"),
            ("inside", "Cube.087_* Cube.089_* Cube.084_* Cube.086_* Cube.046_* Cube.047_* Cube.062_* Cube.088_* Cube.056_* Cylinder.031_* Cylinder.035_* Cylinder.003_* Cylinder.032_* Cylinder.028_* Plane.016_*", "*"),
            ("body", "*", "*")],
        "pivot": {"steering": "Cylinder.027_*", "mirror": "Cube.052_*", "knobs": "Cube.043_*"},
        "big": "carcass* salon3 salon5", "small": "seals signs lights rearlight1 plastic2 salon2 salon6 doorcards",
    },
    "2108": {
        "length": 4.006,
        "rules": [
            (None, "*", "engine2 suspension1 suspension2"), (None, "wires_* lights?glass?1* tire?trunk_*", "*"),
            ("wheel", "*", "wheels"), ("glass", "windows_*", "*"), ("lamps_front", "lights?glass*", "*"),
            ("inside", "*", "salon* trash inner_carcass"), ("body", "*", "*")],
        "split_lamps": True, "big": "carcass*", "small": "salon* trash glass2 outer1 inner_carcass wires_tubes_other",
    },
    "2101": {
        "length": 4.073,
        "rules": [
            (None, "Frame* Stab_* Registr_*", "Frame Interior_2 Blackback Registr"),
            ("wheel", "Wheel*", "*"), ("glass", "*", "Windows_glass"),
            ("lamps_front", "Light_*", "Light"), ("lamps_rear", "Light.001_*", "Light"),
            ("inside", "Interior* Door.006_* Door.007_* Body.003_*", "*"), ("body", "*", "*")],
        "big": "Paint_body", "small": "Chrom Number Zhiguli Panel Plastic Radiator Bump",
    },
    "uaz452": {
        "length": 4.36,
        "rules": [
            ("wheel", "Wheel?old_*", "*"), ("glass", "*", "Windows"),
            ("lamps_front", "Light_*", "Light"), ("inside", "Interior* Body.006_* Floor_*", "*"), ("body", "*", "*")],
        "split_lamps": True, "big": "Paint_body", "small": "Light Number Plastic Interior_6 Pain_bump",
    },
    "uaz469": {
        "length": 4.025,
        "rules": [
            ("wheel", "Wheel?old_*", "*"), ("glass", "*", "Windows"),
            ("lamps_front", "Light_*", "Light"), ("inside", "Interior* Floor*", "*"), ("body", "*", "*")],
        "split_lamps": True, "big": "Paint_body Roof", "small": "Light Number Radiator Pain_bump Interior_4 Paint_body_2",
    },
}


def fits(name, patterns):
    return any(fnmatch.fnmatchcase(name, p) for p in patterns.split(" "))


def times(a, b):  # 4x4, row major
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def local(node):
    if "matrix" in node:
        m = node["matrix"]
        return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
    x, y, z, w = node.get("rotation", [0, 0, 0, 1])
    s = node.get("scale", [1, 1, 1])
    t = node.get("translation", [0, 0, 0])
    r = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[r[i][j] * s[j] for j in range(3)] + [t[i]] for i in range(3)] + [[0, 0, 0, 1]]


def cofactor(m):  # moves normals correctly, also under uneven scale
    a = [row[:3] for row in m[:3]]
    c = lambda i, j: a[(i + 1) % 3][(j + 1) % 3] * a[(i + 2) % 3][(j + 2) % 3] - a[(i + 1) % 3][(j + 2) % 3] * a[(i + 2) % 3][(j + 1) % 3]
    return [[c(i, j) for j in range(3)] for i in range(3)]


def png(path, wide, tall, pixels):
    rows = b"".join(b"\0" + bytes(pixels[y * wide * 3:(y + 1) * wide * 3]) for y in range(tall))
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", wide, tall, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


class Car:
    def __init__(self, name, folder):
        self.name, self.spec, self.folder = name, CARS[name], folder
        with open(os.path.join(folder, "scene.gltf")) as f:
            self.g = json.load(f)
        uri = self.g["buffers"][0]["uri"]
        if os.path.basename(uri) != uri:
            sys.exit("unexpected buffer path: " + uri)
        with open(os.path.join(folder, uri), "rb") as f:
            self.data = f.read()
        self.parts = {}  # part -> material index -> [positions, normals, uvs, indices]
        self.pivots = {}

    def read(self, index):
        a = self.g["accessors"][index]
        view = self.g["bufferViews"][a["bufferView"]]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        kind, size = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}[a["componentType"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", width * size)
        if stride == width * size:
            flat = struct.unpack_from("<%d%s" % (a["count"] * width, kind), self.data, start)
            return flat if width == 1 else [flat[i:i + width] for i in range(0, len(flat), width)]
        rows = [struct.unpack_from("<%d%s" % (width, kind), self.data, start + i * stride) for i in range(a["count"])]
        return [r[0] for r in rows] if width == 1 else rows

    def gather(self):
        nodes, found = self.g["nodes"], []

        def walk(i, above, parent):
            node = nodes[i]
            here = times(above, local(node))
            if "mesh" in node:
                for p in self.g["meshes"][node["mesh"]]["primitives"]:
                    owner = parent if node.get("name", "").startswith("Object_") else node.get("name", "")
                    found.append((owner, self.g["materials"][p["material"]]["name"], p, here))
            for k in node.get("children", []):
                walk(k, here, node.get("name", ""))

        for i in self.g["scenes"][self.g.get("scene", 0)]["nodes"]:
            walk(i, [[float(r == c) for c in range(4)] for r in range(4)], "")
        # Real size, nose to -Z, middle of the car at the origin, wheels on the ground.
        low, high = [1e9] * 3, [-1e9] * 3
        placed = []
        for owner, material, p, m in found:
            points = [tuple(m[r][0] * v[0] + m[r][1] * v[1] + m[r][2] * v[2] + m[r][3] for r in range(3)) for v in self.read(p["attributes"]["POSITION"])]
            for v in points:
                for r in range(3):
                    low[r], high[r] = min(low[r], v[r]), max(high[r], v[r])
            placed.append(points)
        size = self.spec["length"] / (high[2] - low[2])
        middle, ground = (low[2] + high[2]) / 2, low[1]
        for (owner, material, p, m), points in zip(found, placed):
            part = next(rule[0] for rule in self.spec["rules"] if fits(owner, rule[1]) and fits(material, rule[2]))
            if part is None:
                continue
            points = [(-v[0] * size, (v[1] - ground) * size, -(v[2] - middle) * size) for v in points]
            c = cofactor(m)
            normals = []
            for n in self.read(p["attributes"]["NORMAL"]):
                v = [c[r][0] * n[0] + c[r][1] * n[1] + c[r][2] * n[2] for r in range(3)]
                long = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2) or 1.0
                normals.append((-v[0] / long, v[1] / long, -v[2] / long))
            uvs = self.read(p["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in p["attributes"] else [(0.0, 0.0)] * len(points)
            order = list(self.read(p["indices"])) if "indices" in p else list(range(len(points)))
            flipped = sum(c[0][j] * m[0][j] for j in range(3)) < 0
            if flipped:
                for i in range(0, len(order) - 2, 3):
                    order[i + 1], order[i + 2] = order[i + 2], order[i + 1]
                normals = [(-n[0], -n[1], -n[2]) for n in normals]
            if part in self.spec.get("pivot", {}) and fits(owner, self.spec["pivot"][part]):
                self.pivots[part] = points
            if part == "lamps_front" and self.spec.get("split_lamps"):
                halves = {"lamps_front": [], "lamps_rear": []}
                for i in range(0, len(order), 3):
                    halves["lamps_front" if points[order[i]][2] < 0 else "lamps_rear"] += order[i:i + 3]
                for half, some in halves.items():
                    self.add(half, p["material"], points, normals, uvs, some)
            else:
                self.add(part, p["material"], points, normals, uvs, order)

    def add(self, part, material, points, normals, uvs, order):
        bins = self.parts.setdefault(part, {}).setdefault(material, [[], [], [], []])
        new = {}
        for i in order:
            if i not in new:
                new[i] = len(bins[0])
                bins[0].append(points[i])
                bins[1].append(normals[i])
                bins[2].append(tuple(uvs[i][:2]))
            bins[3].append(new[i])

    def one_wheel(self):
        """Keep the front right wheel, centred, and remember where all four go."""
        allpoints = [v for b in self.parts["wheel"].values() for v in b[0]]
        places, radius = {}, 0.0
        for name, side, end in (("fl", -1, -1), ("fr", 1, -1), ("bl", -1, 1), ("br", 1, 1)):
            mine = [v for v in allpoints if v[0] * side > 0 and v[2] * end > 0]
            box = [(min(v[r] for v in mine), max(v[r] for v in mine)) for r in range(3)]
            places[name] = [(box[0][0] + box[0][1]) / 2, (box[1][0] + box[1][1]) / 2, (box[2][0] + box[2][1]) / 2]
            radius = max(radius, (box[1][1] - box[1][0]) / 2)
        at = places["fr"]
        old, self.parts["wheel"] = self.parts["wheel"], {}
        for material, b in old.items():
            keep = []
            for i in range(0, len(b[3]), 3):
                if all(b[0][k][0] > 0 and b[0][k][2] < 0 for k in b[3][i:i + 3]):
                    keep += b[3][i:i + 3]
            moved = [tuple(v[r] - at[r] for r in range(3)) for v in b[0]]
            if keep:
                self.add("wheel", material, moved, b[1], b[2], keep)
        self.places, self.radius = places, radius

    def set_pivots(self):
        """Move each movable part to its own origin. A steering wheel also gets its tilt."""
        self.frames = {}
        for part, points in self.pivots.items():
            mid = [(min(v[r] for v in points) + max(v[r] for v in points)) / 2 for r in range(3)]
            tilt = 0.0
            if part == "steering":  # the flat ring's thinnest direction, in the YZ plane
                my, mz = sum(v[1] for v in points) / len(points), sum(v[2] for v in points) / len(points)
                yy = sum((v[1] - my) ** 2 for v in points)
                zz = sum((v[2] - mz) ** 2 for v in points)
                yz = sum((v[1] - my) * (v[2] - mz) for v in points)
                tilt = 0.5 * math.atan2(2 * yz, yy - zz)  # angle of the long direction from +Y towards +Z
                mid[1], mid[2] = my, mz
            self.frames[part] = (mid, tilt)
            s, c = math.sin(tilt), math.cos(tilt)
            back = lambda v: (v[0], c * v[1] + s * v[2], -s * v[1] + c * v[2])  # undo a turn about X
            for b in self.parts[part].values():
                b[0] = [back([v[r] - mid[r] for r in range(3)]) for v in b[0]]
                b[1] = [back(n) for n in b[1]]

    def write(self, out):
        pictures = os.path.join(out, "textures")
        os.makedirs(pictures, exist_ok=True)
        g = self.g
        flat = {}  # material index -> palette cell
        new_materials, new_index, images, textures = [], {}, [], []

        def picture(ref, material, use):
            source = g["images"][g["textures"][ref["index"]]["source"]]["uri"]
            path = os.path.normpath(os.path.join(self.folder, source))
            if not path.startswith(os.path.normpath(self.folder) + os.sep):
                sys.exit("picture outside the model folder: " + source)
            pixels = 512 if fits(material, self.spec["small"]) else 2048 if fits(material, self.spec["big"]) else 1024
            if use != "colour":
                pixels = max(pixels // 2, 512)
            target = "%s_%s.jpg" % (material.replace(".", "_").lower(), use)
            if target not in images:
                probe = subprocess.run(["sips", "-g", "pixelWidth", path], capture_output=True, text=True, check=True).stdout
                have = int(probe.split("pixelWidth:")[1])
                subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "92", "-Z", str(min(pixels, have)), path, "--out", os.path.join(pictures, target)], capture_output=True, check=True)
                self.import_note(os.path.join(pictures, target), use == "bumps")
                images.append(target)
                textures.append({"source": len(images) - 1})
            return {"index": images.index(target)}

        for part in self.parts.values():
            for index in part:
                if index in new_index or index in flat:
                    continue
                m = g["materials"][index]
                p = m.get("pbrMetallicRoughness", {})
                if "baseColorTexture" not in p and "normalTexture" not in m:
                    flat[index] = len(flat)
                    continue
                pbr = {"baseColorFactor": p.get("baseColorFactor", [1, 1, 1, 1])[:3] + [1], "roughnessFactor": p.get("roughnessFactor", 1), "metallicFactor": p.get("metallicFactor", 1)}
                made = {"name": m["name"], "doubleSided": True, "pbrMetallicRoughness": pbr}
                if "baseColorTexture" in p:
                    pbr["baseColorTexture"] = picture(p["baseColorTexture"], m["name"], "colour")
                if "metallicRoughnessTexture" in p:
                    pbr["metallicRoughnessTexture"] = picture(p["metallicRoughnessTexture"], m["name"], "finish")
                if "normalTexture" in m:
                    made["normalTexture"] = picture(m["normalTexture"], m["name"], "bumps")
                new_index[index] = len(new_materials)
                new_materials.append(made)
        cells = max(len(flat), 1)
        if flat:
            colour, finish = [], []
            code = lambda v: round(255 * (12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055))
            line_a, line_b = [], []
            for index in sorted(flat, key=flat.get):
                p = g["materials"][index].get("pbrMetallicRoughness", {})
                line_a += [code(v) for v in p.get("baseColorFactor", [1, 1, 1, 1])[:3]] * 16
                line_b += [255, round(255 * p.get("roughnessFactor", 1)), round(255 * p.get("metallicFactor", 1))] * 16
            png(os.path.join(pictures, "flat_colour.png"), 16 * cells, 16, line_a * 16)
            png(os.path.join(pictures, "flat_finish.png"), 16 * cells, 16, line_b * 16)
            for use in ("colour", "finish"):
                self.import_note(os.path.join(pictures, "flat_%s.png" % use), False, False)
                images.append("flat_%s.png" % use)
                textures.append({"source": len(images) - 1})
            for index in flat:
                new_index[index] = len(new_materials)
            new_materials.append({"name": "flat", "doubleSided": True, "pbrMetallicRoughness": {"roughnessFactor": 1, "metallicFactor": 1, "baseColorTexture": {"index": len(images) - 2}, "metallicRoughnessTexture": {"index": len(images) - 1}}})
        blob, views, accessors, meshes, nodes = bytearray(), [], [], [], []

        def put(values, kind, shape, target, limits=None):
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": 4 * len(values), "target": target})
            blob.extend(struct.pack("<%d%s" % (len(values), kind), *values))
            width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[shape]
            accessors.append({"bufferView": len(views) - 1, "componentType": 5126 if kind == "f" else 5125, "count": len(values) // width, "type": shape, **(limits or {})})
            return len(accessors) - 1

        for part in sorted(self.parts):
            merged = {}
            for index, b in self.parts[part].items():
                into = merged.setdefault(new_index[index], [[], [], [], []])
                base = len(into[0])
                into[0] += b[0]
                into[1] += b[1]
                into[2] += [((flat[index] + 0.5) / cells, 0.5)] * len(b[0]) if index in flat else b[2]
                into[3] += [base + i for i in b[3]]
            primitives = []
            for material, b in merged.items():
                box = {"min": [min(v[r] for v in b[0]) for r in range(3)], "max": [max(v[r] for v in b[0]) for r in range(3)]}
                primitives.append({"material": material, "attributes": {
                    "POSITION": put([x for v in b[0] for x in v], "f", "VEC3", 34962, box),
                    "NORMAL": put([x for v in b[1] for x in v], "f", "VEC3", 34962),
                    "TEXCOORD_0": put([x for v in b[2] for x in v], "f", "VEC2", 34962)}, "indices": put(b[3], "I", "SCALAR", 34963)})
            meshes.append({"name": part, "primitives": primitives})
            node = {"name": part, "mesh": len(meshes) - 1}
            if part in self.frames:
                mid, tilt = self.frames[part]
                node["translation"] = mid
                node["rotation"] = [math.sin(tilt / 2), 0, 0, math.cos(tilt / 2)]
            nodes.append(node)
            count = sum(len(b[3]) // 3 for b in merged.values())
            print("  %-13s %6d triangles, %2d materials" % (part, count, len(merged)))
        for name, at in self.places.items():
            nodes.append({"name": "wheel_" + name, "translation": at})
        scene = {"asset": {"version": "2.0", "generator": "tools/prepare_car.py"}, "scene": 0, "scenes": [{"name": self.name, "nodes": list(range(len(nodes)))}],
                 "nodes": nodes, "meshes": meshes, "materials": new_materials, "textures": textures, "images": [{"uri": "textures/" + i} for i in images],
                 "accessors": accessors, "bufferViews": views, "buffers": [{"uri": "car.bin", "byteLength": len(blob)}]}
        with open(os.path.join(out, "car.bin"), "wb") as f:
            f.write(blob)
        with open(os.path.join(out, "car.gltf"), "w") as f:
            json.dump(scene, f, separators=(",", ":"))
        shutil.copyfile(os.path.join(self.folder, "license.txt"), os.path.join(out, "license.txt"))
        print("  wheel radius %.3f, places %s" % (self.radius, {k: [round(x, 3) for x in v] for k, v in self.places.items()}))
        print("  pivots %s" % {k: ([round(x, 3) for x in v[0]], round(math.degrees(v[1]), 1)) for k, v in self.frames.items()})

    @staticmethod
    def import_note(path, bumps, squeeze=True):
        """Tell Godot how to store the picture. It fills in the rest on import."""
        if not os.path.exists(path + ".import"):
            with open(path + ".import", "w") as f:
                f.write('[remap]\n\nimporter="texture"\n\n[params]\n\ncompress/mode=%d\ncompress/normal_map=%d\nmipmaps/generate=%s\ndetect_3d/compress_to=0\n' % (2 if squeeze else 0, 1 if bumps else 2, "true" if squeeze else "false"))


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in CARS:
        sys.exit(__doc__ + "\nKnown cars: " + ", ".join(CARS))
    print(sys.argv[1])
    car = Car(sys.argv[1], sys.argv[2])
    car.gather()
    car.one_wheel()
    car.set_pivots()
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    car.write(os.path.join(here, "game", "car", "models", sys.argv[1]))
