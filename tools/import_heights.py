#!/usr/bin/env python3
"""Takes the lie of the land from a height tile and writes it down for a map.

    python3 -I tools/import_heights.py tools/maps/x.json tile.tif [tile.tif ...] game/maps/x/heights.json

The tiles are plain GeoTIFFs in degrees with one number per pixel, such as those of FABDEM (the ground without houses
and trees, 30 m to a pixel; its terms are in CREDITS.md). They are big and stay out of the repository. A recipe may say
    "hills": {"smooth": 20, "times": 1.0, "zero": [x, z]}
how many metres of ground are smoothed into each other, how much steeper than real it gets, and which place is height 0.
The game lays the roads level across on top of this (TownPlan._lay_hills), so nothing here has to know where they run.
"""
import array, base64, json, math, struct, sys, zlib

CELL = 16 # metres from one number to the next in the file


class Tile:
    """One tile, read without any library: strips or squares, deflated or plain, whole or float numbers."""
    def __init__(self, path):
        f = self.raw = open(path, "rb").read()
        self.end = {b"II": "<", b"MM": ">"}[f[:2]]
        at, = struct.unpack(self.end + "I", f[4:8])
        tags = {}
        for i in range(struct.unpack(self.end + "H", f[at:at + 2])[0]):
            tag, kind, count = struct.unpack(self.end + "HHI", f[at + 2 + i * 12:at + 10 + i * 12])
            letter = {1: "B", 3: "H", 4: "I", 11: "f", 12: "d", 16: "Q"}.get(kind)
            if letter:
                where, long = at + 10 + i * 12, struct.calcsize("=%d%s" % (count, letter))
                if long > 4:
                    where, = struct.unpack(self.end + "I", f[where:where + 4])
                tags[tag] = struct.unpack("%s%d%s" % (self.end, count, letter), f[where:where + long])
        self.wide, self.tall, self.kind = tags[256][0], tags[257][0], (tags[258][0], tags.get(339, (1,))[0])
        if tags.get(259, (1,))[0] not in (1, 8, 32946) or self.kind not in ((32, 3), (16, 2), (16, 1)):
            sys.exit("%s: packed in a way this tool cannot read" % path)
        self.packed, self.before = tags.get(259, (1,))[0] != 1, tags.get(317, (1,))[0]
        self.bw, self.bh = tags.get(322, (self.wide,))[0], (tags.get(323) or tags.get(278) or (self.tall,))[0]
        self.places, self.longs = tags.get(324) or tags[273], tags.get(325) or tags[279]
        self.step, (self.west, self.north), self.read = tags[33550][:2], tags[33922][3:5], {}

    def holds(self, lat, lon):
        return self.west <= lon < self.west + self.wide * self.step[0] and self.north - self.tall * self.step[1] < lat <= self.north

    def block(self, k):
        if k not in self.read:
            raw = self.raw[self.places[k]:self.places[k] + self.longs[k]]
            raw = zlib.decompress(raw) if self.packed else raw
            size, out = self.kind[0] // 8, array.array({(32, 3): "f", (16, 2): "h", (16, 1): "H"}[self.kind])
            for r in range(len(raw) // (self.bw * size)):
                line = bytearray(raw[r * self.bw * size:(r + 1) * self.bw * size])
                if self.before == 3: # bytes sorted by weight, each the difference to the one before
                    for i in range(1, len(line)):
                        line[i] = (line[i] + line[i - 1]) & 255
                    line = bytes(line[(j if self.end == ">" else size - 1 - j) * self.bw + i] for i in range(self.bw) for j in range(size))
                elif self.before == 2:
                    whole = array.array("I" if size == 4 else "H", bytes(line))
                    for i in range(1, self.bw):
                        whole[i] = (whole[i] + whole[i - 1]) & (0xffffffff if size == 4 else 0xffff)
                    line = whole.tobytes()
                out.frombytes(bytes(line))
            self.read[k] = out
        return self.read[k]

    def cell(self, x, y):
        x, y = min(max(x, 0), self.wide - 1), min(max(y, 0), self.tall - 1)
        return self.block(y // self.bh * ((self.wide + self.bw - 1) // self.bw) + x // self.bw)[y % self.bh * self.bw + x % self.bw]

    def at(self, lat, lon):
        x, y = (lon - self.west) / self.step[0] - 0.5, (self.north - lat) / self.step[1] - 0.5
        i, j = math.floor(x), math.floor(y)
        a, b = x - i, y - j
        return (self.cell(i, j) * (1 - a) + self.cell(i + 1, j) * a) * (1 - b) + (self.cell(i, j + 1) * (1 - a) + self.cell(i + 1, j + 1) * a) * b


def smooth(rows, metres):
    """Each number becomes the mean of its surroundings, first along the rows, then across."""
    reach = math.ceil(metres * 2.5 / CELL)
    bell = [math.exp(-(i * CELL) ** 2 / 2 / metres ** 2) for i in range(-reach, reach + 1)]
    for _ in range(2):
        rows = [[sum(b * row[min(max(i + k - reach, 0), len(row) - 1)] for k, b in enumerate(bell)) / sum(bell) for i in range(len(row))] for row in rows]
        rows = [list(row) for row in zip(*rows)]
    return rows


def main(recipe, tiles, target):
    recipe, tiles = json.load(open(recipe)), [Tile(path) for path in tiles]
    (lat, lon), size, hills = recipe["middle"], recipe["size"], recipe.get("hills", {})
    wide, tall = [math.ceil(v / CELL) for v in size]
    rows = []
    for j in range(tall):
        rows.append([])
        for i in range(wide):
            x, z = (i + 0.5) * CELL - size[0] / 2, (j + 0.5) * CELL - size[1] / 2
            here = lat - z / 111195, lon + x / 111320 / math.cos(math.radians(lat))
            tile = next((t for t in tiles if t.holds(*here)), None)
            if tile is None:
                sys.exit("no tile holds %.4f, %.4f" % here)
            rows[-1].append(tile.at(*here))
    lost = sum(v < -400 for row in rows for v in row)
    if lost:
        sys.exit("%d places without a height" % lost)
    rows = smooth(rows, hills.get("smooth", 20)) if hills.get("smooth", 20) else rows
    x, z = hills.get("zero", [0, 0])
    zero, times = rows[int((z + size[1] / 2) / CELL)][int((x + size[0] / 2) / CELL)], hills.get("times", 1.0)
    whole = [round((v - zero) * times / 0.01) for row in rows for v in row]
    if max(map(abs, whole)) > 32767:
        sys.exit("more than 327 m up or down does not fit into the file")
    whole = [v - (whole[k - 1] if k % wide else 0) for k, v in enumerate(whole)] # differences pack better
    data = b"".join(struct.pack("<h", (v + 32768) % 65536 - 32768) for v in whole)
    json.dump({"hills": {"cell": CELL, "wide": wide, "tall": tall, "zero_at": round(zero, 1), "bytes": len(data), "data": base64.b64encode(zlib.compress(data, 9)).decode()}}, open(target, "w"))
    print("%d x %d heights, %.0f to %.0f m above the sea, 0 is %.0f m" % (wide, tall, min(map(min, rows)), max(map(max, rows)), zero))


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:-1], sys.argv[-1])
