#!/usr/bin/env python3
"""What differs between two models: parts that came or went, other numbers of triangles, other sizes.

    python3 tools/car/same.py <old.glb> <new.glb>

After a change to one part it shows that the others are as they were. It compares boxes and counts, not every corner.
"""
import json
import struct
import sys

LEAST = 2e-5  # metres


def parts(file):
    with open(file, "rb") as f:
        head = f.read(20)
        told = json.loads(f.read(struct.unpack("<I", head[12:16])[0]))
    made = {}
    for node in told["nodes"]:
        if "mesh" in node:
            pieces = told["meshes"][node["mesh"]]["primitives"]
            box = [told["accessors"][one["attributes"]["POSITION"]] for one in pieces]
            many = sum(told["accessors"][one["indices"]]["count"] // 3 for one in pieces)
            made[node["name"]] = many, [min(b["min"][k] for b in box) for k in range(3)] + [max(b["max"][k] for b in box) for k in range(3)]
    return made


old, new = map(parts, sys.argv[1:3])
print("gone:", *sorted(set(old) - set(new)))
print("new:", *sorted(set(new) - set(old)))
for name in sorted(set(old) & set(new)):
    moved = max(abs(a - b) for a, b in zip(old[name][1], new[name][1]))
    if old[name][0] != new[name][0] or moved > LEAST:
        print(f"{name}: {old[name][0]} -> {new[name][0]} triangles, its box moved by up to {moved * 1000:.2f} mm")
