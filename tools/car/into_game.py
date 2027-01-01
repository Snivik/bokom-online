"""Our own car made ready for the game: its many parts merged into the few that the game moves or lights.

    blender -b --factory-startup -P tools/car/into_game.py -- <car.glb> <folder> [triangles for one wheel] [car or inside]

Writes car.gltf and car.bin with the names that game/car/car_kit.gd looks for. The game keeps the origin on the ground in
the middle of the car's length, the model keeps it midway between the axles, so everything moves along by the difference.
Materials keep their names: the game dresses them by name. "shade" is a rough copy of the painted skin, floor and bumpers that
nobody sees and that casts the shadow, since every lamp nearby draws a shadow anew whenever the car moves.
Each point of the skin carries in red how near the next edge of the metal is, because that is where rust begins, in
green the number of its panel, so that the game can give a door another colour, and in blue how bare an accident has left it
(damage.py). Stickers ("sticker_…") stay as they are, with their place in the picture. With 0 triangles for a wheel none is written: a version of
a car that is there already takes that one's (`like` in CarKit.KINDS).

Whatever the model marks as "inside" comes twice. car.gltf has a rough copy of it, "inside", which is what others see through
the windows. inside.gltf has all of it for whoever sits in the car: "fixed", everything that stays where it is, then one object
for each thing that moves or is lit (OWN), with its origin where it turns; the windows as three panes; and "cast", which
nobody sees and which throws the shadows.
"""
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender"))
import kit  # noqa: E402

LIT = ("lens_", "bulb", "reflector", "mirror")  # whatever is behind or in a lamp's glass
SHADE, INSET = 5000, 0.012  # triangles of the copy that casts the shadow, and so far it lies inside, or it would darken the paint
WORN, REACH, TIGHT = ("body", "bonnet", "doors"), 0.045, 0.010  # parts that rust, how far from an edge it is felt, and how tight a bend counts as one
PANELS = ["", "wing_fl", "wing_fr", "wing_bl", "wing_br", "door_fl", "door_fr", "door_bl", "door_br", "bonnet", "boot", "roof", "panel_front", "panel_rear", "sill_l", "sill_r", "flap", "gate_l", "gate_r"]  # the same as in car_kit.gd
OWN = ("steering", "horn_ring", "stalk_", "needle_", "drum_", "key_lamps", "key_dials", "key_fan", "lever_", "ignition", "shifter", "handbrake", "pedal_", "lens_", "dial_face", "dial_glass", "mirror_inside", "mirror_face_l", "wiper_")
STAYS = ("ignition_lock", "handbrake_base", "wiper_axle")
STUCK = "sticker_"
PANES = {"glass_front": "glass_front", "glass_rear": "glass_back", "glass_side": "glass_side", "glass_quarter": "glass_side", "glass_gate": "glass_back"}
ROUGH, CAST = 36000, 16000  # triangles of the inside for others, and of the copy that throws shadows
WHEELS = {"wheel_fl": "wheel_fl", "wheel_fr": "wheel_fr", "wheel_rl": "wheel_bl", "wheel_rr": "wheel_br", "wheel_bl": "wheel_bl", "wheel_br": "wheel_br"}


def belongs(name, paint, ahead):
    """Which part of the game's car a piece goes to."""
    if paint.startswith(LIT):
        return "lamps_front" if ahead else "lamps_rear"
    if paint == "glass":
        return "glass"
    if name.startswith("door_"):
        return "doors"
    if name.startswith("bonnet"):
        return "bonnet"
    if name.startswith("wiper"):
        return "wipers"
    return "body"


def corners_of(thing, own=False):
    """Triangles of an object by material: places, light, a panel's number to be filled in and how bare it is, for each corner, in the world or
    in its own space."""
    mesh = thing.data
    mesh.calc_loop_triangles()
    many = len(mesh.loop_triangles)
    loops, kinds = np.empty(many * 3, np.int32), np.empty(many, np.int32)
    mesh.loop_triangles.foreach_get("loops", loops)
    mesh.loop_triangles.foreach_get("material_index", kinds)
    index = np.empty(len(mesh.loops), np.int32)
    mesh.loops.foreach_get("vertex_index", index)
    places, light = np.empty(len(mesh.vertices) * 3, np.float32), np.empty(len(mesh.loops) * 3, np.float32)
    mesh.vertices.foreach_get("co", places)
    mesh.corner_normals.foreach_get("vector", light)
    worn = np.zeros(len(mesh.vertices), np.float32)
    if "_HURT" in mesh.attributes:
        mesh.attributes["_HURT"].data.foreach_get("value", worn)
    places, light, worn = places.reshape(-1, 3)[index[loops]], light.reshape(-1, 3)[loops], worn[index[loops]]
    if not own:
        m = np.array(thing.matrix_world)
        places = places @ m[:3, :3].T + m[:3, 3]
        light = light @ np.linalg.inv(m[:3, :3])
        light /= np.maximum(np.linalg.norm(light, axis=1, keepdims=True), 1e-9)
    for k, slot in enumerate(thing.material_slots):
        some = np.repeat(kinds == k, 3)
        if some.any():
            # The importer makes a second "chrome.001" of a paint where meshes differ in what their corners carry. Each would cost a draw.
            yield bpy.data.materials.get(slot.material.name.split(".")[0], slot.material), places[some], light[some], 0, worn[some]


def merged(name, pieces):
    """One object from pieces of (material, places, light, number of the panel, how bare), a surface for each material."""
    materials = sorted({one[0].name for one in pieces})
    pieces = sorted(pieces, key=lambda one: one[0].name)
    places, light = np.concatenate([one[1] for one in pieces]), np.concatenate([one[2] for one in pieces])
    kinds = np.concatenate([np.full(len(one[1]) // 3, materials.index(one[0].name)) for one in pieces])
    panels = np.concatenate([np.full(len(one[1]), one[3]) for one in pieces])
    worn = np.concatenate([one[4] for one in pieces])
    # Corners that are the same place with the same light become one.
    key = np.concatenate([np.round(places * 1e5), np.round(light * 200), np.repeat(kinds, 3)[:, None], panels[:, None], np.round(worn * 100)[:, None]], 1).astype(np.int64)
    _, first, new = np.unique(key, axis=0, return_index=True, return_inverse=True)
    faces = new.reshape(-1, 3)
    good = (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(places[first].tolist(), [], faces[good].tolist())
    for one in materials:
        mesh.materials.append(bpy.data.materials[one])
    mesh.polygons.foreach_set("material_index", kinds[good].astype(np.int32))
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices(light[first].tolist())
    if panels.any():
        mesh.attributes.new("panel", "INT", "POINT").data.foreach_set("value", panels[first].astype(np.int32))
    if worn.any():
        mesh.attributes.new("bare", "FLOAT", "POINT").data.foreach_set("value", worn[first].astype(np.float32))
    made = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(made)
    return made


def casts(name, paint):
    # The floor too, or the sun shines in through the windows and out below.
    return paint == "paint_red" or name.startswith("floor") or (name.startswith("bumper") and paint == "chrome")


def shade(pieces, name="shade_", most=SHADE, inset=INSET):
    """A rough skin of few triangles, a little smaller than what it stands for."""
    made = merged(name, pieces)
    mesh = bmesh.new()
    mesh.from_mesh(made.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.0006)
    mesh.to_mesh(made.data)
    mesh.free()
    thinner(made, most)
    places, out = np.empty(len(made.data.vertices) * 3), np.empty(len(made.data.vertices) * 3)
    made.data.vertices.foreach_get("co", places)
    made.data.vertices.foreach_get("normal", out)
    made.data.vertices.foreach_set("co", places - out * inset)
    made.data.update()
    return made


def thinner(made, most):
    many = sum(len(p.vertices) - 2 for p in made.data.polygons)
    if many > most:
        kit.change(made, "DECIMATE", ratio=most / many)
        kit.settle(made)
    return made


def near_edges(made):
    """Red is 1 on an edge of the painted metal, a fold or a rim, and fades to 0 at REACH from it."""
    mesh = made.data
    painted = {i for i, one in enumerate(mesh.materials) if one.name == "paint_red"}
    welded = bmesh.new()
    welded.from_mesh(mesh)
    bmesh.ops.delete(welded, geom=[face for face in welded.faces if face.material_index not in painted], context="FACES")
    bmesh.ops.remove_doubles(welded, verts=welded.verts, dist=0.0004)
    edges = []
    for edge in welded.edges:
        if len(edge.link_faces) != 2:
            edges.append(edge)
            continue
        across = sum(face.calc_area() for face in edge.link_faces) / max(edge.calc_length(), 1e-6)  # from the middle of one face to that of the other
        if edge.calc_face_angle(0.0) > max(across / TIGHT, 0.12):
            edges.append(edge)
    spots = []
    for edge in edges:
        a, b = (one.co for one in edge.verts)
        spots += [a.lerp(b, k / n) for n in [max(int((b - a).length / 0.006), 1)] for k in range(n + 1)]
    tree = KDTree(len(spots))
    for i, at in enumerate(spots):
        tree.insert(at, i)
    tree.balance()
    shade = np.zeros((len(mesh.vertices), 4), np.float32)
    shade[:, 3] = 1
    for i, one in enumerate(mesh.vertices):
        shade[i, 0] = max(1 - tree.find(one.co)[2] / REACH, 0)
    if "panel" in mesh.attributes:
        panels = np.empty(len(mesh.vertices), np.int32)
        mesh.attributes["panel"].data.foreach_get("value", panels)
        shade[:, 1] = panels / 255
        mesh.attributes.remove(mesh.attributes["panel"])
    if "bare" in mesh.attributes:
        worn = np.empty(len(mesh.vertices), np.float32)
        mesh.attributes["bare"].data.foreach_get("value", worn)
        shade[:, 2] = worn
        mesh.attributes.remove(mesh.attributes["bare"])
    layer = mesh.color_attributes.new("near_edge", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", shade.ravel())
    mesh.color_attributes.active_color = layer
    welded.free()
    print("EDGES", made.name, len(edges), "mean", round(float(shade[:, 0].mean()), 3))


def opened(file):
    """All meshes of the model, and the middle of its length. A version without bumpers brings the middle of the whole car, "middle",
    and one with another tail that of the car whose cabin it has."""
    kit.fresh()
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(file))
    bpy.context.view_layer.update()
    things = [one for one in bpy.context.scene.objects if one.type == "MESH"]
    low = min((one.matrix_world @ v.co).y for one in things for v in one.data.vertices)
    high = max((one.matrix_world @ v.co).y for one in things for v in one.data.vertices)
    return things, np.array([0, next((one["middle"] for one in things if "middle" in one), (low + high) / 2), 0])


def stuck(name, those, middle):
    """All stickers as one object, which keeps what they show."""
    made = kit.join(name, those)
    kit.change(made, "TRIANGULATE")
    kit.settle(made)
    made.data.transform(made.matrix_world)
    made.matrix_world = kit.Matrix.Translation((-middle).tolist())
    bpy.context.view_layer.update()
    made.data.transform(made.matrix_world)
    made.matrix_world = kit.Matrix.Identity(4)
    return made


def for_the_driver(file, folder):
    """inside.gltf: see the top."""
    things, middle = opened(file)
    pieces, made, blades, soft, hard = {}, [], {}, [], []
    things = [one for one in things if not one.name.startswith(STUCK)]  # the street version has them all
    for one in things:
        name = one.name.split(".")[0]
        pane = next((to for start, to in PANES.items() if name.startswith(start)), None)
        if name.startswith("wiper_blade"):
            blades[name[-1]] = one
        if name.startswith(OWN) and not name.startswith(STAYS):
            own = one.matrix_world.copy()
            own.translation -= kit.Matrix.Translation(middle.tolist()).translation
            one.matrix_world = own
            made.append(one)
        if one.get("inside") or pane:
            for paint, places, *rest in corners_of(one) if one not in made else []:
                pieces.setdefault(pane or "fixed", []).append((paint, places - middle, *rest))
                if not pane and not name.startswith("visor"):  # a thin board right under the roof shades nothing but itself
                    (soft if name.startswith("seat") else hard).append((paint, places - middle, *rest))
    bpy.context.view_layer.update()
    for side, blade in blades.items():
        kit.join(f"wiper_{side}", [next(one for one in made if one.name == f"wiper_{side}"), blade])
        made = [one for one in made if one != blade]
    hard += [piece for one in made if one.name.startswith(("steering", "shifter", "handbrake")) for piece in corners_of(one)]
    made += [merged(part + "_", some) for part, some in pieces.items()]
    # Cushions are deep, so their copy can lie well inside: otherwise each flute would throw a jagged shadow on itself.
    made.append(kit.join("cast_", [shade(soft, "cast_", CAST // 4, 0.014), shade(hard, "cast_", CAST, 0.003)]))
    written(made, [one for one in bpy.context.scene.objects if one not in made], folder, "inside.gltf")


def written(made, old, folder, name):
    for one in old:
        try:
            bpy.data.objects.remove(one)
        except ReferenceError:  # joined to another
            pass
    for one in made:
        one.name = one.name.split(".")[0].removesuffix("_")
    os.makedirs(folder, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for one in made:
        one.select_set(True)
        if one.type == "MESH":
            print("PART", one.name, len(one.data.polygons), [m.name for m in one.data.materials])
        else:
            print("HUB", one.name, [round(v, 3) for v in one.location])
    bpy.ops.export_scene.gltf(filepath=os.path.join(os.path.abspath(folder), name), export_format="GLTF_SEPARATE", use_selection=True, export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    kit.stamp(os.path.join(os.path.abspath(folder), name))


def for_the_street(file, folder, wheel_most):
    """car.gltf: see the top."""
    things, middle = opened(file)
    pieces, dark, made, wheel = {}, [], [], None
    glued = [one for one in things if one.name.startswith(STUCK)]
    things = [one for one in things if one not in glued]
    if glued:
        made.append(stuck("stickers_", glued, middle))
    for one in things:
        name = one.name.split(".")[0]
        if name in WHEELS:
            hub = bpy.data.objects.new(WHEELS[name] + "_", None)
            hub.location = np.array(one.matrix_world.translation) - middle
            bpy.context.collection.objects.link(hub)
            made.append(hub)
            if WHEELS[name] == "wheel_fr":  # the one on the right is the pattern, the game turns it round for the left
                m = np.array(one.matrix_world)[:3, :3]
                wheel = [(paint, places @ m.T, light @ np.linalg.inv(m), *rest) for paint, places, light, *rest in corners_of(one, own=True)]
            continue
        for paint, places, light, _, worn in corners_of(one):
            part = "inside" if one.get("inside") else belongs(name, paint.name, places[:, 1].mean() > 0)
            pieces.setdefault(part, []).append((paint, places - middle, light, PANELS.index(name) if name in PANELS else 0, worn))
            if part != "inside" and casts(name, paint.name):
                dark.append((paint, places - middle, light, 0, worn))
    made += [merged(part + "_", some) for part, some in pieces.items()]
    for one in made:
        if one.name.split(".")[0].removesuffix("_") in WORN:
            near_edges(one)
        elif one.name.startswith("inside_"):
            thinner(one, ROUGH)
    if wheel_most:
        made.append(thinner(merged("wheel_", wheel), wheel_most))
    made.append(shade(dark))
    written(made, things, folder, "car.gltf")


if __name__ == "__main__":
    file, folder, wheel_most, *only = kit.arguments("", "", "24000")
    if only != ["inside"]:
        for_the_street(file, folder, int(wheel_most))
    if only != ["car"]:
        for_the_driver(file, folder)
