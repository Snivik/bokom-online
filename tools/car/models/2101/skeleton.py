"""The lines that the parts of the 21011 share. Metal is hung on them, so two parts that meet cannot disagree.

Metres, the nose along +Y, right is +X, up is +Z, the ground is 0 and y = 0 lies midway between the axles. All lines
are those of the right side. The left side has the same ones with x turned round, and lines of the middle end at x = 0.

Pressed metal runs straight or has one even bend, so a line here is only that: ends and a bend, or corners with radii.
The numbers were found by least squares over edges read off fifteen photos, all lines of a group at once. A dot that
strays is the photo's fault and does not get a number of its own. How far the photos disagree stands in
docs/cars/2101/parts.md, and skeleton_check.py measures and draws it again.

    from skeleton import Skeleton
    car = Skeleton()
    car.lines()["wing_edge"]   # (many, 3) places
    car.flank(y, z)            # how far out the side of the car is
"""
import copy
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))


def most(a, b, soft):
    """The larger of two, with a rounding where they meet. On metal it looks like a radius of about 0.57 of soft."""
    near = np.maximum(soft - np.abs(a - b), 0) / soft
    return np.maximum(a, b) + near**3 * soft / 6


def fin_top(y):
    """How high the fin at the end of the rear wing stands: the line of the wing, straight on to the very end. Further
    forward it sinks into the wing, since the soft joint of the two would lift the line there. The owner settled this shape."""
    ahead = y + 1.93
    return 0.9215 + 0.0437 * (y + 2.13) - 0.039 * (ahead + np.sqrt(ahead**2 + 0.04**2))


LINES = {
    # the middle of the car
    "roof_middle": "The highest line of the roof, from the rubber of the windscreen to the rubber of the rear screen.",
    "bonnet_middle": "Middle of the bonnet: straight and falling, then one turn down to its lip over the grille.",
    "boot_middle": "Middle of the boot lid: straight and falling, then one turn down to its lip.",
    "tail_middle": "Middle of the rear panel, from the lid down to the bumper. It leans as in the old model: settled.",
    # the side
    "wing_edge": "The crisp edge along the top of wings and doors: straight to the nose, where it turns down and fades "
                 "beside the lamp. At the rear it runs on into the fin.",
    "wing_end": "Where the rear wing drops at its end: upright beside the lamp, then under with the slant of the tail.",
    "crease": "The fold under the door handles, from the front arch to the tail.",
    "window_line": "Lower edge of the bright moulding under the side windows. Straight from pillar to pillar.",
    "strip_c": "The bright strip that carries the window line on across the foot of the rear pillar to the rear screen.",
    "sill_strip": "Upper edge of the bright strip along the sill. The strip is 17 mm high and stands on the metal.",
    "sill_low": "Lower edge of the side between the wheels, parallel to the strip and tucked under. Joins the arches.",
    "wing_low_rear": "Lower edge of the rear wing behind its wheel, rising to the tail.",
    "arch_front": "Lip of the front wheel opening. At the front it turns round the low corner and runs on as the lower "
                  "edge of the wing, to the joint with the front panel under the bumper.",
    "arch_rear": "Lip of the rear wheel opening.",
    # the cabin
    "gutter": "Middle of the bright cover of the rain gutter: up the A-pillar, along the roof, down the rear pillar. Both "
              "feet are the points where the gaps of the doors begin.",
    "screen": "Outer edge of the windscreen's rubber, from the middle below round to the middle above.",
    "back": "Outer edge of the rear screen's rubber, the same way round. Its lower corner is sharp.",
    "window_front": "Opening of the front door's window, quarter pane and all.",
    "window_rear": "Opening of the rear door's window, quarter pane and all.",
    "bar_front": "The upright chromed bar between quarter pane and pane in the front door.",
    "bar_rear": "The same bar in the rear door.",
    "pillar_a_front": "Front side of the A-pillar: the straight part of the windscreen's edge.",
    "pillar_a_rear": "Rear side of the A-pillar: the gutter's cover from the foot to the turn into the roof.",
    "pillar_b_front": "Front side of the middle pillar, which is the frame of the front door: rear side of its window.",
    "pillar_b_rear": "Rear side of the middle pillar: front side of the rear door's window.",
    "pillar_c_front": "Front side of the rear pillar: the gutter's cover from the turn out of the roof to the foot.",
    "pillar_c_rear": "Rear side of the rear pillar: the straight part of the rear screen's edge.",
    # the gaps
    "gap_door_front": "Between front wing and front door, then along the bottom of that door.",
    "gap_door_middle": "Between the two doors, from the window line down.",
    "gap_door_frames": "The same gap further up, between the two window frames.",
    "gap_door_rear": "Between rear door and rear wing: down to the hip, along the arch, then along the bottom of the door.",
    "bonnet_rear": "Rear edge of the bonnet, from its corner to the middle.",
    "bonnet_side": "Side of the bonnet: nearly straight, then one even turn down to the corner above the lamp.",
    "bonnet_front": "The bonnet's lip over the grille, from the corner to the middle.",
    "boot_front": "Front edge of the boot lid, a thin seam behind the rear screen.",
    "boot_side": "Side of the boot lid: nearly straight, then one even turn down to its rear corner.",
    "boot_rear": "The boot lid's lip, from the corner to the middle.",
    "flap": "Gap round the fuel flap, right side only.",
    "seam_scuttle": "Weld from the foot of the A-pillar to the bonnet's corner. Smoothed over, so a gap of 0.",
    "seam_deck": "Weld from the corner of the rear screen to the corner of the boot lid. Also a gap of 0.",
    "seam_tail": "Joint of rear wing and rear panel, from the lid's corner down behind the lamp to the bumper.",
    # the nose
    "ring": "Outer edge of the chromed ring round the headlamp.",
    "grille": "Opening for the grille. Its frame is nearly flat. The end goes round the lamp and lies behind the ring.",
}

NUMBERS = {
    # x: greatest width, where, fall. z: height at y 0, slope, straight up to this y, fall in front of it.
    "wing_edge": {
        "x": [0.78179, 0.02253, 0.01711], "z": [0.90777, -0.00751, -0.927, 0.00424], "corner": 1.6133,
        "fades": [0.677, 1.6993, 0.7239], "round": 0.165, "tail": -2.13,
    },
    # x as above. z: height at y 0, slope, bend.
    "crease": {"x": [0.80788, 0.0759, 0.01976], "z": [0.58134, -0.02331, -0.00715], "ends": [-2.02, 0.9]},
    # Step above the crease, swell half way up, and how far the side tucks under 200 mm below the crease.
    "flank": {"step": 0.004, "swell": 0.008, "tuck": 0.0317},
    # Height at y 0 and slope. The bottom of both doors, parallel to the strip on the sill.
    "door_low": [0.387, -0.0233],
    # The slope is that of the wing's edge to within 3 mm a metre: the two run beside each other.
    "window_line": {"x": [0.72379, -0.00446, 0.01723], "z": [0.94998, -0.01357], "ends": [0.6, -1.09]},
    # Heights at y 0 and slopes.
    "sill_strip": {"z": [0.3573, -0.0257], "ends": [0.757, -0.795]},
    "sill_low": {"x": 0.709, "z": [0.2841, -0.0294]},
    # The rest of it: the first point is the end of the arch.
    "wing_low_rear": {"points": [[0.69, -1.86, 0.352], [0.655, -2.1, 0.41]], "round": 0.5},
    # y and z on the side, then the joint with the front panel under the bumper as x, y, z.
    "arch_front": {
        "points": [[0.8396, 0.2594], [1.0039, 0.6574], [1.3918, 0.6533], [1.5714, 0.3795]],
        "round": [0.2514, 0.323, 0.194], "out": 0.0053, "joint": [0.6394, 1.5961, 0.3312],
    },
    "arch_rear": {
        "points": [[-0.8599, 0.3094], [-0.944, 0.6355], [-1.388, 0.6298], [-1.5556, 0.352]], "round": [0.1675, 0.2813],
        "out": -0.008,
    },
    # Here door gap, wing, weld of the scuttle and gutter meet. Crossed from six photos.
    "foot_a": [0.7312, 0.648, 0.923],
    # Here rear door gap, strip and gutter meet. Crossed from six photos.
    "foot_c": [0.7055, -1.1165, 0.96],
    # Width under the gutter as greatest width, where, fall, and the height it is given at. Behind the door the pillar
    # turns in.
    "cabin": {"head": [0.6477, 0.1067, 0.0229], "at": 1.34, "turns_in": 0.38},
    # y and z of the four corners. `out` is the thickness of the cover, the only thing that stands on the cabin's
    # side.
    "gutter": {
        "low_a": [0.6281, 0.955], "top_a": [0.3716, 1.3442], "top_c": [-0.864, 1.3538], "low_c": [-1.1015, 0.985],
        "bend": 0.0135, "round": [0.1039, 0.1384], "out": 0.006,
    },
    # top: height, where highest, fall. The edge of the opening lies above the moulding by `lift`; rubber and glass
    # lie behind the frames.
    "windows": {"top": [1.3344, -0.4116, 0.0407], "lift": 0.0087, "in": 0.0067, "glass": 0.010},
    # y of the corners: front below, front above, rear above, rear below.
    "window_front": {"y": [0.5892, 0.3357, -0.1874, -0.1882], "round": [0.004, 0.03, 0.008, 0.005]},
    "window_rear": {"y": [-0.2727, -0.2594, -0.8673, -1.0777], "round": [0.005, 0.008, 0.1931, 0.004]},
    # y below and above.
    "bar_front": [0.3166, 0.3123],
    "bar_rear": [-0.8128, -0.8041],
    # y and z of the middle, below and above. corners: x below and above. bend: how far the corners lie off the
    # middle, as a share of the slope.
    "screen": {
        "foot": [0.8158, 0.9738], "top": [0.5068, 1.3798], "sweep": 0.33847, "corners": [0.715, 0.634],
        "bend": [0.0936, 0.06], "round": [0.0446, 0.1172],
    },
    "back": {
        "foot": [-1.4815, 0.9954], "top": [-1.155, 1.3828], "sweep": 0.30539, "corners": [0.6681, 0.5891],
        "bend": [0.0931, 0.0621], "round": [0.006, 0.1461],
    },
    # y at the wing's edge, at the crease and at the bottom.
    "gap_door_front": {"edge": 0.6682, "crease": 0.6746, "low": 0.6581, "round": 0.0411, "bend": 0.0031},
    "gap_door_middle": {"top": -0.2307, "foot": -0.2271, "edge": -0.2357, "crease": -0.251, "low": -0.2517},
    "gap_door_rear": {
        "edge": -1.109, "hip": [-1.0954, 0.712], "knee": [-0.9161, 0.6678], "low": -0.8165,
        "round": [0.0575, 0.2378, 0.0312],
    },
    # knee: where top and lip would meet without the turn.
    "bonnet": {
        "corner": [0.6376, 0.8181, 0.9333], "knee": [0.6266, 1.655, 0.8422], "lip": [0.6217, 1.7159, 0.7947],
        "bend": [0.0063, 0.0074], "round": 0.3568, "corner_middle": [0.873, 0.9625], "lip_middle": [1.7104, 0.7861],
        "power": 2.0,
    },
    # y of the lip is the settled slant of the tail and not from the photos.
    "boot": {
        "corner": [0.664, -1.505, 0.953], "knee": [0.6291, -2.1386, 0.9019], "lip": [0.6238, -2.1396, 0.8246],
        "bend": [-0.0004, 0.0084], "round": 0.1439, "corner_middle": [-1.5675, 0.99],
        "lip_middle": [-2.1677, 0.8338], "power": 2.5,
    },
    # Off the outline on p196, a little below it: the ridges hide the middle there. Only one photo, so a guess.
    "bonnet_middle": {"knee": [1.715, 0.857], "bend": 0.004, "round": 0.12},
    # From the outline on p196 and the old model. Also a guess.
    "boot_middle": {"knee": [-2.176, 0.927], "bend": 0.0, "round": 0.09},
    # Height above the straight line from screen to screen, flat in the middle. Found together with the crown of the
    # roof (34 mm lower at x 0.55) from its outline on ten photos.
    "roof_middle": {"rise": 0.07, "power": 4.3, "crown": [0.0975, 0.047]},
    # All from the old model: the slanted rear is settled.
    "tail": {
        "upright_to": 0.79, "low": [-2.036, 0.42], "bend": -0.018, "seam_low": [0.62, -2.052, 0.42],
        "middle_low": [-2.1008, 0.42], "middle_bend": -0.031,
    },
    # Not lines, but what the surfaces between them need (surfaces.py). slope: how steeply the strip beside the edge
    # rises inwards at the wing, how much it falls for each metre ahead, and between which y it turns.
    # steep: how steep the front face of the bonnet is, in degrees, in the middle and at its corner. roll: radius from top
    # to that face, the same way. nose: how far the metal lies behind the ring of the lamp, how it comes ahead above a
    # height and goes back below another. brow: radius under the lip, and on the wing beside the lamp.
    # falls_back: how far that face lies back 0.1 m outside of the bonnet. edge: radius of the wing's edge, the
    # radius beside the lamp, and between which y it grows. ridge: x and y of the fold in the bonnet.
    "top": {
        "slope": [0.47, 0.33], "turns": [0.62, 0.79], "steep": [80, 40], "roll": [0.06, 0.25],
        "nose": [0.004, 3.5, 0.74, 1.13, 0.56], "brow": [0.012, 0.058], "falls_back": 0.012,
        "edge": [0.008, 0.10, 1.52, 1.70],
        "ridge": [[0.283, 1.75], [0.318, 0.70]], "ridge_fades": [1.685, 0.07],
    },
    # The band under the grille, crossed from p353, p376, p378 and p019 in space. ridge: its height and how far forward it
    # stands in the middle, how round it is. sweep: how far it falls back to the sides. slopes: how it falls back above and below.
    # under: from which height down it tucks under, and how much. ends: how far from the lamp's middle it begins and
    # is full, between which x it runs out under the lamp, and between which heights behind the grille. slots: height below and above, and x of the two on the right.
    "band": {
        "ridge": [0.512, 1.7095, 0.010], "sweep": 0.072, "slopes": [1.15, 0.29], "under": [0.46, 0.7],
        "ends": [0.112, 0.150, 0.50, 0.58, 0.565, 0.615], "slots": [0.468, 0.493, [0.019, 0.195], [0.227, 0.404]], "low": 0.306,
    },
    # The same for the rear. beside: how steep the strip is where the cabin ends, and between which
    # y it turns to that; from there it goes level into the fin until `level`. fold: how wide the turn from strip to lid is
    # on each side, in front and at the tail. wall: x of the inner side of the fin, above which height it leans
    # out and how much. It leaves room for the lamp and is settled. round: radius from lid to tail in the middle and at
    # the corner, and that of the fin. field: x of the raised field in the lid, how much wider it gets for each metre, y of its
    # front edge, its corner, and between which y it runs out. panel: x and z of the edge of the shallow field between the lamps, its corner
    # and how deep it is.
    "rear": {
        "beside": [0.50, -1.02, -1.44], "level": [-1.35, -2.0], "fold": [0.037, 0.013],
        "wall": [0.646, 0.80, 0.11], "round": [0.085, 0.10, 0.007],
        "field": [0.277, 0.058, -1.585, 0.030, -2.00, -2.10], "panel": [0.596, 0.593, 0.05, 0.0055],
    },
    # y and z of the middles, radius and depth of the hollows for the fingers behind the door handles. From p353, p364, p131.
    "dish": {"front": [-0.107, 0.858], "rear": [-0.987, 0.861], "radius": 0.053, "deep": 0.010},
    # Radii: turn of the A-pillar, front edge of the roof, side of the roof, turn of the rear pillar to its screen.
    "house": {"pillar": 0.011, "brow": 0.02, "roof": 0.06, "rear": 0.020},
    # y and z: front above, rear above, rear below, front below.
    "flap": {"points": [[-1.4875, 0.8957], [-1.639, 0.8924], [-1.631, 0.7806], [-1.4774, 0.7838]], "round": 0.0156},
    # Degrees: leaning forward at the top, and turned outwards.
    "ring": {"middle": [0.586, 1.697, 0.6644], "radius": 0.1094, "lean": [6.0, 1.3]},
    # round_lamp: radius of the end round the lamp's middle. corner: x of the lower corner, z where it is cut off.
    # plane: y in the middle, sweep to the sides, lean.
    "grille": {
        "top": 0.7605, "low": 0.549, "round_lamp": 0.1202, "corner": [0.4785, 0.5721],
        "plane": [1.6728, -0.0762, 0.2287],
    },
}

# The face of our make, drawn by the owner: each front wing grows into a pointed fin with an air intake in it, and an upright
# lamp stands on the corner under it. docs/decisions/0008 tells why. A car wears it if these stand among its numbers.
FRONT = {
    # Ahead of this y the wing falls in less than the old car's, to make room for the lamp beside the headlamp.
    "flare": [0.75, 0.032],
    # from: y where the fin begins, far back. tip: y and how high the fin stands over the wing there. lean: how far the ridge
    # lies inside of the wing's edge at the tip. power: how it rises. wall: how far the inner side leans. foot: the inner side ends
    # at this x. bends: below this height the front is the plane of the headlamps, above it leans back by `back`. ridge: radius
    # along the ridge. corner: radius of the upright corner beside the lamp. nook: radius where the inner side meets the wing.
    "fin": {
        "from": 0.84, "tip": [1.600, 0.155], "lean": 0.056, "power": 1.45, "wall": 0.40, "foot": 0.653, "bends": [0.800, 0.020],
        "back": 0.95, "ridge": 0.006, "corner": 0.024, "nook": 0.012,
    },
    # The air intake: x and z of its corners on the slanting face of the fin, and the radius in them.
    "intake": {"points": [[0.6765, 0.8370], [0.7325, 0.8370], [0.7070, 0.9300]], "round": 0.004},
}

MANY = 40  # places along each stretch


# --- What a line can be -----------------------------------------------------------------------------------

def bow(a, b, bend=None, many=MANY, power=2.0):
    """From a to b, straight or in one even bend. `bend` says how far the middle lies off the straight line. A higher
    power keeps the middle calm and bends more towards the ends."""
    a, b, t = np.asarray(a, float), np.asarray(b, float), np.linspace(0, 1, many)[:, None]
    out = a + (b - a) * t
    if bend is not None:
        out = out + np.asarray(bend, float) * (1 - np.abs(2 * t - 1)**power)
    return out


def rounded(stretches, radii, many=12):
    """Stretches that meet in corners, each corner turned with its own radius."""
    out, last = [], np.asarray(stretches[0], float)
    for after, radius in zip(stretches[1:], radii):
        after = np.asarray(after, float)
        one, two = last[-1] - last[-2], after[1] - after[0]
        turn = np.arccos(np.clip(one @ two / np.linalg.norm(one) / np.linalg.norm(two), -1, 1))
        if turn < 1e-3 or radius <= 0:
            out.append(last[:-1])
            last = after
            continue
        off = radius * np.tan(turn / 2)
        p, to_p, head = cut_back(last[::-1], off)
        q, to_q, tail = cut_back(after, off)
        reach, t = 4 / 3 * np.tan(turn / 4) * radius, np.linspace(0, 1, many)[:, None]
        a, b = p - to_p * reach, q - to_q * reach
        out += [head[::-1][:-1], ((1 - t)**3 * p + 3 * (1 - t)**2 * t * a + 3 * (1 - t) * t * t * b + t**3 * q)[:-1]]
        last = tail
    return np.concatenate([*out, last])


def cut_back(line, much):
    """A line with so much taken off its start: the new start, which way it runs there, and what is left."""
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    much = min(much, far[-1] * 0.98)
    k = min(max(int(np.searchsorted(far, much, side="right")), 1), len(line) - 1)
    p = line[k - 1] + (line[k] - line[k - 1]) * (much - far[k - 1]) / (far[k] - far[k - 1])
    way = line[k] - line[k - 1]
    return p, way / np.linalg.norm(way), np.r_[[p], line[k:]]


def swell(n, y):
    """A width that is greatest at one place and falls off evenly to both ends."""
    most_, where, fall = n
    return most_ - fall * (np.asarray(y, float) - where)**2


# --- The car ----------------------------------------------------------------------------------------------

class Skeleton:
    names = LINES

    def __init__(self, numbers=None):
        self.n = copy.deepcopy(numbers or NUMBERS)

    # The side of the car is one sheet hung between edge and crease, so every gap on it is given by y and z alone.

    def edge_x(self, y):
        x = swell(self.n["wing_edge"]["x"], y)
        if "flare" in self.n:
            begins, much = self.n["flare"]
            x = x + much * np.maximum(np.asarray(y, float) - begins, 0)**2
        return x

    def fin_rises(self, y):
        """How high the front fin stands over the wing's edge, and how far its ridge lies inside of that edge."""
        n = self.n["fin"]
        t = np.clip((np.asarray(y, float) - n["from"]) / (n["tip"][0] - n["from"]), 0, 1.1)
        return n["tip"][1] * t**n["power"], n["lean"] * t * (2 - np.minimum(t, 1))

    def ridge(self, y):
        """The line on top of the front fin."""
        high, inside = self.fin_rises(y)
        return np.stack([self.edge_x(y) - inside, np.asarray(y, float), self.edge_z(y) + high], -1)

    def edge_z(self, y):
        """Straight, then falling evenly to the nose. Behind the door it meets the line of the fin."""
        start, slope, straight_to, fall = self.n["wing_edge"]["z"]
        return most(start + slope * y - fall * np.maximum(y - straight_to, 0)**3, self.fin_top(y), 0.004)

    def fin_top(self, y):
        return fin_top(y)

    def crease_x(self, y):
        return swell(self.n["crease"]["x"], y)

    def crease_z(self, y):
        start, slope, bend = self.n["crease"]["z"]
        return start + slope * y + bend * y * y

    def flank(self, y, z):
        """How far out the side is. It steps in a little above the crease and tucks under below it."""
        y, z = np.asarray(y, float), np.asarray(z, float)
        n, low, high, out = self.n["flank"], self.crease_z(y), self.edge_z(y), self.crease_x(y)
        u = (z - low) / (high - low)
        above = out - n["step"] + (self.edge_x(y) - out + n["step"]) * u + 4 * n["swell"] * u * (1 - u)
        return np.where(u > 0, above, out - n["tuck"] * (np.maximum(low - z, 0) / 0.2)**2)

    def on_flank(self, yz):
        return np.c_[self.flank(yz[:, 0], yz[:, 1]), yz]

    def door_low(self, y):
        start, slope = self.n["door_low"]
        return start + slope * y

    # The cabin is a second sheet, and only one: the frames of the doors, the middle pillar, the rear pillar and the side
    # of the roof lie in it, level with each other. Only the gutter's cover stands on it, by its own few millimetres, and
    # glass and rubber lie behind it. Above the gutter it goes on until the roof turns over.

    def window_z(self, y):
        start, slope = self.n["window_line"]["z"]
        return start + slope * y

    def cabin(self, y, z):
        """How far out the side of the cabin is. Behind the rear door it turns in towards the rear screen."""
        y, z, n = np.asarray(y, float), np.asarray(z, float), self.n["cabin"]
        u = (z - 0.966) / (n["at"] - 0.966)
        foot = swell(self.n["window_line"]["x"], y)
        (door_y, door_z), (top_y, top_z) = self.n["foot_c"][1:], self.n["gutter"]["top_c"]
        behind = np.maximum(door_y + (top_y - door_y) * (z - door_z) / (top_z - door_z) - y, 0)
        return foot + (swell(n["head"], y) - foot) * u - n["turns_in"] * behind**2

    def on_cabin(self, yz, out=0.0):
        return np.c_[self.cabin(yz[:, 0], yz[:, 1]) + out, yz]

    def on_screen(self, name, xt):
        """A screen is a sheet of glass bent one way only: x from the middle, t up its slope from 0 to 1."""
        n, (x, t) = self.n[name], np.asarray(xt, float).T
        foot, top = np.array(n["foot"]), np.array(n["top"])
        yz = foot + (top - foot) * t[:, None]
        return np.c_[x, yz[:, 0] + (-1 if name == "screen" else 1) * n["sweep"] * x**2, yz[:, 1]]

    def screen_edge(self, name):
        """Lower edge, side and upper edge of a screen, before the corners are turned."""
        n = self.n[name]
        (low, high), (sag, rise), x = n["corners"], n["bend"], np.linspace(0, 1, MANY)
        below, above = np.c_[low * x, -sag * x**2], np.c_[high * x, 1 - rise * x**2][::-1]
        return below, bow(below[-1], above[0]), above

    def window_edge(self, name):
        """The four sides of a side window, front one first. Both windows end above in the same even bend."""
        n, shared = self.n[name], self.n["windows"]
        highest, where, fall = shared["top"]
        foot_a, top_a, top_b, foot_b = n["y"]
        head = lambda y: highest - fall * (np.asarray(y, float) - where)**2
        low = lambda y: self.window_z(y) + shared["lift"]
        y = np.linspace(top_a, top_b, MANY)
        return (bow([foot_a, low(foot_a)], [top_a, head(top_a)]), np.c_[y, head(y)],
                bow([top_b, head(top_b)], [foot_b, low(foot_b)]), bow([foot_b, low(foot_b)], [foot_a, low(foot_a)]))

    @staticmethod
    def across(end, middle, power=2.0):
        """From a corner to the middle of the car, level and square to it there."""
        x = np.linspace(end[0], 0, MANY)
        q = np.abs(x / end[0])**power
        return np.c_[x, middle[0] + (end[1] - middle[0]) * q, middle[1] + (end[2] - middle[1]) * q]

    def lines(self):
        """All lines by name, each as places along it."""
        n, out = self.n, {}
        for group in (self.side, self.pillars, self.gaps, self.lids, self.nose):
            group(n, out)
        self.middle(n, out)
        return {name: out[name] for name in self.names}

    def side(self, n, out):
        e = n["wing_edge"]
        y = np.linspace(e["tail"], e["corner"], 160)
        edge = np.c_[self.edge_x(y), y, self.edge_z(y)]
        out["wing_edge"] = rounded([edge, bow(edge[-1], e["fades"])], [e["round"]])
        t = n["tail"]
        foot = [e["tail"], t["upright_to"]]
        under = bow(foot, t["low"], [t["bend"], 0])
        out["wing_end"] = self.on_flank(np.r_[bow([e["tail"], edge[0, 2]], foot, many=10)[:-1], under])
        y = np.linspace(*n["crease"]["ends"], 100)
        out["crease"] = np.c_[self.crease_x(y), y, self.crease_z(y)]
        w = n["window_line"]
        y = np.linspace(*w["ends"], 80)
        out["window_line"] = np.c_[swell(w["x"], y), y, self.window_z(y)]
        s = n["sill_strip"]
        y = np.linspace(*s["ends"], MANY)
        out["sill_strip"] = self.on_flank(np.c_[y, s["z"][0] + s["z"][1] * y])
        for name in ("arch_front", "arch_rear"):
            p = [np.array(v) for v in n[name]["points"]]
            yz = rounded([bow(a, b) for a, b in zip(p, p[1:])], n[name]["round"][:2])
            out[name] = self.on_flank(yz) + [n[name]["out"], 0, 0]
            # The foot is drawn in to the edge of the sill, which lies further under than the side of the wing.
            way = np.clip((out[name][:, 2] - p[0][1]) / (p[1][1] - p[0][1]), 0, 1)
            behind_foot = np.arange(len(way)) > way.argmax()
            out[name][:, 0] += (n["sill_low"]["x"] - out[name][0, 0]) * np.where(behind_foot, 0, 1 - way)**2
            if "joint" in n[name]:
                out[name] = rounded([out[name], bow(out[name][-1], n[name]["joint"])], n[name]["round"][2:])
        out["sill_low"] = bow(out["arch_front"][0], out["arch_rear"][0])
        low = [out["arch_rear"][-1], *(np.array(p) for p in n["wing_low_rear"]["points"])]
        out["wing_low_rear"] = rounded([bow(low[0], low[1]), bow(low[1], low[2])], [n["wing_low_rear"]["round"]])
        p = [np.array(v) for v in n["flap"]["points"]]
        half = (p[0] + p[3]) / 2
        sides = [bow(a, b) for a, b in zip([half, *p], [*p, half])]
        out["flap"] = self.on_flank(rounded(sides, [n["flap"]["round"]] * 4))

    def pillars(self, n, out):
        for name, front in (("screen", True), ("back", False)):
            below, side, above = self.screen_edge(name)
            squash = np.array([1, 0.55])  # so that a radius is round on the glass, whose slope is about 0.55 m long
            path = rounded([below * squash, side * squash, above * squash], n[name]["round"]) / squash
            out[name] = self.on_screen(name, path)
            out["pillar_a_front" if front else "pillar_c_rear"] = self.on_screen(name, side)
        g = n["gutter"]
        low_a, top_a, top_c, low_c = (np.array(g[k]) for k in ("low_a", "top_a", "top_c", "low_c"))
        a, roof, c = bow(low_a, top_a), bow(top_a, top_c, [0, g["bend"]]), bow(top_c, low_c)
        yz = self.on_cabin(rounded([a, roof, c], g["round"]), g["out"])
        out["gutter"] = rounded([bow(n["foot_a"], yz[0], many=6), yz, bow(yz[-1], n["foot_c"], many=6)], [0.02, 0.02])
        out["pillar_a_rear"] = np.r_[[n["foot_a"]], self.on_cabin(a, g["out"])]
        out["pillar_c_front"] = np.r_[self.on_cabin(c, g["out"]), [n["foot_c"]]]
        out["strip_c"] = bow(n["foot_c"], out["pillar_c_rear"][0])
        shared = n["windows"]
        for name, bar in (("window_front", "bar_front"), ("window_rear", "bar_rear")):
            front, over, rear, under = self.window_edge(name)
            half = len(under) // 2
            path = rounded([under[half:], front, over, rear, under[:half + 1]], n[name]["round"])
            out[name] = self.on_cabin(path, -shared["in"])
            foot, top = n[bar]
            head = np.interp(-top, -over[:, 0], over[:, 1])
            out[bar] = self.on_cabin(bow([foot, self.window_z(foot) + shared["lift"]], [top, head]), -shared["glass"])
            if name == "window_front":
                out["pillar_b_front"] = self.on_cabin(rear, -shared["in"])
            else:
                out["pillar_b_rear"] = self.on_cabin(front, -shared["in"])

    def gaps(self, n, out):
        """Each gap runs from its foot under the window straight over the wing's edge, then down the side."""
        def edge(y):
            return np.array([y, float(self.edge_z(y))])

        def down(foot, yz):
            start = np.array([float(self.edge_x(yz[0, 0])), *yz[0]])
            return rounded([bow(foot, start), self.on_flank(yz)], [0.012])

        f, m, r = n["gap_door_front"], n["gap_door_middle"], n["gap_door_rear"]
        fold = lambda y: [y, float(self.crease_z(y))]
        low = lambda y: [y, float(self.door_low(y))]
        meet = low(m["low"])
        side = [bow(edge(f["edge"]), fold(f["crease"]), [f["bend"], 0]),
                bow(fold(f["crease"]), low(f["low"]), [f["bend"], 0])]
        out["gap_door_front"] = down(n["foot_a"], rounded([*side, bow(low(f["low"]), meet)], [0, f["round"]]))
        turns = [edge(r["edge"]), r["hip"], r["knee"], low(r["low"]), meet]
        side = [bow(a, b) for a, b in zip(turns, turns[1:])]
        out["gap_door_rear"] = down(n["foot_c"], rounded(side, r["round"]))
        foot = np.array([float(swell(n["window_line"]["x"], m["foot"])), m["foot"], float(self.window_z(m["foot"]))])
        side = [bow(edge(m["edge"]), fold(m["crease"]))[:-1], bow(fold(m["crease"]), meet)]
        out["gap_door_middle"] = down(foot, np.concatenate(side))
        over = out["gutter"][np.abs(out["gutter"][:, 1] - m["top"]).argmin(), 2]
        out["gap_door_frames"] = self.on_cabin(bow(foot[1:], [m["top"], over]))

    def lids(self, n, out):
        for name in ("bonnet", "boot"):
            b = n[name]
            hinge, latch = ("rear", "front") if name == "bonnet" else ("front", "rear")
            dx, dz = b["bend"]
            over = bow(b["corner"], b["knee"], [dx, 0, dz])
            out[name + "_side"] = rounded([over, bow(b["knee"], b["lip"])], [b["round"]])
            out[f"{name}_{hinge}"] = self.across(b["corner"], b["corner_middle"], b["power"])
            out[f"{name}_{latch}"] = self.across(b["lip"], b["lip_middle"])
        out["seam_scuttle"] = bow(n["foot_a"], n["bonnet"]["corner"])
        out["seam_deck"] = bow(out["pillar_c_rear"][0], n["boot"]["corner"])
        out["seam_tail"] = bow(n["boot"]["lip"], n["tail"]["seam_low"], [0, n["tail"]["bend"], 0])

    def nose(self, n, out):
        r, g = n["ring"], n["grille"]
        turn, (up, inner) = np.linspace(0, 2 * np.pi, 73), np.tan(np.radians(r["lean"]))
        x, z = r["radius"] * np.sin(turn), r["radius"] * np.cos(turn)
        out["ring"] = np.array(r["middle"]) + np.c_[x, up * z - inner * x, z]
        corner_x, corner_z = g["corner"]
        z = np.linspace(g["top"], corner_z, 30)
        end = np.c_[r["middle"][0] - np.sqrt(g["round_lamp"]**2 - (z - r["middle"][2])**2), z]
        cut, low = bow(end[-1], [corner_x, g["low"]], many=8), bow([corner_x, g["low"]], [0, g["low"]])
        path = np.concatenate([bow([0, g["top"]], end[0])[:-1], end, cut[1:-1], low])
        y, sweep, lean = g["plane"]
        out["grille"] = np.c_[path[:, 0], y + sweep * path[:, 0]**2 + lean * (path[:, 1] - 0.563), path[:, 1]]

    def middle(self, n, out):
        flat = lambda yz: np.c_[np.zeros(len(yz)), yz]
        r = n["roof_middle"]
        out["roof_middle"] = flat(bow(n["screen"]["top"], n["back"]["top"], [0, r["rise"]], 80, r["power"]))
        for name in ("bonnet", "boot"):
            b = n[name]
            m = n[name + "_middle"]
            over = bow(b["corner_middle"], m["knee"], [0, m["bend"]])
            out[name + "_middle"] = flat(rounded([over, bow(m["knee"], b["lip_middle"])], [m["round"]]))
        t = n["tail"]
        out["tail_middle"] = flat(bow(n["boot"]["lip_middle"], t["middle_low"], [t["middle_bend"], 0]))


def lines(numbers=None):
    return Skeleton(numbers).lines()
