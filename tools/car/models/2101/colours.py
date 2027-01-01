"""What the 21011 is made of: few paints, because each costs the game a draw.

No clouds in them, a glb would lose those, and only one picture, the prints of the inside. Rust, dirt and faded paint are the game's work.
"""
import os
import sys
import tempfile

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "blender"))
import kit  # noqa: E402

bpy = kit.bpy
RED = (0.42, 0.018, 0.012)


def paints():
    """Few, because each costs the game a draw. No pictures and no clouds in them: a glb would lose those. A lamp has its
    own, so that the game can light it."""
    glass = lambda name, colour, clear, rough=0.03: seen_through(kit.paint(name, colour, rough), clear)
    return {
        "red": kit.paint("paint_red", RED, 0.32, coat=0.6, both=True),
        "under": kit.paint("under", (0.012, 0.012, 0.013), 0.9, both=True),
        "chrome": kit.paint("chrome", (0.66, 0.665, 0.67), 0.15, metal=1.0),  # forty winters old: it still mirrors, but softly
        "alloy": kit.paint("alloy", (0.150, 0.148, 0.143), 0.56, metal=0.45),
        "mirror": kit.paint("mirror", (0.90, 0.90, 0.88), 0.25, metal=0.8),
        "rubber": kit.paint("rubber", (0.013, 0.013, 0.014), 0.55),
        "plate": kit.paint("plate", (0.74, 0.74, 0.72), 0.45),
        "quilt": kit.paint("quilt", (0.075, 0.066, 0.043), 0.95),
        "enamel": kit.paint("enamel", (0.30, 0.012, 0.012), 0.18, coat=0.8),
        "iron": kit.paint("rust_iron", (0.045, 0.034, 0.028), 0.85, metal=0.2),
        "tyre": kit.paint("tyre", (0.030, 0.029, 0.028), 0.78),
        "steel": kit.paint("wheel_steel", (0.378, 0.394, 0.400), 0.38, metal=0.55),
        "bronze": kit.paint("bronze", (0.36, 0.185, 0.085), 0.42, metal=1.0),
        "bulb": kit.paint("bulb", (0.80, 0.62, 0.30), 0.25),
        "pane": glass("glass", (0.020, 0.028, 0.026), 0.80),
        "lens": glass("lens_head", (0.85, 0.87, 0.86), 0.72),
        "side": glass("lens_side", (1.0, 0.30, 0.012), 0.40, 0.08),
        "park": glass("lens_park", (0.90, 0.90, 0.88), 0.50, 0.08),
        "turn": glass("lens_turn", (0.95, 0.145, 0.010), 0.38, 0.05),
        "tail": glass("lens_tail", (0.36, 0.004, 0.010), 0.25, 0.08),
        "brake": glass("lens_brake", (0.36, 0.004, 0.010), 0.25, 0.08),
        "reverse": glass("lens_reverse", (0.85, 0.86, 0.85), 0.55, 0.1),
        "reflector": kit.paint("reflector", (0.40, 0.006, 0.010), 0.12, coat=0.4),
        "number": glass("lens_number", (0.85, 0.84, 0.78), 0.45, 0.2),
    }


# The six windows under the dials, as they look unlit
WARN = {"brake_warn": (0.07, 0.006, 0.008), "oil": (0.06, 0.004, 0.006), "battery": (0.06, 0.004, 0.006), "lamps": (0.006, 0.055, 0.040), "turn_warn": (0.004, 0.050, 0.022), "beam": (0.022, 0.020, 0.13)}


def printed(name, rough, folder=None):
    """A paint that shows the picture with everything printed. It is drawn the first time it is asked for."""
    import prints
    file = os.path.join(folder or tempfile.gettempdir(), "prints.png")
    if folder or not os.path.exists(file) or os.path.getmtime(file) < os.path.getmtime(prints.__file__):
        file = prints.write(os.path.dirname(file))
    made = kit.paint(name, (1, 1, 1), rough)
    nodes, links = made.node_tree.nodes, made.node_tree.links
    picture = nodes.new("ShaderNodeTexImage")
    picture.image = kit.bpy.data.images.load(file, check_existing=True)
    links.new(picture.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return made


def inside():
    """The same for the inside. Grain of leatherette and rubber is finer than a triangle, so the game adds it by name."""
    glass = lambda name, colour, clear, rough=0.03: seen_through(kit.paint(name, colour, rough), clear)
    return {
        **paints(),
        "skin_black": kit.paint("skin_black", (0.020, 0.0205, 0.022), 0.52),
        "skin_tan": kit.paint("skin_tan", (0.40, 0.205, 0.075), 0.46),
        "skin_brown": kit.paint("skin_brown", (0.215, 0.070, 0.024), 0.42),  # the laced cover of the wheel
        "lining": kit.paint("lining_beige", (0.42, 0.355, 0.265), 0.75, both=True),
        "plastic": kit.paint("plastic_black", (0.016, 0.016, 0.017), 0.38),
        "plastic_light": kit.paint("plastic_grey", (0.16, 0.16, 0.165), 0.45),
        "flute": kit.paint("aluminium", (0.56, 0.545, 0.51), 0.34, metal=1.0),
        "print": kit.paint("print_white", (0.70, 0.70, 0.66), 0.6),
        "warm": kit.paint("mark_warm", (0.55, 0.02, 0.015), 0.4),
        "cold": kit.paint("mark_cold", (0.04, 0.13, 0.42), 0.4),
        "mat": kit.paint("rubber_mat", (0.017, 0.0165, 0.016), 0.72),
        "belt": kit.paint("belt", (0.022, 0.022, 0.024), 0.8),
        "ivory": kit.paint("ivory", (0.62, 0.60, 0.53), 0.4),
        "enamel_black": kit.paint("enamel_black", (0.009, 0.009, 0.010), 0.14, coat=0.5),
        "satin": kit.paint("satin", (0.50, 0.52, 0.54), 0.36, metal=0.8),
        "needle": kit.paint("needle", (0.80, 0.105, 0.012), 0.45),
        "dial_glass": glass("dial_glass", (0.9, 0.9, 0.9), 0.95),
        "prints": printed("prints", 0.62),
        **{f"lens_{name}": kit.paint(f"warn_{name}", colour, 0.12) for name, colour in WARN.items()},
        "pillar": kit.paint("pillar", (0.018, 0.018, 0.019), 0.6, both=True),
        "mirror_in": kit.paint("mirror_in", (0.62, 0.64, 0.66), 0.05, metal=1.0),
        "lens_cabin": kit.paint("lens_cabin", (0.62, 0.58, 0.48), 0.3),
        "crystal": glass("resin", (0.80, 0.83, 0.80), 0.85, 0.04),
        "rose": kit.paint("rose", (0.42, 0.008, 0.012), 0.4),
        "leaf": kit.paint("leaf", (0.02, 0.12, 0.02), 0.5),
    }


def seen_through(paint, clear):
    main = paint.node_tree.nodes["Principled BSDF"]
    main.inputs["Alpha"].default_value = 1 - clear
    paint.surface_render_method = "BLENDED"
    paint["clear"] = clear
    return paint


def real_glass():
    """For the pictures only, after the export: light goes through as in glass. The file keeps the simple kind, which
    the game can draw."""
    for paint in bpy.data.materials:
        if "clear" in paint and paint.name != "glass":  # the windows stay plain: light through two of them would be all grain
            main = paint.node_tree.nodes["Principled BSDF"]
            main.inputs["Alpha"].default_value = 1.0
            main.inputs["Transmission Weight"].default_value = min(1.0, 0.35 + paint["clear"])
            main.inputs["IOR"].default_value = 1.45 if paint.name != "glass" else 1.12
