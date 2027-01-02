"""The light lorry of our streets, the Сайгак: one cab and one chassis with a short sloping nose, and what people put on it. Nobody's lorry in particular.

    blender -b --factory-startup -P tools/car/street/saiga.py -- saiga_tent [draft] [rough] [look=front,back] [firm=perforatych]

With `into=game/car/street` it writes the model for the game instead of pictures; `all` instead of a name does all five.
`saiga_van` (panel van), `saiga_bed` (open, with drop sides), `saiga_tent`, `saiga_box` or `saiga_tow`. Made with the kit tools/car/blender/street.py
and the surfaces of car.py. All are drawn with the same numbers, the nose at y = NOSE; `finish` moves the middle of each to the origin, as the game wants it.

What is ours: two planks of light in every lamp, boards in the grille, and the horns of a saiga where others have their maker's sign."""
import functools
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "saiga"))
import car  # noqa: E402
import livery  # noqa: E402
import street as st  # noqa: E402
from street import Bag, X, Y, Z, about, arc, block, curve, deeper, lift, sheet, tube, unit  # noqa: E402

TOP = car.TOP = st.Flat(Z, 3.4)  # higher than the roof of the van: a sheet is pressed from there
st.loaf = functools.partial(st.loaf, chart=TOP)  # snow too
# What only these are made of: numbers 36 to 47 of the table. The kit has those below, the heavy trucks those from 48.
FIRST = 36
OWN = {
    "canvas": ((1, 1, 1), 0, 0.72, 0, None),  # with print on it
    "panel": ((1, 1, 1), 1, 0.30, 0, None),  # the same on a smooth wall, which is painted like a car
    "wood": ((0.16, 0.095, 0.050), 0, 0.85, 0, None),
    "zinc": ((0.34, 0.35, 0.36), 0, 0.50, 0.55, None),
    "grey": ((0.10, 0.10, 0.105), 0, 0.50, 0, None),  # bumpers
    "dome": ((0.62, 0.22, 0.012), 0, 0.10, 0, None),
    "strap": ((0.55, 0.16, 0.010), 0, 0.80, 0, None),
    "film_red": ((0.50, 0.022, 0.016), 0, 0.35, 0, "number"),
    "film_white": ((0.62, 0.62, 0.60), 0, 0.35, 0, "number"),
    "green": ((0.004, 0.25, 0.070), 0, 0.30, 0, None),
    "sack": ((0.34, 0.31, 0.24), 0, 0.90, 0, None),
    "fir": ((0.018, 0.060, 0.022), 0, 0.95, 0, None),
}
while len(st.STUFF) < FIRST:  # numbers that nobody has yet: a table has no holes
    st.STUFF[f"free_{len(st.STUFF)}"] = ((0, 0, 0), 0, 1.0, 0, None)
for i, (name, one) in enumerate(OWN.items()):
    st.STUFF[name], st.NUMBER[name] = one, FIRST + i
PRINT = ("canvas", "panel")
st.PRINTED.extend(PRINT)
INDOORS = ("dome", "strap", "film_red", "film_white")  # those that no dirt lies on

NOSE, HALF, R, ARCH, TYRE = 2.75, 1.02, 0.345, 0.405, 0.205
AXLE = 1.78
CAB = 0.20  # where the cab ends
BED = 0.92  # the floor of what stands on the frame

FACE = {
    "nose": NOSE, "half": HALF, "r": R, "tyre": TYRE, "rim": 0.205, "arch": ARCH, "corner": 0.42, "corner_front": 0.46,
    "plan": [(2.75, -0.075), (1.78, -0.008), (0.6, 0.0), (-1.0, 0.0), (-2.80, -0.012)],
    "section": [(0.24, -0.035), (0.55, -0.006), (0.85, 0.0), (1.10, -0.010), (1.27, -0.030)], "swell": 0.014,
    "nose_line": [(0.24, 2.690), (0.45, 2.745), (0.70, 2.750), (0.95, 2.690), (1.12, 2.58)], "nose_bow": (0.09, 0.17),
    "bonnet": [(2.72, 0.960), (2.35, 1.130), (1.95, 1.255), (1.60, 1.310), (0.2, 1.33), (-2.8, 1.33)], "shoulder": 0.07, "crown": 0.05,
    "under": 0.25, "sill": 0.34, "foot": 1.27, "cabin": [(1.8, 0.895), (0.8, 0.968), (-1.0, 0.985), (-2.8, 0.972)], "lean": 0.045, "bow": 0.055,
    "screen": [(1.20, 1.900), (1.60, 1.560), (2.05, 1.190)], "screen_way": (0.70, 0.71), "screen_bow": 0.13,
    "fender_back": 1.84, "bonnet_back": lambda x: 1.925 - 0.15 * x * x, "roof_r": 0.085, "roof_crown": 0.035, "deck": False,
    "pillar": (1.300, 1.960), "bumper_top_y": 2.16, "seam_front": 74, "bumper_line": 0.655,
    "lamp": lambda w: [w.f(0.57, 0.800), w.f(0.78, 0.805), w.s(2.44, 0.850), w.s(2.27, 0.960), w.s(2.35, 1.010), w.f(0.80, 0.985), w.f(0.555, 0.930)],
    "lamp_planks": lambda w: [([w.f(0.580, 0.900), w.f(0.78, 0.940), w.s(2.40, 0.965), w.s(2.40, 0.986), w.f(0.78, 0.962), w.f(0.578, 0.921)], "led_side", 0.012),
        ([w.f(0.590, 0.818), w.f(0.645, 0.819), w.f(0.645, 0.895), w.f(0.586, 0.884)], "led_head", 0.03), ([w.f(0.665, 0.820), w.f(0.720, 0.822), w.f(0.720, 0.910), w.f(0.665, 0.899)], "led_head", 0.03), ([w.f(0.740, 0.823), w.f(0.795, 0.827), w.f(0.795, 0.926), w.f(0.740, 0.914)], "led_head", 0.03),
        ([w.s(2.52, 0.858), w.s(2.42, 0.878), w.s(2.42, 0.900), w.s(2.52, 0.884)], "led_turn", 0.014)],
    "grille": lambda w: [(0, 0.690), w.f(0.40, 0.690), w.f(0.475, 0.755), w.f(0.455, 0.870), (0, 0.885)],
    "intake": lambda w: [(0, 0.345), w.f(0.56, 0.345), w.f(0.62, 0.400), w.f(0.56, 0.490), (0, 0.490)],
    "belt": [(1.4, 1.27), (0.2, 1.27)], "mirror": 1.36, "plate_front": (0, 0.575), "plate_lean": 2,
    "inside": {"seat": 0.66, "high": 0.94, "dash": (1.46, 1.30)},
    "roof_back": CAB + 0.11, "gate": [(0.855, 0.56), (0.80, 1.9)],
}
# The cab alone ends right behind its doors; the van goes on, and higher.
LONE = FACE | {"tail": CAB, "axles": (AXLE, -9.0), "corner_back": 0.10, "roof": [(1.15, 2.060), (0.75, 2.125), (0.20, 2.120)], "tail_line": [(0.24, CAB), (2.2, CAB)], "tail_bow": (0.0, 0.01), "tail_r": 0.05, "rear_r": 0.05,
    "rear_screen": [(1.1, CAB), (2.2, CAB + 0.01)], "rear_pillar": (1.40, 2.00)}
VAN = FACE | {"tail": -2.85, "axles": (AXLE, -1.62), "corner_back": 0.30, "roof": [(1.15, 2.075), (0.55, 2.330), (-0.30, 2.470), (-1.50, 2.500), (-2.85, 2.450)], "tail_line": [(0.24, -2.80), (0.6, -2.85), (1.4, -2.845)], "tail_bow": (0.02, 0.03), "tail_r": 0.08, "rear_r": 0.08,
    "rear_screen": [(1.1, -2.855), (1.7, -2.835), (2.5, -2.770)], "rear_pillar": (1.50, 2.35), "roof_back": -2.70}
DOOR = [(1.285, 0.430), (1.325, 0.80), (1.335, 1.25), (1.335, 1.690), (1.090, 1.945), (0.340, 1.965), (0.330, 0.430)]
PANE = [(1.275, 1.335), (1.275, 1.670), (1.065, 1.890), (0.410, 1.905), (0.405, 1.400), (0.640, 1.400), (0.760, 1.335)]
QUARTER = [(1.395, 1.345), (1.395, 1.640), (1.650, 1.345)]
SLIDING = [(0.235, 0.430), (0.235, 2.120), (-0.900, 2.160), (-0.900, 1.00), (-1.080, 0.820), (-1.080, 0.780), (-0.985, 0.430)]
BACK_DOOR = [(0.800, 0.560), (0.805, 1.20), (0.795, 1.90), (0.770, 2.300)]


class Cab(car.Car):
    """The metal of the cab, or of the whole van."""

    def __init__(self, name, p, van=False):
        self.van = van
        super().__init__(name, p)

    def shell(self, fine=True):
        bag, p, w, f = Bag(), self.p, self.wrap, self.skin
        S = lambda *pts: [w.s(*q) for q in pts]
        B = lambda *pts: [w.b(*q) for q in pts]
        cut = lambda outline, stuff, holes=(), chart=w, **how: sheet(bag, f, chart, outline, stuff, holes, fine=fine, **how)
        (fa, ra), sill, skirt, line = p["axles"], p["sill"], p["under"] + 0.012, p["bumper_line"]
        angle = lambda z: math.degrees(math.asin(np.clip((R - z) / ARCH, -1, 1)))
        foot, n, top, end = angle(sill), 46 if fine else 9, p["seam_front"], w.ends[4]
        # Side
        join = self.front_edge[np.argmin(np.abs(self.front_edge[:, 1] - p["bumper_top_y"])):]
        edges = [*self.up(self.roof_edge)[::-1], *self.up(self.pillar)[::-1], *self.up(join)[::-1]]
        if self.van:
            low = [*S(*arc((ra, R), ARCH, -foot, 180 + foot, n)), *B((0.86, sill)), *B(*BACK_DOOR)]
        else:
            low = [*B((0.93, sill), (0.93, 1.1), (0.91, 1.5), (0.89, 1.90))]
        door, pane = self.soft(S(*DOOR), 0.035), self.soft(S(*PANE), 0.030)
        quarter = self.soft(S(*QUARTER), 0.02)
        holes = [door, quarter]
        if self.van:
            slide, lamp = self.soft(S(*SLIDING), 0.04), self.soft(self.tail_lamp(), 0.015)
            holes += [slide, lamp]
        cut([*S(*arc((fa, R), ARCH, top, 180 + foot, n)), *low, *edges], "paint", holes, hem=[0.016, 0.016, 0.012, 0.016, 0.016][: len(holes) + 1])
        cut(door, "paint", [pane])
        for one in (pane, quarter):
            sheet(bag, deeper(f, 0.008), w, one, "glass", gap=0, hem=0, cell=0.2, glass=fine, fine=fine)
        if self.van:
            cut(slide, "paint")
            back = [*B(*BACK_DOOR), *self.up(self._back_of_roof()[1:-1]), (end - 0.0005, float(self._back_of_roof()[-1, 2])), (end - 0.0005, BACK_DOOR[0][1])]
            cut(back, "paint")
            cut([*B((0.86, sill)), (end, sill), (end, BACK_DOOR[0][1]), *B(BACK_DOOR[0])], "grey")
            st.lamp(bag, f, w, lamp, self.tail_planks(), glass="red", fine=fine)
        else:
            cut([*low, *self.up(self._back_of_roof()[1:]), (end, sill)], "paint", cell=0.3)
        # Face: a bumper of plain grey plastic, and above it lamps and grille in the paint
        cut([(0, sill), (0, line), *S(*arc((fa, R), ARCH, -angle(line), -foot, n // 2))], "grey", [self.soft(p["intake"](w), 0.03)], hem=[0.016, 0.05])
        lamp = self.soft(self.tuck(p["lamp"](w)), 0.014)
        self.planks = [(self.tuck(one), *rest) for one, *rest in p["lamp_planks"](w)]
        mouth = self.soft(p["grille"](w), 0.03)
        cut([(0, line), *self.up(self.front_edge[: len(self.front_edge) - len(join) + 1]), *S(*arc((fa, R), ARCH, top, -angle(line), n // 2))], "paint", [lamp, mouth], hem=[0.016, 0.02, 0.06], back="black")
        planks = [(st.plank(lambda *q: q, one, 0.004 if fine else 0), what, *far) for one, what, *far in self.planks]
        if fine:
            st.lamp(bag, f, w, lamp, [one for one in planks if one[1] not in ("led_side", "led_head")])
            for i in range(3):
                with st.picked("lamp", i):
                    st.light_up(bag, f, w, self.lamp_pick(i))
        else:
            st.lamp(bag, f, w, lamp, planks, fine=False)
        for one, many in ((p["grille"](w), 3), (p["intake"](w), 2)):
            sheet(bag, deeper(f, 0.055 if fine else 0), w, self.soft(one, 0.03), "dark", gap=0, hem=0, cell=0.25, fine=fine)
            for board in st.boards(one, many, 0.42) if fine else ():
                sheet(bag, deeper(f, 0.012), w, board, "grey", gap=0, hem=0.03, cell=0.15, turn=14)
        # Bonnet, the black board under the screen, screen and roof: as on all our cars
        edge, back = self.front_edge, p["bonnet_back"]
        k = np.argmin(np.abs(edge[:, 1] - back(edge[:, 0])) + 9 * (edge[:, 1] < p["fender_back"] - 1e-6))
        behind = self.behind_bonnet(edge[k])
        cut([*TOP.flat(edge[: k + 1]), *behind[1:]], "paint", chart=TOP)
        foot_line = self._foot_of_screen(self.pillar[0][0])
        cut([*behind[::-1], *TOP.flat(edge[k + 1:]), *TOP.flat(foot_line)], "plastic", chart=TOP, cell=0.2)
        slant = st.Flat(unit(np.array([0, *p["screen_way"]])), 3.4)
        head = self._head_of_screen(self.pillar[-1], self.roof_edge[0])
        self._screen(bag, slant, [*slant.flat(foot_line[::-1]), *slant.flat(self.pillar[1:]), *slant.flat(head[1:])], fine, 0.04, low=0.05)
        cut([*TOP.flat(head[::-1]), *TOP.flat(self.roof_edge[1:]), *TOP.flat(self._back_of_roof()[1:])], "paint", chart=TOP, hem=0.010, gap=0.006, cell=0.2)
        # Along the ground
        strip = lambda *one: cut(one, "grey", hem=0.012, cell=0.25)
        strip((0, skirt), (0, sill), *S(*arc((fa, R), ARCH, -foot, -angle(skirt), 4)))
        if self.van:
            strip(*S(*arc((fa, R), ARCH, 180 + foot, 180 + angle(skirt), 4)), *S(*arc((ra, R), ARCH, -angle(skirt), -foot, 4)))
            strip(*S(*arc((ra, R), ARCH, 180 + foot, 180 + angle(skirt), 4)), (end, skirt), (end, sill))
        else:
            strip(*S(*arc((fa, R), ARCH, 180 + foot, 180 + angle(skirt), 4)), *B((0.93, skirt), (0.93, sill)))
        return bag

    def tail_lamp(self):
        """A tall post of light on each corner, above the bumper."""
        w = self.wrap
        return [w.b(0.835, 0.900), w.s(-2.740, 0.900), w.s(-2.715, 0.960), w.s(-2.715, 1.500), w.s(-2.740, 1.560), w.b(0.835, 1.560)]

    def tail_planks(self):
        w = self.wrap
        board = lambda a, b: [w.b(0.855, a), w.s(-2.750, a), w.s(-2.750, b), w.b(0.855, b)]
        return [(board(1.440, 1.500), "led_tail", 0.012), (board(1.310, 1.370), "led_brake", 0.014), (board(1.150, 1.230), "led_turn", 0.018), (board(0.990, 1.060), "led_reverse", 0.018)]

    def rest(self, bag, fine=True):
        """Wells, what is dark behind the gaps, mirrors, pulls. On the right half."""
        p, w = self.p, self.wrap
        for at in p["axles"] if self.van else p["axles"][:1]:
            st.well(bag, (at, R), ARCH - 0.004, 0.42, HALF - 0.055, fine)
        x = float(lift(self.skin, w, [w.s(p["mirror"], 1.40)])[0][0])
        high = 0.30  # two glasses, one over the other, on a foot at the corner of the window
        block(bag, (0.17, 0.10, high), (x + 0.165, p["mirror"] + 0.03, 1.50), "grey", 0.045, about("z", -8), fine=fine)
        if not fine:
            return
        block(bag, (0.20, 0.06, 0.05), (x + 0.05, p["mirror"] + 0.02, 1.385), "grey", 0.018, about("y", -12))
        for z, tall in ((1.548, 0.150), (1.410, 0.070)):
            places = np.array([(sx * 0.066, -0.051, sz * tall / 2) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) @ about("z", -8).T + [x + 0.165, p["mirror"] + 0.03, z]
            bag.add(places, np.tile(about("z", -8) @ -Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "chrome")
        block(bag, (0.012, 0.05, 0.02), (x + 0.252, p["mirror"] + 0.04, 1.47), "led_turn", 0.004, fine=False)
        pull = lambda y, z: sheet(bag, deeper(self.skin, -0.014), w, self.soft([w.s(y + 0.09, z - 0.013), w.s(y - 0.09, z - 0.013), w.s(y - 0.09, z + 0.013), w.s(y + 0.09, z + 0.013)], 0.008), "grey", gap=0, hem=0.018, cell=0.1, turn=14)
        pull(0.465, 1.140)
        end = CAB + 0.09
        inner = [*[w.s(*q) for q in arc((AXLE, R), ARCH + 0.01, 100, 180, 8)], w.s(end, R), w.s(end, 1.20), w.s(AXLE - 0.30, 1.20)]
        if not self.van:
            sheet(bag, deeper(self.skin, 0.024), w, inner, "dark", gap=0, hem=0, cell=0.3, turn=25, sag=0.006)
        else:
            sheet(bag, deeper(self.skin, 0.024 if st.EASE[0] == 1 else 0.070), w, [*[w.s(*q) for q in arc((AXLE, R), ARCH + 0.01, 100, 180, 8)], *[w.s(*q) for q in arc((p["axles"][1], R), ARCH + 0.01, 0, 90, 8)], w.s(p["axles"][1], 1.20), w.s(AXLE - 0.30, 1.20)], "dark", gap=0, hem=0, cell=0.3, turn=25, sag=0.006)
            pull(0.120, 1.140)
            strip = lambda a, b, z, tall=0.085: sheet(bag, deeper(self.skin, -0.008), w, self.soft([w.s(a, z), w.s(b, z), w.s(b, z + tall), w.s(a, z + tall)], 0.012), "grey", gap=0, hem=0.014, cell=0.25, turn=14)
            strip(1.255, 0.350, 0.640)  # boards along the side, which take the knocks
            strip(0.215, -0.955, 0.640)
            strip(-2.060, -2.700, 0.640)
            strip(-0.930, -2.300, 1.205, 0.030)  # the rail on which the door slides
        roof = car.trimmed([*TOP.flat(self._head_of_screen(self.pillar[-1], self.roof_edge[0])[::-1]), *TOP.flat(self.roof_edge[1:]), *TOP.flat(self._back_of_roof()[1:])], 0.02)
        sheet(bag, deeper(self.skin, 0.035), TOP, roof, "cloth", gap=0, hem=0.05, cell=0.4, turn=25, sag=0.006)

    def middle(self, bag, fine=True):
        p, f = self.p, self.skin
        end = -2.5 if self.van else CAB + 0.1
        block(bag, (1.44, 2.5 - end, 0.05), (0, (2.5 + end) / 2, p["under"] + 0.04), "dark", fine=False)
        y, z = p["plate_front"]
        st.plate(bag, (0, car.y_on(f, 0, z, 1) + 0.008, z), 1, p["plate_lean"], lit=False, frame=fine)
        badge(bag, self, fine)
        if not fine:
            return
        block(bag, (1.00, 0.03, 0.26), (0, 2.575, 0.79), "dark", fine=False)  # or one looks through the corners of the grille, out under the cab
        i = p["inside"]
        seat_y, seat_z, (dash_y, dash_z) = i["seat"], i["high"], i["dash"]
        inner, floor = HALF - 0.13, 0.52
        block(bag, (inner * 2, 1.5, 0.05), (0, 0.95, floor), "trim", fine=False)
        block(bag, (inner * 2, 0.05, 1.45), (0, CAB + 0.14, 1.28), "trim", 0.02)
        for side in (-1, 1):
            block(bag, (0.05, 1.2, 0.70), (side * inner, 0.85, 0.90), "cloth", 0.02)
        block(bag, (inner * 2, 0.40, 0.22), (0, dash_y + 0.08, dash_z - 0.13), "cloth", 0.06, about("x", -5))
        block(bag, (inner * 2, 0.20, 0.36), (0, dash_y + 0.06, dash_z - 0.36), "trim", 0.06, about("x", -12))
        block(bag, (0.36, 0.20, 0.07), (-0.46, dash_y + 0.02, dash_z), "ink", 0.03)
        places = np.array([(-0.46 + sx * 0.14, dash_y - 0.13, dash_z - 0.065 + sz * 0.045) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        bag.add(places, np.tile(-Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "dash")
        self.wheel_at = np.array([-0.46, dash_y - 0.26, dash_z - 0.06])
        st.steering(bag, self.wheel_at, 36, 0.20)
        for x, wide in ((-0.46, 0.50), (0.40, 0.84)):  # a seat, and a bench for two
            st.seat(bag, (x, seat_y, seat_z), wide)
        for x0, x1 in ((-0.66, -0.02), (0.04, 0.66)):
            x = np.linspace(x0, x1, 7)
            line = car.lift_from(f, np.stack([np.abs(x), 0 * x + 1.6, p["pillar"][0] + 0.03 + 0.02 * np.linspace(0, 1, 7)], 1), (0, -1, 0))
            line[:, 0] = x
            tube(bag, line + [0, 0.010, 0.010], 0.008, "ink", 4)


def badge(bag, one, fine):
    """Two horns that bend like a lyre, with rings, over a long face: whoever knows the antelope knows the lorry. As wide as a hand."""
    if not fine:
        return
    on = lambda x, z: np.array([car.y_on(one.skin, abs(a), b, 1) for a, b in zip(x, z)])
    t = np.linspace(0, 1, 9)
    for side in (-1, 1):
        x, z = side * (0.016 + 0.052 * np.sin(t * 2.5) ** 1.2), 0.925 + 0.120 * t
        line = np.stack([x, on(x, z) + 0.008, z], 1)
        tube(bag, line, 0.0105, "chrome", 6)
        for k in (2, 3, 4, 5):
            tube(bag, [line[k] - 0.25 * (line[k + 1] - line[k]), line[k] + 0.25 * (line[k + 1] - line[k])], 0.0145, "chrome", 6)
    block(bag, (0.040, 0.024, 0.058), (0, float(on([0], [0.908])[0]) + 0.006, 0.908), "chrome", 0.010)


# --- What stands on the frame -------------------------------------------------------------------------------

def grid(bag, places, stuff, flip=False, uv=None):
    """A surface from rows of places; its light comes from their neighbours."""
    places = np.asarray(places, float)
    a, b = np.gradient(places, axis=0), np.gradient(places, axis=1)
    light = np.cross(a, b) * (-1 if flip else 1)
    bad = np.linalg.norm(light, axis=-1) < 1e-10
    light[bad] = Z
    m, n = places.shape[:2]
    i, j = (g.ravel() for g in np.meshgrid(np.arange(m - 1), np.arange(n - 1), indexing="ij"))
    at = i * n + j
    faces = np.concatenate([np.stack([at, at + 1, at + n + 1], 1), np.stack([at, at + n + 1, at + n], 1)])
    flat = places.reshape(-1, 3)
    size = np.linalg.norm(np.cross(flat[faces[:, 1]] - flat[faces[:, 0]], flat[faces[:, 2]] - flat[faces[:, 0]]), axis=1)
    bag.add(flat, light.reshape(-1, 3), faces[size > 1e-8], stuff, extra=uv)


def tile(y, z, front, back, low, side=True):
    """The place in the livery of a place on the side (along y) or on the back (then y is x): metres from its left and its top."""
    if side:
        return np.stack([(y - back) / (front - back) * livery.SIDE, livery.TALL - (z - low)], -1)
    return np.stack([livery.SIDE + livery.BACK / 2 + y, livery.TALL - (z - low)], -1)


GROUND = (0.04, 0.03)  # a place in every livery where there is nothing but its colour


def wall(bag, corners, out, spots, stuff, gap=0.0):
    """A flat printed board: four corners from the lower left as one sees it, and their places in the livery."""
    bag.add(np.asarray(corners, float) + np.asarray(out) * gap, np.tile(out, (4, 1)), [(0, 1, 2), (0, 2, 3)], stuff, extra=np.asarray(spots) / [livery.WIDE, livery.HIGH])


def printed(bag, front, back, half, low, high, stuff, gap=0.0):
    """Both sides and the back of a body. Everybody reads from left to right, so on the right side the picture begins at the tail."""
    s, t = livery.SIDE, livery.TALL
    top = t - (high - low)
    wall(bag, [(half, back, low), (half, front, low), (half, front, high), (half, back, high)], X, [(0, t), (s, t), (s, top), (0, top)], stuff, gap)
    wall(bag, [(-half, front, low), (-half, back, low), (-half, back, high), (-half, front, high)], -X, [(0, t), (s, t), (s, top), (0, top)], stuff, gap)
    a, b = s + livery.BACK / 2 - half, s + livery.BACK / 2 + half
    wall(bag, [(-half, back, low), (half, back, low), (half, back, high), (-half, back, high)], -Y, [(a, t), (b, t), (b, top), (a, top)], stuff, gap)


def frame(bag, rear, end, fine=True, wide=1.02):
    """Two long beams, axle, tank, guards over the rear wheels, lamps and plate."""
    for side in (-1, 1):
        block(bag, (0.07, 0.9 - end, 0.15), (side * 0.38, (0.9 + end) / 2, 0.66), "ink", 0.008, fine=False)
        block(bag, (0.44, 0.02, 0.34), (side * (wide - 0.24), rear - 0.50, 0.44), "rubber", 0.004, fine=False)  # flaps
        if fine:
            turns = np.linspace(-0.15, math.pi + 0.15, 11)
            line = np.stack([rear + 0.43 * np.cos(turns), R + 0.07 + 0.40 * np.sin(turns)], 1)
            grid(bag, [[(side * (wide - 0.03 - q), y, z) for q in (0.0, 0.42)] for y, z in line], "plastic", flip=side > 0)
        # a post of three boards of light: tail, brake, and the two small ones
        x = side * (wide - 0.20)
        block(bag, (0.36, 0.07, 0.13), (x, end + 0.02, 0.70), "ink", 0.012, fine=fine)
        for z, what, wide_, shift in ((0.733, "led_tail", 0.32, 0), (0.700, "led_brake", 0.32, 0), (0.667, "led_turn", 0.15, side * 0.085), (0.667, "led_reverse", 0.15, -side * 0.085)):
            block(bag, (wide_, 0.012, 0.022), (x + shift, end - 0.018, z), what, 0.003, fine=False)
    block(bag, (wide * 2 - 0.10, 0.05, 0.10), (0, end + 0.06, 0.48), "ink", 0.01, fine=fine)  # so that nobody drives under it
    block(bag, (1.2, 0.11, 0.11), (0, rear, R), "ink", 0.03, fine=False)
    block(bag, (0.26, 0.26, 0.24), (0, rear, R), "ink", 0.09, fine=fine)
    st.plate(bag, (0, end - 0.005, 0.70), -1, 0, frame=fine)
    if not fine:
        return
    block(bag, (0.34, 0.78, 0.26), (0.72, CAB - 0.62, 0.60), "ink", 0.05)  # tank
    block(bag, (0.34, 0.55, 0.26), (-0.72, CAB - 0.52, 0.60), "plastic", 0.03)  # a box for tools
    with st.eased():
        bag.take(st.wheel(R, TYRE, 0.205, "lorry", fine=False, steps=20), (0, end + 0.62, 0.50), about("y", 90))  # the spare one
    for side in (-1, 1):
        for z in (0.44, 0.60):  # rails along the side
            block(bag, (0.025, CAB - 1.05 - rear - 0.48, 0.05), (side * (wide - 0.05), (CAB - 1.05 + rear + 0.48) / 2, z), "zinc", 0.004, fine=False)


def bed(bag, front, back, half, fine=True, sides=0.40, stuff="paint"):
    """A floor of boards on cross beams, and sides that fold down."""
    mid, long = (front + back) / 2, front - back
    block(bag, (half * 2, long, 0.07), (0, mid, BED - 0.045), "ink", 0.006, fine=False)
    block(bag, (half * 2 - 0.08, long - 0.06, 0.02), (0, mid, BED), "wood", 0.003, fine=False)
    if fine:
        for i in range(8):
            block(bag, (half * 2 - 0.04, 0.05, 0.09), (0, front - long * (i + 0.5) / 8, BED - 0.12), "ink", 0.004, fine=False)
        for i in range(1, 9):
            block(bag, (0.012, long - 0.08, 0.004), (-half + i * half * 2 / 9, mid, BED + 0.011), "dark", 0.001, fine=False)
    z = BED + sides / 2 - 0.02

    def board(x, y, length, turn):
        """One folding side with pressed ribs, seen from outside."""
        made = Bag()
        block(made, (length - 0.012, 0.026, sides), (0, 0, 0), stuff, 0.006, fine=fine)
        for k in (-1, 0, 1) if fine else ():
            block(made, (length - 0.10, 0.020, 0.055), (0, 0.016, k * sides * 0.30), stuff, 0.009)
        for k in (-0.32, 0.32) if fine else ():  # hinges
            block(made, (0.045, 0.024, 0.16), (k * length, 0.020, -sides / 2 + 0.03), "zinc", 0.006, fine=False)
        bag.take(made, (x, y, z), turn)
    for side in (-1, 1):
        for k in (0, 1):
            board(side * half, front - long * (0.25 + 0.5 * k), long / 2, about("z", -90 * side))
        for y in (front - 0.02, mid, back + 0.02):
            block(bag, (0.05, 0.05, sides), (side * (half + 0.002), y, z - 0.03), "zinc", 0.008, fine=fine)
    board(0, back, half * 2, about("z", 180))
    block(bag, (half * 2, 0.03, 0.80), (0, front, BED + 0.38), stuff, 0.008, fine=fine)
    if fine:  # a rack behind the cab
        for z_ in (BED + 0.80, BED + 1.16):
            tube(bag, [(-half + 0.04, front, z_), (half - 0.04, front, z_)], 0.018, "zinc", 6)
        for x in (-half + 0.04, 0, half - 0.04):
            tube(bag, [(x, front, BED + 0.70), (x, front, BED + 1.17)], 0.018, "zinc", 6)


def belt(bag, y, line):
    """A belt over a load at y, from one side of the bed to the other. `line` are places (x, z)."""
    grid(bag, [[(x, y - 0.025, z), (x, y + 0.025, z)] for x, z in line], "strap")
    for x, z in (line[0], line[-1]):
        block(bag, (0.03, 0.07, 0.06), (x, y, z + 0.02), "zinc", 0.005, fine=False)


def boards(bag, front, back, fine):
    """A stack of timber, and a few that did not want to lie straight."""
    long, z = front - back - 0.25, BED + 0.02
    mid = (front + back) / 2
    for layer in range(4 if fine else 1):
        high = 0.10 if fine else 0.44
        for i in range(6 if fine else 1):
            wide = 0.26 if fine else 1.62
            slip = 0.05 * math.sin(layer * 5.1 + i * 2.3) if fine else 0
            block(bag, (wide - 0.012, long - 0.12, high - 0.012), ((i - 2.5) * 0.27 if fine else 0, mid + slip, z + high * (layer + 0.5) + 0.008 * layer), "wood", 0.006, fine=False)
    if fine:
        for x, turn in ((-0.38, 2.0), (0.16, -2.6), (0.46, 1.0)):
            block(bag, (0.22, long - 0.3, 0.045), (x, mid, z + 0.455), "wood", 0.006, about("z", turn), fine=False)
    for y in (mid + long * 0.28, mid - long * 0.28):
        belt(bag, y, [(-0.98, BED + 0.03), (-0.84, BED + 0.44), (-0.70, BED + 0.51), (0.70, BED + 0.51), (0.84, BED + 0.44), (0.98, BED + 0.03)])


def moving_house(bag, front, back, fine):
    """A sofa, a fridge, a carpet: somebody moves."""
    z = BED + 0.015
    y = front - 0.50
    block(bag, (0.62, 0.62, 1.45), (-0.55, y, z + 0.725), "white", 0.03, fine=fine)  # the fridge stands with its door to the back, as it should not
    if fine:
        block(bag, (0.61, 0.01, 0.012), (-0.55, y - 0.311, z + 0.95), "dark", 0.001, fine=False)
        for a, b in ((0.55, 0.88), (1.02, 1.28)):
            block(bag, (0.025, 0.03, b - a), (-0.79, y - 0.325, z + (a + b) / 2), "zinc", 0.008, fine=False)
    block(bag, (0.80, 0.50, 0.95), (0.32, front - 0.42, z + 0.475), "wood", 0.015, fine=fine)  # a chest of drawers
    for k in range(3) if fine else ():
        block(bag, (0.72, 0.02, 0.26), (0.32, front - 0.675, z + 0.19 + 0.29 * k), "wood", 0.008, fine=False)
        block(bag, (0.12, 0.02, 0.02), (0.32, front - 0.69, z + 0.22 + 0.29 * k), "zinc", 0.004, fine=False)
    at = back + 1.02  # the sofa looks at whoever drives behind
    for size, place, r in (((1.84, 0.80, 0.24), (0, at, z + 0.20), 0.05), ((1.84, 0.24, 0.52), (0, at + 0.34, z + 0.56), 0.08), ((0.22, 0.84, 0.46), (-0.86, at, z + 0.34), 0.08), ((0.22, 0.84, 0.46), (0.86, at, z + 0.34), 0.08)):
        block(bag, size, place, "coat_c", r, fine=fine)
    for x in (-0.37, 0.37):
        block(bag, (0.72, 0.62, 0.17), (x, at - 0.07, z + 0.40), "coat_c", 0.06, fine=fine)
    block(bag, (0.44, 0.16, 0.34), (0.42, at + 0.14, z + 0.62), "strap", 0.07, about("x", -14), fine=fine)  # a cushion
    tube(bag, [(0.0, front - 0.95, z + 0.15), (0.0, front - 0.95 - 0.02, z + 0.16)], 0.02, "sack", 4)
    tube(bag, [(-0.90, at + 0.72, z + 0.14), (0.90, at + 0.72, z + 0.14)], 0.13, "red", 10 if fine else 5)  # a rolled carpet
    belt(bag, at - 0.16, [(-0.99, BED + 0.03), (-0.985, z + 0.56), (-0.76, z + 0.58), (-0.70, z + 0.495), (0.70, z + 0.495), (0.76, z + 0.58), (0.985, z + 0.56), (0.99, BED + 0.03)])
    belt(bag, y, [(-0.99, BED + 0.03), (-0.88, z + 1.46), (-0.22, z + 1.465), (-0.05, z + 0.97), (0.73, z + 0.965), (0.99, BED + 0.03)])


def sacks(bag, front, back, fine):
    """Cement, and a fir tree in its net that came along."""
    z = BED + 0.015
    for row in range(3):
        for layer in range(2 if row else 3):
            for x in (-0.66, -0.06):
                shift = 0.03 * math.sin(row * 3.7 + layer * 2.1 + x * 9)
                block(bag, (0.56, 0.84, 0.19), (x + shift, front - 0.58 - row * 0.90, z + 0.09 + 0.165 * layer), "sack", 0.085, about("z", 4 * math.sin(row * 5 + layer * 3 + x)), fine=fine)
    # The tree lies along the right side, its foot to the front
    steps = 7 if fine else 2
    y0, y1 = front - 0.35, back + 0.22
    rim = [(y0 - 0.30, 0.10), (y0 - 0.34, 0.30)]
    for k in range(steps):
        t = (k + 1) / steps
        rim += [(y0 - 0.34 - (y0 - 0.34 - y1) * t, 0.30 * (1 - t) ** 0.8 + 0.02)] + ([(y0 - 0.34 - (y0 - 0.34 - y1) * t, 0.30 * (1 - t) ** 0.8 + 0.065)] if fine and k < steps - 1 else [])
    turns = np.linspace(0, math.tau, 11 if fine else 6)
    wobble = 1 + 0.10 * np.sin(turns * 4)
    grid(bag, [[(0.62 + r * w * math.cos(a), y, z + 0.33 + r * w * math.sin(a)) for a, w in zip(turns, wobble)] for y, r in rim], "fir", flip=True)
    tube(bag, [(0.62, y0, z + 0.33), (0.62, y0 - 0.34, z + 0.33)], 0.05, "wood", 7)
    belt(bag, front - 1.0, [(-0.99, BED + 0.03), (-0.95, z + 0.50), (0.24, z + 0.53), (0.44, z + 0.64), (0.80, z + 0.64), (0.99, BED + 0.03)])
    belt(bag, front - 2.0, [(-0.99, BED + 0.03), (-0.95, z + 0.36), (0.24, z + 0.37), (0.48, z + 0.54), (0.76, z + 0.54), (0.99, BED + 0.03)])


LOADS = (boards, moving_house, sacks)  # which one it is the game picks, as it picks the grilles of other cars


def drift(bag, x0, x1, y0, y1, z, depth, stuff="snow"):
    """Snow on something flat. At rest it lies just under it; the game lifts it."""
    edge = 0.16
    line = lambda a, b: np.unique(np.concatenate([[a, a + edge * 0.3, a + edge], np.arange(a + edge, b - edge, 0.35), [b - edge, b - edge * 0.3, b]]))
    xs, ys = line(x0, x1), line(y0, y1)
    x, y = np.meshgrid(xs, ys, indexing="ij")
    near = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(y - y0, y1 - y))
    deep = depth * np.sqrt(np.clip(1 - (1 - np.clip(near / edge, 0, 1)) ** 2, 0, 1))
    a, b = np.gradient(deep, xs, axis=0), np.gradient(deep, ys, axis=1)
    light = unit(np.stack([-a, -b, np.ones_like(a)], -1).reshape(-1, 3))
    m, n = x.shape
    i, j = (g.ravel() for g in np.meshgrid(np.arange(m - 1), np.arange(n - 1), indexing="ij"))
    at = i * n + j
    faces = np.concatenate([np.stack([at, at + n, at + n + 1], 1), np.stack([at, at + n + 1, at + 1], 1)])
    bag.lists["body"].append((np.stack([x.ravel(), y.ravel(), np.full(x.size, z - 0.006)], 1), light, faces, np.full(x.size, st.NUMBER[stuff]), np.stack([deep.ravel(), 0 * deep.ravel()], 1)))


def tent(bag, front, back, half, low, high, fine=True, bays=5):
    """Cloth over bows: it hangs in a little between them, and its roof too."""
    long = front - back
    n = 41 if fine else 3
    y = np.linspace(front, back, n)
    sag = np.sin(math.pi * (front - y) / long * bays) ** 2 if fine else 0 * y
    round_ = np.radians(np.linspace(0, 90, 5 if fine else 2))
    r = 0.07
    rows = [(0.0, z, 1.0) for z in np.linspace(low, high - r, 7 if fine else 2)]  # inwards, height, how much it hangs
    rows += [(r - r * math.cos(a), high - r + r * math.sin(a), 1 - a / 1.9) for a in round_[1:]]
    rows += [(r + (half - r) * t, high + 0.055 * (1 - (1 - t) ** 2), 1.0) for t in ((0.3, 0.65, 1.0) if fine else (1.0,))]
    for side in (1, -1):
        places = []
        for k, (into, z, hangs) in enumerate(rows):
            on_wall = k < (7 if fine else 2)
            deep = 0.022 * sag * hangs * (math.sin(math.pi * np.clip((z - low) / (high - low), 0.0, 1)) * 0.7 + 0.3 if on_wall else 1)
            places.append(np.stack([np.full(n, half - into) - (deep if on_wall else 0), y, z - (0 if on_wall else 1) * deep * (1 - 0.5 * (into < r))], 1) * [side, 1, 1])
        places = np.array(places)
        many = 7 if fine else 2
        u = (front - y) / long if side < 0 else (y - back) / long
        spots = np.stack([np.stack([u * livery.SIDE, np.full(n, livery.TALL - (z - low))], 1) for _, z, _ in rows])
        spots = np.clip(spots, [0.01, 0.01], [livery.SIDE - 0.01, 9]) / [livery.WIDE, livery.HIGH]
        spots[many:] = np.array(GROUND) / [livery.WIDE, livery.HIGH]
        grid(bag, places[:many], "canvas", side < 0, spots[:many].reshape(-1, 2))
        ground = np.tile(np.array(GROUND) / [livery.WIDE, livery.HIGH], (n * (len(rows) - many + 1), 1))
        grid(bag, places[many - 1:], "canvas", side < 0, ground)
    # Both ends: flat, with the line of the roof
    line = [(half - into, z) for into, z, _ in rows]
    loop = np.array(line + [(-x, z) for x, z in line[-2::-1]])
    for at, way in ((front, 1), (back, -1)):
        places = np.stack([loop[:, 0], np.full(len(loop), at + 0.002 * way), loop[:, 1]], 1)
        places = np.concatenate([places, [[0, at + 0.002 * way, low]]])
        spots = tile(places[:, 0], places[:, 2], 0, 0, low, side=False) if way < 0 else np.tile(GROUND, (len(places), 1))
        faces = [(len(loop), i, i + 1) for i in range(len(loop) - 1)]
        bag.add(places, np.tile(Y * way, (len(places), 1)), faces, "canvas", extra=np.clip(spots, 0.01, 99) / [livery.WIDE, livery.HIGH])
    if fine:  # the cord along its hem
        for side in (-1, 1):
            tube(bag, [(side * (half + 0.006), a, low + 0.05 + 0.012 * (i % 2)) for i, a in enumerate(np.linspace(front - 0.05, back + 0.05, 33))], 0.006, "trim", 4)


def chest(bag, front, back, half, low, high, fine=True):
    """A box of smooth walls in a frame of metal, with two doors behind."""
    mid, long = (front + back) / 2, front - back
    block(bag, (half * 2 - 0.02, long - 0.02, high - low - 0.02), (0, mid, (low + high) / 2), "white", 0.01, fine=False)
    printed(bag, front - 0.04, back + 0.0, half, low + 0.06, high - 0.04, "panel")
    rim = lambda size, at: block(bag, size, at, "zinc", 0.012, fine=fine)
    for side in (-1, 1):
        rim((0.05, long + 0.03, 0.07), (side * (half - 0.010), mid, low + 0.03))
        rim((0.05, long + 0.03, 0.05), (side * (half - 0.010), mid, high - 0.02))
        for y in (front, back):
            rim((0.055, 0.055, high - low), (side * (half - 0.012), y, (low + high) / 2))
        if fine:
            for x in (0.045, 0.955):  # rods that lock the doors, and their handles
                tube(bag, [(side * x, back - 0.022, low + 0.05), (side * x, back - 0.022, high - 0.06)], 0.011, "zinc", 6)
            for z in (0.18, 0.5, 0.82):
                block(bag, (0.11, 0.02, 0.05), (side * (half - 0.05), back - 0.018, low + (high - low) * z), "zinc", 0.006, fine=False)
    rim((half * 2, 0.05, 0.07), (0, back, low + 0.03))
    rim((half * 2, 0.05, 0.05), (0, back, high - 0.02))
    rim((half * 2, 0.05, 0.05), (0, front, high - 0.02))
    block(bag, (0.008, 0.01, high - low - 0.1), (0, back - 0.004, (low + high) / 2), "dark", 0.001, fine=False)


def cooler(bag, front, high, fine=True):
    """What keeps it cold: a unit on the front wall, over the cab."""
    block(bag, (1.10, 0.34, 0.30), (0, front + 0.17, high - 0.20), "white", 0.06, fine=fine)
    for z in (0.10, 0.17, 0.24) if fine else ():
        block(bag, (0.80, 0.02, 0.03), (0, front + 0.345, high - 0.02 - z), "ink", 0.005, fine=False)


# --- The tow truck ------------------------------------------------------------------------------------------
LOAD = -2.78  # the middle of the car it carries
DECK = 1.00


def platform(bag, front, back, half, fine=True):
    """A bed that tilts: two tracks for wheels, a printed skirt, ramps folded behind, and a short crane before it."""
    mid, long = (front + back) / 2, front - back
    sx, sy, sw, sh = livery.places()["skirt"]
    for side in (-1, 1):
        block(bag, (0.52, long, 0.05), (side * 0.72, mid, DECK - 0.03), "zinc", 0.008, fine=False)
        block(bag, (0.05, long, sh), (side * (half - 0.025), mid, DECK - 0.10), "green", 0.006, fine=False)
        ends = [(back, front), (front, back)][side < 0]
        wall(bag, [(side * half, ends[0], DECK - 0.10 - sh / 2), (side * half, ends[1], DECK - 0.10 - sh / 2), (side * half, ends[1], DECK - 0.10 + sh / 2), (side * half, ends[0], DECK - 0.10 + sh / 2)], X * side, [(sx, sy + sh), (sx + sw, sy + sh), (sx + sw, sy), (sx, sy)], "panel", 0.002)
        block(bag, (0.50, 0.05, 0.62), (side * 0.70, back + 0.02, DECK + 0.30), "zinc", 0.01, about("x", 8), fine=False)  # a ramp, standing
        for k in range(5) if fine else ():
            block(bag, (0.48, 0.03, 0.03), (side * 0.70, back - 0.015 + 0.018 * k, DECK + 0.08 + 0.12 * k), "ink", 0.004, about("x", 8), fine=False)
        for k in range(16) if fine else ():
            block(bag, (0.44, 0.02, 0.008), (side * 0.72, front - long * (k + 0.5) / 16, DECK), "ink", 0.002, fine=False)
    block(bag, (0.90, long - 0.1, 0.03), (0, mid, DECK - 0.06), "ink", 0.006, fine=False)
    for y in np.linspace(front - 0.2, back + 0.3, 6):
        block(bag, (half * 2 - 0.1, 0.07, 0.12), (0, y, DECK - 0.14), "ink", 0.006, fine=False)
    bx, by, bw, bh = livery.places()["board"]
    block(bag, (2.0, 0.04, 0.25), (0, back + 0.02, DECK - 0.10), "green", 0.006, fine=False)
    wall(bag, [(-1, back, DECK - 0.225), (1, back, DECK - 0.225), (1, back, DECK + 0.025), (-1, back, DECK + 0.025)], -Y, [(bx, by + bh), (bx + bw, by + bh), (bx + bw, by), (bx, by)], "panel", 0.003)
    # The crane: a post on the right, and an arm in three pieces that lies folded across behind the cab
    y = CAB - 0.26
    block(bag, (1.90, 0.20, 0.14), (0, y, 0.80), "ink", 0.02, fine=fine)
    block(bag, (0.24, 0.24, 1.15), (0.20, y, 1.40), "green", 0.05, fine=fine)
    block(bag, (1.30, 0.17, 0.17), (-0.25, y, 2.06), "film_white", 0.03, about("y", 7), fine=fine)
    block(bag, (1.20, 0.13, 0.13), (-0.20, y, 1.86), "green", 0.025, about("y", -5), fine=fine)
    block(bag, (0.16, 0.16, 0.34), (-0.86, y, 1.98), "ink", 0.04, fine=fine)
    if fine:
        tube(bag, [(0.30, y - 0.10, 1.25), (-0.30, y - 0.10, 1.84)], 0.035, "zinc", 8)
        for side in (-1, 1):
            tube(bag, [(side * 0.90, y, 0.80), (side * 0.90, y, 0.30)], 0.045, "zinc", 8)
            block(bag, (0.20, 0.20, 0.03), (side * 0.90, y, 0.29), "ink", 0.008, fine=False)


def beacons(bag, fine=True, y=0.72, z=2.165):
    """A bar of amber light on a roof: on the cab of the tow truck, and with other numbers on the pickup of the patrol."""
    for side in (-1, 1):
        block(bag, (0.46, 0.20, 0.10), (side * 0.40, y, z + 0.05), "dome", 0.04, fine=fine)
        block(bag, (0.05, 0.10, 0.10), (side * 0.45, y, z - 0.025), "ink", 0.01, fine=False)
    block(bag, (1.30, 0.22, 0.03), (0, y, z), "ink", 0.01, fine=False)
    block(bag, (0.32, 0.20, 0.10), (0, y, z + 0.05), "ink", 0.03, fine=fine)


def straps(bag, wheels, r, half, fine=True):
    """Belts over the tyres of the car on the bed, and a wedge behind each."""
    for x, y in wheels:
        for side in (-1, 1):
            a = np.radians(np.linspace(-35, 215, 14))
            line = np.stack([np.full(14, side * x), y + (r + 0.012) * np.cos(a), DECK + r + (r + 0.012) * np.sin(a)], 1)
            grid(bag, [[q - [0.03, 0, 0], q + [0.03, 0, 0]] for q in line], "strap")
            for way in (-1, 1):
                block(bag, (0.20, 0.13, 0.11), (side * x, y + way * (r + 0.02), DECK + 0.045), "strap", 0.03, about("x", way * 20), fine=fine)


# --- All of it ----------------------------------------------------------------------------------------------
KINDS = {
    "saiga_van": {"end": -2.85, "rear": -1.62},
    "saiga_bed": {"end": -3.12, "rear": -1.50},
    "saiga_tent": {"end": -3.12, "rear": -1.50},
    "saiga_box": {"end": -3.20, "rear": -1.50},
    "saiga_tow": {"end": -5.35, "rear": -3.30},
}


def build(name, fine=True, loaded=True):
    """A bag with everything but the wheels, and where those go, in the numbers of the drawing."""
    k = KINDS[name]
    van = name == "saiga_van"
    one = Cab(name, VAN if van else LONE, van)
    bag = one.shell(fine)
    one.rest(bag, fine)
    bag.mirror()
    one.middle(bag, fine)
    end, rear = k["end"], k["rear"]
    x = HALF - 0.025 - TYRE / 2
    hubs = {"wheel_f": (x, AXLE, R), "wheel_b": (x, rear, R)}
    wheels = []
    if van:
        decals(bag, one)
        st.plate(bag, (0, car.y_on(one.skin, 0.02, 0.70, -1) - 0.008, 0.70), -1, 0, frame=fine)
    else:
        frame(bag, rear, end, fine)
        for side in (-1, 1):
            bag.take(st.wheel(R, TYRE, 0.205, "steel", fine=False, steps=20), (side * (x - TYRE - 0.03), rear, R))  # the second tyre of each pair
    if name in ("saiga_bed", "saiga_tent"):
        bed(bag, CAB - 0.12, end, 1.05, fine)
    if name == "saiga_bed" and loaded:
        for i, one_load in enumerate(LOADS):
            with st.picked("grille", i):
                one_load(bag, CAB - 0.16, end + 0.05, fine)
    if name == "saiga_tent":
        tent(bag, CAB - 0.13, end - 0.02, 1.085, BED + 0.36, BED + 1.80, fine)
    if name == "saiga_box":
        chest(bag, CAB - 0.12, end, 1.06, BED - 0.06, BED + 1.56, fine)
        block(bag, (1.9, 3.1, 0.07), (0, -1.5, BED - 0.10), "ink", 0.006, fine=False)
        cooler(bag, CAB - 0.12, BED + 1.56, fine)
    if name == "saiga_tow":
        platform(bag, CAB - 0.50, end, 1.05, fine)
        beacons(bag, fine)
        dx, dy, dw, dh = livery.places()["door"]
        for side in (1, -1):
            made, (y0, y1), low = Bag(), (0.36, 1.26), 0.46
            sheet(made, deeper(one.skin, -0.003), one.wrap, [one.wrap.s(*q) for q in ((y1, low), (y0, low), (y0, low + (y1 - y0) * dh / dw), (y1, low + (y1 - y0) * dh / dw))], "panel", gap=0, hem=0, cell=0.2, turn=12)
            places, light, faces, _, _ = made.whole()
            u = (places[:, 1] - y0) / (y1 - y0)
            spots = np.stack([dx + (u if side > 0 else 1 - u) * dw, dy + dh - (places[:, 2] - low) * dw / (y1 - y0)], 1)
            bag.add(places * [side, 1, 1], light * [side, 1, 1], faces, "panel", extra=spots / [livery.WIDE, livery.HIGH])
    return one, bag, hubs


def decals(bag, one):
    """The firm on the metal of a van. No sheet over it: the paint itself learns where in the picture it is, so print and metal can't come apart."""
    low, front, back, t = 0.76, 0.18, -2.66, livery.TALL
    big = livery.SIDE / (front - back)
    those = bag.lists["body"]
    for n, (places, light, faces, kinds, extra) in enumerate(list(those)):
        if not (kinds == st.NUMBER["paint"]).any():
            continue
        way = unit(light[faces].mean(1))
        mid = places[faces].mean(1)
        painted = (kinds[faces] == st.NUMBER["paint"]).all(1)
        side = painted & (np.abs(way[:, 0]) > 0.75) & (mid[:, 1] < front + 0.1)
        rear = painted & ~side & (way[:, 1] < -0.75) & (mid[:, 1] < -2)
        keep, back_to = np.unique(faces[~(side | rear)], return_inverse=True)
        those[n] = (places[keep], light[keep], back_to.reshape(-1, 3), kinds[keep], extra[keep])
        for which in (1, -1):
            those_ = faces[side & (np.sign(mid[:, 0]) == which)]
            if len(those_):
                u = (places[:, 1] - back) / (front - back)
                spots = np.stack([(u if which > 0 else 1 - u) * livery.SIDE, t - (places[:, 2] - low) * big], 1)
                used, those_ = np.unique(those_, return_inverse=True)
                bag.add(places[used], light[used], those_, "panel", extra=spots[used] / [livery.WIDE, livery.HIGH])
        if rear.any():
            spots = np.stack([livery.SIDE + livery.BACK / 2 + places[:, 0] * 1.22, t - (places[:, 2] - low) * 1.06], 1)
            used, those_ = np.unique(faces[rear], return_inverse=True)
            bag.add(places[used], light[used], those_, "panel", extra=spots[used] / [livery.WIDE, livery.HIGH])


# --- For the game ---------------------------------------------------------------------------------------------
CARRIES = ("saloon", "crossover", "minivan")
MASS = {"saiga_van": 2600, "saiga_bed": 3000, "saiga_tent": 3200, "saiga_box": 3000, "saiga_tow": 4800}  # kilograms; above 5000 the game takes it for a bus
DRIVER = (-0.46, 0.68, 0.96)


def snow_on(name, one):
    """What lies on one that has stood for days."""
    bag = one.snow()
    end = KINDS[name]["end"]
    front = CAB - 0.12
    if name == "saiga_bed":
        drift(bag, -1.0, 1.0, end + 0.04, front - 0.04, BED + 0.02, 0.14)
    if name == "saiga_tent":
        drift(bag, -1.05, 1.05, end, front, BED + 1.85, 0.22)
    if name == "saiga_box":
        drift(bag, -1.05, 1.05, end, front, BED + 1.57, 0.22)
    if name == "saiga_tow":
        for side in (-1, 1):
            drift(bag, side * 0.72 - 0.25, side * 0.72 + 0.25, end + 0.1, CAB - 0.55, DECK, 0.10)
    return bag


def moved(bag, by):
    for those in bag.lists.values():
        those[:] = [(places + [0, by, 0], *rest) for places, *rest in those]
    return bag


def export(name, folder):
    """All parts as StreetCars wants them, with the middle of the lorry at the origin."""
    end = KINDS[name]["end"]
    shift = -(NOSE + end) / 2
    wheel = st.wheel(R, TYRE, 0.205, "lorry", bright="steel")
    plain = st.wheel(R, TYRE, 0.205, "lorry", fine=False, steps=16)

    def on_wheels(bag, hubs, wheel):
        for x, y, z in hubs.values():
            for side in (1, -1):
                bag.take(wheel, (x * side, y, z), None if side > 0 else about("z", 180))
        return bag
    one, body, hubs = build(name)
    with st.eased():
        stand = on_wheels(build(name)[1], hubs, wheel)
        stand.take(snow_on(name, one))
    far = on_wheels(build(name, fine=False)[1], hubs, plain)
    driver, riders = Bag(), Bag()
    st.person(driver, DRIVER, "coat_a", "wool", one.wheel_at)
    st.person(riders, (0.55, 0.68, 0.96), "coat_b", "trim")
    st.person(riders, (0.10, 0.68, 0.96), "coat_c", "coat_b", tall=0.94)
    things = {"body": body, "stand": stand, "far": far, "driver": driver, "riders": riders}
    tail = np.array([0.82, end - 0.02, 0.70])
    if name == "saiga_van":
        tail = lift(one.skin, one.wrap, [np.mean(np.asarray(one.tail_lamp()), 0)])[0]
    head = lift(one.skin, one.wrap, [np.mean(np.asarray(one.p["lamp"](one.wrap)), 0)])[0]
    tall = float(far.whole()[0][:, 2].max())
    place = lambda at: [round(float(at[0]), 3), round(float(at[2]), 3), round(float(-(at[1] + shift)), 3)]
    facts = {"length": round(NOSE - end, 3), "width": HALF * 2 if name == "saiga_van" else 2.17, "height": round(tall, 3), "wheelbase": round(AXLE - KINDS[name]["rear"], 3), "wheel": R, "tyre": TYRE, "front_axle": round(-(AXLE + shift), 3),
        "head": place(head), "tail": place(tail), "eye": place((DRIVER[0], DRIVER[1] - 0.18, DRIVER[2] + 0.70)), "mass": MASS[name]}
    if name == "saiga_tow":
        facts |= {"flash": [place((side * 0.40, 0.72, 2.27)) for side in (-1, 1)], "load": place((0, LOAD, DECK)), "carries": list(CARRIES)}
        for kind in CARRIES:
            p = __import__(kind).LINES
            belts = Bag()
            x = p["half"] + p.get("track_in", -0.020) - p["tyre"] / 2
            straps(belts, [(x, y + LOAD) for y in p["axles"]], p["r"], 1.05, False)
            things["straps_" + kind] = belts
    for bag in things.values():
        moved(bag, shift)
    things["wheel"] = wheel
    for hub, (x, y, z) in hubs.items():
        things[hub + "r"], things[hub + "l"] = (x, y + shift, z), (-x, y + shift, z)
    st.write(os.path.join(folder, name, "car.gltf"), things, {"size": facts})
    with open(os.path.join(folder, name, "facts.json"), "w") as out:
        json.dump(facts, out)
    with open(os.path.join(folder, "saiga.json"), "w") as out:  # what the materials from FIRST on are, and the prints
        json.dump({"first": FIRST, "stuff": [one for one in st.stuff_list() if one[0] in OWN], "indoors": INDOORS, "print": livery.list_for_game()}, out, indent=0, ensure_ascii=False)
    livery.atlas(os.path.join(folder, "saiga.png"), ground=False)
    print("FACTS", name, json.dumps(facts))


# --- Pictures ------------------------------------------------------------------------------------------------

def carried_car(bag, kind):
    """One of our street cars, on the bed."""
    module = __import__(kind)
    other = car.Car(kind, module.LINES)
    things, hubs = car.build(other, "x", "draft")
    at = (0, LOAD, DECK)
    bag.take(things["body"], at)
    for x, y, z in hubs.values():
        for side in (1, -1):
            bag.take(things["wheel"], (x * side, y + LOAD, z + DECK), None if side > 0 else about("z", 180))
    straps(bag, [(x, y + LOAD) for x, y, _ in hubs.values()], module.LINES["r"], 1.05)


def show(name, bag, hubs, views, firm, colour, clay=False, ends=None, tall=1.0):
    """`ends` are tail and nose, `tall` how high it is beside a lorry."""
    kit, bpy = st.kit, st.kit.bpy
    kit.fresh()
    kit.stage()
    paints = st.paints_for(colour, clay)
    folder = os.path.abspath(os.path.join(HERE, "..", "..", "..", "captures", "street"))
    atlas = os.path.join(folder, "livery", "atlas.png")
    os.makedirs(os.path.dirname(atlas), exist_ok=True)
    livery.atlas(atlas, 400)
    for what in PRINT:
        made = paints[st.NUMBER[what]]
        made.blend_method = "BLEND"
        tree = made.node_tree
        picture = tree.nodes.new("ShaderNodeTexImage")
        picture.image = bpy.data.images.load(atlas)
        main = tree.nodes["Principled BSDF"]
        tree.links.new(picture.outputs["Color"], main.inputs["Base Color"])
        tree.links.new(picture.outputs["Alpha"], main.inputs["Alpha"])
    wheel = st.wheel(R, TYRE, 0.205, "lorry", bright="steel")
    for (x, y, z) in hubs.values():
        for side in (1, -1):
            bag.take(wheel, (x * side, y, z), None if side > 0 else about("z", 180))
    row = list(livery.FIRMS).index(firm) * livery.TALL / livery.HIGH if firm in livery.FIRMS else 0
    for kind in ("body", "glass"):
        data = bag.whole(kind)
        made = st.to_mesh(name + kind, data, paints)
        mesh = made.data
        layer = mesh.uv_layers.new(name="print")
        own = np.zeros(len(mesh.loops), int)
        mesh.loops.foreach_get("vertex_index", own)
        uv = data[4][own] * [1, 1]
        strip = uv[:, 1] >= livery.TALL * len(livery.FIRMS) / livery.HIGH - 1e-6
        uv[:, 1] = 1 - (uv[:, 1] + np.where(strip, 0, row))
        layer.data.foreach_set("uv", uv.astype(np.float32).ravel())
    low, high = -2.9 if "tow" not in name else -5.2, 2.75
    low, high = ends or (low, high)
    mid, size = (low + high) / 2, (high - low) / 5.8
    sights = {"front": ((6.2 * size, mid + 7.2 * size, 1.9), (0, mid + 0.1, 1.12), 58), "back": ((5.9 * size, mid - 7.8 * size, 2.1), (0.2, mid + 0.1, 1.15), 47), "left": ((-7.6, mid - 5.6, 1.9), (0, mid, 1.15), 55 / size), "side": ((15 * size, mid, 1.5), (0, mid, 1.22), 78),
        "face": ((2.6, 6.4, 1.5), (0.1, 2.2, 1.05), 62), "nose": ((0, 10, 1.3), (0, 2, 1.15), 85), "tail": ((0, low - 7, 1.4), (0, low, 1.2), 65), "top": ((4.5, 6.5, 5.0), (0, 0.4, 0.9), 50)}
    for one in views:
        eye, at, lens = sights[one]
        at = (*at[:2], at[2] * tall)
        kit.shoot(os.path.join(folder, f"{name}_{firm}_{one}.png"), eye, at, (1280, 800) if "FULL" in os.environ else (960, 600), lens, samples=40 if "FULL" in os.environ else 12)


def main():
    given = sys.argv[sys.argv.index("--") + 1:]
    name = given[0]
    said = dict(one.split("=") for one in given[1:] if "=" in one)
    if "into" in said:
        for one in KINDS if name == "all" else [name]:
            export(one, said["into"])
        return
    firm = said.get("firm", "perforatych")
    kept = os.path.join(HERE, "..", "..", "..", "captures", "street", f"{name}_{said.get('load', '')}.pickle")  # only to take more pictures of the same thing: `again`
    if "again" in given:
        with open(kept, "rb") as file:
            bag, hubs = pickle.load(file)
    else:
        _, bag, hubs = build(name)
        if said.get("load"):
            carried_car(bag, said["load"])
        os.makedirs(os.path.dirname(kept), exist_ok=True)
        with open(kept, "wb") as file:
            pickle.dump((bag, hubs), file)
    print("TRIANGLES", name, bag.count())
    colour = tuple(float(v) for v in said["paint"].split(",")) if "paint" in said else (0.58, 0.58, 0.565)
    if "only" in given:
        return
    show(name, bag, hubs, said.get("look", "front,back").split(","), firm, colour, "rough" in given)


if __name__ == "__main__":
    main()
