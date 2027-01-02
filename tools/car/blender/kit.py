"""What every car program needs in Blender: a clean start, turned shapes, paints, a stage, renders, export.

    blender -b --factory-startup -P tools/car/models/<id>/<part>.py -- [what] [folder for the results]

Written for Blender 5.2 LTS. Other versions name things differently, so stay with this one.
Metres. The nose points along +Y, right is +X, up is +Z. The exported file then has the nose along -Z
and Y up, as the game wants it.
"""
import hashlib
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

WANTED = (5, 2)


def arguments(*standard):
    """What stands behind the two dashes, filled up with the standard values."""
    given = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return [*given, *standard[len(given):]]


def fresh():
    if bpy.app.version[:2] != WANTED:
        raise SystemExit(f"this needs Blender {WANTED[0]}.{WANTED[1]}, not {bpy.app.version_string}")
    bpy.ops.wm.read_factory_settings(use_empty=True)


# --- Shapes ------------------------------------------------------------------------------------

def thing(name, corners, faces, paint=None, smooth=35.0):
    """An object from corners and faces. Edges sharper than `smooth` degrees stay visible."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(corners, [], faces)
    mesh.validate()
    made = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(made)
    if paint:
        mesh.materials.append(paint)
    mesh.shade_smooth()
    if smooth:
        mesh.set_sharp_from_angle(angle=math.radians(smooth))
    return made


def turned(name, line, paint=None, steps=128, closed=False, smooth=35.0):
    """A shape as from a lathe, round the X axis. `line` is a list of (radius, x). Going along it, the
    outside of the thing lies on the left hand when x grows to the right and the radius upwards."""
    corners, faces, rows = [], [], []
    for radius, x in line:
        if radius < 1e-6:
            rows.append([len(corners)] * steps)
            corners.append((x, 0.0, 0.0))
            continue
        rows.append(list(range(len(corners), len(corners) + steps)))
        for i in range(steps):
            turn = math.tau * i / steps
            corners.append((x, radius * math.sin(turn), radius * math.cos(turn)))
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
    for a, b in pairs:
        for i in range(steps):
            k = (i + 1) % steps
            face = [a[i], a[k], b[k], b[i]]
            faces.append([v for n, v in enumerate(face) if v not in face[:n]])
    return thing(name, corners, faces, paint, smooth)


def rounded(line, by, steps=4):
    """The same line with its inner corners rounded: what a press does to a sheet."""
    out = [line[0]]
    for before, here, after in zip(line, line[1:], line[2:]):
        a, b, c = Vector(before), Vector(here), Vector(after)
        cut = min(by, (a - b).length * 0.45, (c - b).length * 0.45)
        start, end = b + (a - b).normalized() * cut, b + (c - b).normalized() * cut
        for i in range(steps + 1):
            t = i / steps
            out.append(tuple(start.lerp(b, t).lerp(b.lerp(end, t), t)))
    return [*out, line[-1]]


def change(made, kind, **values):
    """Add a modifier."""
    step = made.modifiers.new(kind.title(), kind)
    for name, value in values.items():
        setattr(step, name, value)
    return step


def settle(made):
    """Work all modifiers into the mesh."""
    ready = bpy.data.meshes.new_from_object(made.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    made.modifiers.clear()
    made.data = ready
    return tidy(made)


def curves_of(action):
    """All curves of an action. Since Blender 5 they lie in the slots of its layers."""
    if hasattr(action, "fcurves"):
        return list(action.fcurves)
    return [curve for layer in action.layers for strip in layer.strips for bag in strip.channelbags for curve in bag.fcurves]


def tidy(made):
    """Weld what lies in one place and drop faces without an area, which cuts and bevels leave behind."""
    mesh = bmesh.new()
    mesh.from_mesh(made.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=2e-5)
    bmesh.ops.dissolve_degenerate(mesh, edges=mesh.edges, dist=2e-5)
    bmesh.ops.triangulate(mesh, faces=[one for one in mesh.faces if len(one.verts) > 4])
    mesh.to_mesh(made.data)
    mesh.free()
    return made


def cut(made, tool):
    """Take the shape of `tool` out of `made`."""
    change(made, "BOOLEAN", object=tool, operation="DIFFERENCE", solver="EXACT")
    settle(made)
    bpy.data.objects.remove(tool)


def light_from(made, uncut):
    """Normals of the uncut skin, so that reflections run across the cuts as if nothing were there."""
    change(made, "DATA_TRANSFER", object=uncut, use_loop_data=True, data_types_loops={"CUSTOM_NORMAL"}, loop_mapping="POLYINTERP_NEAREST", max_distance=0.0004, use_max_distance=True)
    settle(made)


def plate(name, lines, paint=None, high=1.0, edge=0.2):
    """A flat sign out of closed lines of (x, y): a line inside another one is a hole. All in millimetres, the result
    in metres. It stands `high` above z = 0 and has a small slope along its edges. Below it is open and runs on by
    `edge`, to be sunk into what it sits on."""
    flat = bpy.data.curves.new(name, "CURVE")
    flat.dimensions, flat.fill_mode = "2D", "BOTH"
    flat.extrude, flat.bevel_depth, flat.bevel_resolution, flat.offset = (high + edge) / 2 - edge, edge, 1, -edge
    for line in lines:
        spline = flat.splines.new("POLY")
        spline.points.add(len(line) - 1)
        for point, (x, y) in zip(spline.points, line):
            point.co = (x, y, 0, 1)
        spline.use_cyclic_u = True
    drawn = bpy.data.objects.new(name, flat)
    bpy.context.collection.objects.link(drawn)
    mesh = bpy.data.meshes.new_from_object(drawn.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(drawn)
    corners = [(v.co.x / 1000, v.co.y / 1000, (v.co.z + (high - edge) / 2) / 1000) for v in mesh.vertices]
    faces = [tuple(p.vertices) for p in mesh.polygons if any(corners[v][2] > -0.9 * edge / 1000 for v in p.vertices)]
    made = tidy(thing(name, corners, faces, paint, 20))
    made.data.set_sharp_from_angle(angle=math.radians(20))
    return made


def join(name, those):
    """One object out of several, each keeping its paint."""
    bpy.ops.object.select_all(action="DESELECT")
    for one in those:
        one.select_set(True)
    bpy.context.view_layer.objects.active = those[0]
    bpy.ops.object.join()
    those[0].name = those[0].data.name = name
    return those[0]


# --- Paints ------------------------------------------------------------------------------------

def paint(name, colour, rough=0.5, metal=0.0, coat=0.0, both=False, dirt=None, dirt_much=0.0, grain=0.0, grain_size=400.0):
    """A material. `dirt` is a second colour that settles in patches, `grain` a fine unevenness.
    `both` is for thin sheets that are seen from both sides; on solid things it costs and flickers."""
    made = bpy.data.materials.new(name)
    made.use_backface_culling = not both
    nodes, links = made.node_tree.nodes, made.node_tree.links
    main = nodes["Principled BSDF"]
    main.inputs["Base Color"].default_value = (*colour, 1)
    main.inputs["Roughness"].default_value = rough
    main.inputs["Metallic"].default_value = metal
    main.inputs["Coat Weight"].default_value = coat
    main.inputs["Coat Roughness"].default_value = 0.04
    where = nodes.new("ShaderNodeTexCoord")
    if dirt:
        clouds = nodes.new("ShaderNodeTexNoise")
        clouds.inputs["Scale"].default_value, clouds.inputs["Detail"].default_value = 14.0, 8.0
        ramp = nodes.new("ShaderNodeMapRange")
        ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value, ramp.inputs["To Max"].default_value = 0.35, 0.75, dirt_much
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["A"].default_value, mix.inputs["B"].default_value = (*colour, 1), (*dirt, 1)
        links.new(where.outputs["Object"], clouds.inputs["Vector"])
        links.new(clouds.outputs["Fac"], ramp.inputs["Value"])
        links.new(ramp.outputs["Result"], mix.inputs["Factor"])
        links.new(mix.outputs["Result"], main.inputs["Base Color"])
    if grain:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = grain_size
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = grain, 0.0005
        links.new(where.outputs["Object"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], main.inputs["Normal"])
    return made


# --- Looking at it -------------------------------------------------------------------------------

def stage(sun=(42, 215), strength=0.10, floor=(0.085, 0.083, 0.08)):
    """Daylight as on the photos: sky, a grey yard, and houses for the chrome to mirror."""
    world = bpy.data.worlds.new("sky")
    bpy.context.scene.world = world
    nodes, links = world.node_tree.nodes, world.node_tree.links
    sky = nodes.new("ShaderNodeTexSky")
    sky.sun_elevation, sky.sun_rotation, sky.sun_size = math.radians(sun[0]), math.radians(sun[1]), math.radians(12)
    sky.sun_intensity = 0.35
    links.new(sky.outputs["Color"], nodes["Background"].inputs["Color"])
    nodes["Background"].inputs["Strength"].default_value = strength
    ground = thing("floor", [(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [(0, 1, 2, 3)], paint("yard", floor, 0.9, dirt=tuple(v * 1.7 for v in floor), dirt_much=1.0, grain=1.0, grain_size=160))
    wall = paint("wall", (0.62, 0.61, 0.58), 0.8)
    for x, y, wide, deep, high in [(26, 4, 6, 24, 8), (30, -26, 8, 16, 13), (-9, 6, 2, 30, 6), (4, 40, 40, 5, 7), (-6, -44, 30, 5, 11)]:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, high / 2))
        bpy.context.object.scale = (wide, deep, high)
        bpy.context.object.data.materials.append(wall)
    return ground


def camera(eye, at, lens=85.0, flat=None):
    """A camera at `eye` that looks at `at`. With `flat` it shows that many metres without perspective."""
    made = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    bpy.context.collection.objects.link(made)
    made.location = eye
    made.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    made.data.lens = lens
    made.data.clip_start = 0.01
    if flat:
        made.data.type, made.data.ortho_scale = "ORTHO", flat
    return made


def shoot(file, eye, at, size=(960, 960), lens=85.0, flat=None, samples=96):
    """Render to a file, on the graphics card if there is one."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    card = bpy.context.preferences.addons["cycles"].preferences
    for kind in () if "CPU" in os.environ else ("OPTIX", "CUDA", "HIP", "METAL"):
        try:
            card.compute_device_type = kind
            card.refresh_devices()
        except TypeError:
            continue
        if any(one.type == kind for one in card.devices):
            for one in card.devices:
                one.use = one.type == kind
            scene.cycles.device = "GPU"
            break
    scene.cycles.samples, scene.cycles.use_denoising = samples, True
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = os.path.abspath(file)
    scene.camera = camera(eye, at, lens, flat)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(scene.camera)
    print("RENDER", scene.render.filepath, scene.cycles.device)


def graphics_card():
    """Let the graphics card do the work, if there is one."""
    card = bpy.context.preferences.addons["cycles"].preferences
    for kind in () if "CPU" in os.environ else ("OPTIX", "CUDA", "HIP", "METAL"):
        try:
            card.compute_device_type = kind
            card.refresh_devices()
        except TypeError:
            continue
        if any(one.type == kind for one in card.devices):
            for one in card.devices:
                one.use = one.type == kind
            bpy.context.scene.cycles.device = "GPU"
            return kind


def through(file, place, turn, lens, size, shift=0.0, samples=48, look="AgX", clear=False):
    """Render through the camera of a photo. `turn` has as rows what is right, down and ahead for it, `lens` is the
    focal length as a share of the picture's width, `shift` how far the middle of the lens lies below the middle of
    the picture, as a share of the width too. With `clear` the background stays empty, for masks."""
    scene, made = bpy.context.scene, bpy.data.objects.new("photo", bpy.data.cameras.new("photo"))
    bpy.context.collection.objects.link(made)
    right, down, ahead = turn
    made.matrix_world = Matrix([[right[k], -down[k], -ahead[k], place[k]] for k in range(3)] + [[0, 0, 0, 1]])
    made.data.sensor_fit, made.data.sensor_width, made.data.lens, made.data.shift_y = "HORIZONTAL", 36.0, 36.0 * lens, shift
    made.data.clip_start, made.data.clip_end = 0.05, 300.0
    scene.render.engine = "CYCLES"
    graphics_card()
    scene.cycles.samples, scene.cycles.use_denoising = samples, look == "AgX"
    scene.view_settings.view_transform, scene.render.film_transparent = look, clear
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.image_settings.file_format, scene.render.filepath, scene.camera = "PNG", os.path.abspath(file), made
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(made)
    scene.render.film_transparent = False



def stamp(file):
    """Write into a .gltf what its .bin adds up to. Godot imports a model again only if the .gltf has changed. If nothing but
    places moved, all of it is in the .bin, and the game went on with the old model without a word."""
    with open(file) as told:
        model = json.load(told)
    with open(os.path.join(os.path.dirname(os.path.abspath(file)), model["buffers"][0]["uri"]), "rb") as data:
        model["asset"].setdefault("extras", {})["bin"] = hashlib.md5(data.read()).hexdigest()
    with open(file, "w") as told:
        json.dump(model, told, separators=(",", ":"), ensure_ascii=False)


def export(file, those):
    """Write some objects as the game wants them."""
    os.makedirs(os.path.dirname(os.path.abspath(file)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for one in those:
        one.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(file), use_selection=True, export_apply=True, export_yup=True, export_extras=True, export_attributes=True)
    print("EXPORT", os.path.abspath(file), sum(len(p.vertices) - 2 for one in those for p in one.data.polygons), "triangles")
