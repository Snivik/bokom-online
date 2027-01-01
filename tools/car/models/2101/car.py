"""Puts the 21011 together out of its parts, as docs/cars/2101/puzzle.json lists them.

    blender -b --factory-startup -P tools/car/models/2101/car.py -- [folder] [only group ...]

Writes car.glb. The groups are sheets, inner, below, trim, nose, tail, fittings, wheels, those of the inside (see INSIDE) and lining, which needs the
finished sheets. With some of them named, the file is called after them and the rest stays out. Where each measure comes from stands in docs/cars/2101/parts.md.
"""
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "blender"), HERE]
import colours  # noqa: E402
import below  # noqa: E402
import column  # noqa: E402
import dash  # noqa: E402
import dials  # noqa: E402
import doors_in  # noqa: E402
import fittings  # noqa: E402
import inner  # noqa: E402
import kit  # noqa: E402
import levers  # noqa: E402
import lining  # noqa: E402
import nose  # noqa: E402
import seats  # noqa: E402
import sheets  # noqa: E402
import surfaces  # noqa: E402
import tail  # noqa: E402
import trim  # noqa: E402
import wheels  # noqa: E402
from shapes import Metal  # noqa: E402

PROGRAM = os.path.abspath(__file__)  # what `fetch` runs again in other Blenders. A sister car puts its own here
INSIDE = {"dash": dash, "dials": dials, "column": column, "levers": levers, "seats": seats, "doors_in": doors_in, "covers": lining}
GROUPS = ("sheets", "inner", "below", "trim", "nose", "tail", "fittings", "wheels", *INSIDE, "lining")
# The sheets take longest. Each line is pressed by a Blender of its own, all at the same time, and takes about as long as the others.
PRESSES = (("wing_br",), ("wing_fr",), ("door_fr", "gutter_r"), ("door_br", "panel_rear"), ("bonnet", "flap", "sill_r"), ("side_r", "scuttle"), ("roof", "deck"), ("panel_front", "boot"))
# Where a part turns when it opens. Everything else has its origin in the middle of the car.
TURNS = {"door_f": (0.775, 0.655, 0.70), "door_b": (0.785, -0.235, 0.70), "bonnet": (0, 0.878, 0.950), "boot": (0, -1.565, 0.965), "flap": (0.746, -1.485, 0.840)}


def build(name, folder, paints):
    """The parts of one group, or the sheets named with commas between."""
    metal = Metal(surfaces.Metal().outside) if name in ("nose", "tail", "fittings") else None
    makers = {"inner": lambda: inner.make(surfaces.Metal(), paints), "below": lambda: below.make(paints), "trim": lambda: trim.make(paints), "nose": lambda: nose.make(metal, paints),
              "tail": lambda: tail.make(metal, paints, folder), "fittings": lambda: fittings.make(metal, paints), "wheels": lambda: wheels.make(paints), **{one: (lambda part=part: part.make(paints)) for one, part in INSIDE.items()}}
    return makers[name]() if name in makers else sheets.make(paints, names=name.split(","))


def fetch(name, folder, into):
    """Has another Blender build a group, and says what it could not do."""
    keep = os.environ.get("PARTS")  # a folder where finished parts stay: whoever works on one throws only that file away
    file = os.path.join(keep or into, name.split(",")[0] + ".blend")
    if keep and os.path.exists(file):
        return file
    done = subprocess.run([kit.bpy.app.binary_path, "-b", "--factory-startup", "--python-exit-code", "1", "-P", PROGRAM, "--", folder, "part", name, file + ".new"], capture_output=True, text=True)
    if done.returncode:
        raise RuntimeError(f"{name} was not built:\n{done.stdout[-1500:]}{done.stderr[-1500:]}")
    print("\n".join(line for line in done.stdout.splitlines() if line.startswith("CANNOT")), end="")
    os.replace(file + ".new", file)
    return file


def car(folder, groups=GROUPS):
    kit.fresh()
    paints, made = colours.inside(), []
    jobs = [",".join(names) for names in PRESSES] if "sheets" in groups or "lining" in groups else []
    jobs += [name for name in GROUPS if name in groups and name not in ("sheets", "lining")]
    with tempfile.TemporaryDirectory() as into, ThreadPoolExecutor(max(2, (os.cpu_count() or 4) * 3 // 4)) as crew:
        for job, file in zip(jobs, list(crew.map(lambda name: fetch(name, folder, into), jobs))):
            with kit.bpy.data.libraries.load(file) as (there, here):
                here.objects = there.objects
            for one in here.objects:
                kit.bpy.context.collection.objects.link(one)
                one["inside"] = job in INSIDE  # into_game.py treats the two kinds differently
                made.append(one)
    ours = {one.name: one for one in paints.values()}
    for other in list(kit.bpy.data.materials):  # each file brought its own pot of every paint
        first = ours.setdefault(re.sub(r"\.\d{3}$", "", other.name), other)
        if first != other:
            other.user_remap(first)
            kit.bpy.data.materials.remove(other)
    if "lining" in groups:
        skins = lining.skins(Metal(surfaces.Metal().outside), made, paints)
        for one in skins:
            one["inside"] = True
        made += skins
    for one in made:
        for name, at in TURNS.items():
            if one.name.startswith(name) and one.name not in ("bonnet_slots_r", "bonnet_slots_l", "boot_lock", "boot_seal", "flap_tray"):
                at = np.array(at) * [-1 if one.name.endswith("l") else 1, 1, 1]
                p = np.array([v.co[:] for v in one.data.vertices]) - at
                one.data.vertices.foreach_set("co", p.ravel())
                one.location = at
    kit.bpy.context.view_layer.update()
    return made


def count(made):
    many = {one.name: sum(len(p.vertices) - 2 for p in one.data.polygons) for one in made}
    print("TRIANGLES", sum(many.values()), dict(sorted(many.items(), key=lambda one: -one[1])[:25]))


def main(standard):
    folder, *some = kit.arguments(standard)
    quick = some == ["quick"]  # for the tests: the whole line, but with four wheels only. The whole car is checked by hand, see the skill
    some = ["wheels"] if quick else some
    if some[:1] == ["part"]:  # called by fetch above
        kit.fresh()
        those = build(some[1], folder, colours.inside())
        kit.bpy.data.libraries.write(some[2], set(those), fake_user=True)
        sys.exit()
    os.makedirs(folder, exist_ok=True)
    made = car(folder, some or GROUPS)
    count(made)
    # Under another name first: whoever reads car.glb meanwhile never finds half a file.
    ready, coming = os.path.join(folder, ("car" if quick else "_".join(some) or "car") + ".glb"), os.path.join(folder, "coming", "car.glb")
    kit.export(coming, made)
    os.replace(coming, ready)
    os.rmdir(os.path.dirname(coming))


if __name__ == "__main__":
    main("reference/cars/2101/model")
