"""Tyres for 13 inch rims. They turn round X and their outside looks along +X, like every wheel here.

rally()   after the НИИШП-Ралли 2000 in 175/70 R13, the soft winter tyre of Russian rallies.
winter()  an ordinary studless winter tyre in the size the car left the works with. Its tread is a guess.
"""
import math
import random

import kit

RALLY, WINTER = 0.291, 0.283  # radius


def fix_outside(made):
    """Turn all faces outwards, piece by piece."""
    mesh = kit.bmesh.new()
    mesh.from_mesh(made.data)
    kit.bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(made.data)
    mesh.free()


# --- The rally tyre ------------------------------------------------------------------------------
#
# 582 mm across, as a shop for motor sport lists it. The tread is read off a photo in the magazine За рулём, taken
# straight on: five rows, 41 mm from block to block, which makes 44 round the tyre. Millimetres on that photo
# come from the usual tread width of this size, 138 mm. Guessed: how deep the tread is, 9.5 mm.

ROUND, GROUND, BLOCK = 44, 0.0095, 0.0105
SIDE = [(0.1700, 0.0480), (0.1765, 0.0535), (0.1815, 0.0620), (0.1850, 0.0705), (0.1900, 0.0745), (0.1908, 0.0757), (0.1924, 0.0759), (0.1934, 0.0752), (0.2050, 0.0805), (0.2180, 0.0842), (0.2330, 0.0862), (0.2450, 0.0860),
    (0.2540, 0.0843), (0.2547, 0.0850), (0.2561, 0.0847), (0.2568, 0.0837), (0.2640, 0.0815), (0.2700, 0.0785), (0.2745, 0.0745), (0.2780, 0.0690), (0.2807, 0.0580), (0.2815, 0.0250), (0.2815, 0.0)]


def side(r):
    """How far out the side of the tyre is at this radius."""
    for (r0, x0), (r1, x1) in zip(SIDE, SIDE[1:]):
        if r0 <= r <= r1 and r1 > r0:
            return x0 + (x1 - x0) * (r - r0) / (r1 - r0)
    raise ValueError(r)


def top(x):
    """Radius of the tread: slightly round, and falling away at the shoulder."""
    return RALLY - 0.6 * x * x - max(0.0, abs(x) - 0.056) ** 2 * 22


def between(line, u):
    if u <= 0:
        return line[0][1]
    for (a, p), (b, q) in zip(line, line[1:]):
        if a <= u <= b:
            return p + (q - p) * (u - a) / (b - a)
    return line[-1][1]


STAIRS = [(0, 0), (0.325, 0), (0.335, 0.5), (0.655, 0.5), (0.665, 1), (1, 1)]  # the ends of a block
SLIT = [(0, 0), (0.44, 0.18), (0.56, 0.82), (1, 1)]  # the slits across it


def block(corners, faces, left, right, long, drop, sway, spine, outer, place):
    """One block, sawn into five by slits. It is `long` round the tyre and its ends step down by `drop` from left to
    right. Its nearer half stands `sway` further to the right, and all of it leans a little. With `spine` the slits
    stop short of the middle. With `outer` its right end runs on down the side of the tyre as a tooth."""
    many, slits, whole = 5, 0.0030, right - left

    def gap(n, u):
        return 0.0 if n in (0, many) or (spine and 0.352 < u < 0.648) else 0.00034

    for n in range(many):
        aside = sway * (0.5 if n < many / 2 - 0.5 else -0.5 if n > many / 2 - 0.5 else 0.12) / whole
        # u runs from 0 to 1 over the block. This piece begins and ends a little aside of that, but the slits stay
        # where they are, so that both neighbours of a slit follow the same line.
        begin, end = aside, 1.0 if outer else 1.0 + aside
        nodes = sorted({begin, end} | {begin + (end - begin) * u for u, _ in STAIRS[1:-1]} | {u for u, _ in SLIT if begin < u < end} | ({0.35, 0.354, 0.646, 0.65} if spine else set()))

        def line(k, u):  # along the tyre; k = 0 is the near end and k = 5 the far one
            middle = (k / many - 0.5) * long
            if k in (0, many):
                return middle - (between(STAIRS, (u - begin) / (end - begin)) - 0.5) * drop
            return middle - (between(SLIT, u) - 0.5) * slits

        near = [line(n, u) + gap(n, u) for u in nodes]
        far = [line(n + 1, u) - gap(n + 1, u) for u in nodes]

        def across(u, v):
            return left + whole * u + (0.0 if outer and u == end else 0.045 * v)

        first = len(corners)
        for v in (near, far):
            for depth in (0.0, BLOCK):
                for u, one in zip(nodes, v):
                    x = across(u, one)
                    corners.append(place(x, one, top(x) - depth))
        m = len(nodes)
        a, a_low, b, b_low = (first + k * m for k in range(4))
        for k in range(m - 1):
            faces.append((a + k, a + k + 1, b + k + 1, b + k))
            for high, low, cut in ((a, a_low, n), (b, b_low, n + 1)):
                if cut in (0, many) or gap(cut, nodes[k]) or gap(cut, nodes[k + 1]):  # inside the spine there is no wall
                    faces.append((high + k, low + k, low + k + 1, high + k + 1))
        faces.append((a, b, b_low, a_low))
        if not outer:
            faces.append((a + m - 1, a_low + m - 1, b_low + m - 1, b + m - 1))
            continue
        tooth = len(corners)
        for one in (near[-1], far[-1]):
            corners.append(place(0.0797, one, 0.2712))
            corners.append(place(0.0788, one, 0.2630))
        faces += [(a + m - 1, tooth, tooth + 2, b + m - 1), (tooth, tooth + 1, tooth + 3, tooth + 2),
            (a + m - 1, a_low + m - 1, tooth + 1, tooth), (b + m - 1, tooth + 2, tooth + 3, b_low + m - 1)]


def rally_tread(rubber):
    corners, faces, pitch = [], [], math.tau / ROUND
    for i in range(ROUND):
        def placed(turned, shift):
            """Rows on the left are the ones on the right turned round by half a circle, as on the real one."""
            def place(x, v, r):
                x, v = (-x, -v) if turned else (x, v)
                turn = (i + shift) * pitch + v / RALLY
                return (x, r * math.sin(turn), r * math.cos(turn))
            return place
        block(corners, faces, -0.0125, 0.0125, 0.0320, 0.0064, 0.0026, True, False, placed(False, 0))
        for turned in (False, True):
            block(corners, faces, 0.0158, 0.0368, 0.0312, 0.0078, 0.0040, False, False, placed(turned, 0.5))
            block(corners, faces, 0.0445, 0.0690, 0.0330, -0.0042, -0.0034, False, True, placed(turned, 0.04))
    made = kit.thing("tread", corners, faces, rubber, 25)
    fix_outside(made)
    return made


# Raised letters, 10 high, each as its width and its closed lines. Drawn here and taken from no typeface.
LETTERS = {
    "Н": (7, [[(0, 0), (1.8, 0), (1.8, 4.1), (5.2, 4.1), (5.2, 0), (7, 0), (7, 10), (5.2, 10), (5.2, 5.9), (1.8, 5.9), (1.8, 10), (0, 10)]]),
    "И": (7.2, [[(0, 0), (2, 0), (5.4, 6.8), (5.4, 0), (7.2, 0), (7.2, 10), (5.2, 10), (1.8, 3.2), (1.8, 10), (0, 10)]]),
    "Ч": (6.8, [[(5, 0), (6.8, 0), (6.8, 10), (5, 10), (5, 5.7), (2.4, 5.7), (1.8, 6.3), (1.8, 10), (0, 10), (0, 5.5), (1.6, 3.9), (5, 3.9)]]),
    "Ё": (6, [[(0, 0), (6, 0), (6, 1.8), (1.8, 1.8), (1.8, 4.1), (5.4, 4.1), (5.4, 5.9), (1.8, 5.9), (1.8, 8.2), (6, 8.2), (6, 10), (0, 10)], [(1, 10.9), (2.4, 10.9), (2.4, 12.3), (1, 12.3)], [(3.6, 10.9), (5, 10.9), (5, 12.3), (3.6, 12.3)]]),
    "-": (3.2, [[(0, 4), (3.2, 4), (3.2, 5.9), (0, 5.9)]]),
    "Р": (6.4, [[(0, 0), (1.8, 0), (1.8, 3.4), (4.6, 3.4), (6.4, 5), (6.4, 8.4), (4.8, 10), (0, 10)], [(1.8, 5.2), (4, 5.2), (4.6, 5.8), (4.6, 7.6), (4, 8.2), (1.8, 8.2)]]),
    "А": (8, [[(0, 0), (1.9, 0), (2.5, 2), (5.5, 2), (6.1, 0), (8, 0), (5, 10), (3, 10)], [(3.1, 3.8), (4.9, 3.8), (4, 6.9)]]),
    "Л": (7.8, [[(0, 0), (1.9, 0), (3.9, 7), (5.9, 0), (7.8, 0), (4.9, 10), (2.9, 10)]]),
    "1": (3.4, [[(1.6, 0), (3.4, 0), (3.4, 10), (2, 10), (0, 8.4), (0, 6.4), (1.6, 7.6)]]),
    "7": (6.2, [[(1.3, 0), (3.3, 0), (6.2, 8.4), (6.2, 10), (0, 10), (0, 8.2), (4.2, 8.2)]]),
    "5": (6.2, [[(0, 0), (4.6, 0), (6.2, 1.6), (6.2, 4.7), (4.7, 6.2), (1.8, 6.2), (1.8, 8.2), (5.8, 8.2), (5.8, 10), (0, 10), (0, 4.4), (3.9, 4.4), (4.4, 3.9), (4.4, 2.3), (3.9, 1.8), (0, 1.8)]]),
    "0": (6.4, [[(1.6, 0), (4.8, 0), (6.4, 1.6), (6.4, 8.4), (4.8, 10), (1.6, 10), (0, 8.4), (0, 1.6)], [(2.3, 1.8), (1.8, 2.3), (1.8, 7.7), (2.3, 8.2), (4.1, 8.2), (4.6, 7.7), (4.6, 2.3), (4.1, 1.8)]]),
    "3": (6.2, [[(0, 0), (4.6, 0), (6.2, 1.6), (6.2, 4.2), (5.4, 5), (6.2, 5.8), (6.2, 8.4), (4.6, 10), (0, 10), (0, 8.2), (3.9, 8.2), (4.4, 7.7), (4.4, 6.4), (3.9, 5.9), (1.4, 5.9), (1.4, 4.1), (3.9, 4.1), (4.4, 3.6), (4.4, 2.3), (3.9, 1.8), (0, 1.8)]]),
    "R": (6.6, [[(0, 0), (1.8, 0), (1.8, 3.4), (2.8, 3.4), (4.6, 0), (6.6, 0), (4.7, 3.7), (6.4, 5.2), (6.4, 8.4), (4.8, 10), (0, 10)], [(1.8, 5.2), (4, 5.2), (4.6, 5.8), (4.6, 7.6), (4, 8.2), (1.8, 8.2)]]),
    "/": (4.4, [[(0, 0), (1.6, 0), (4.4, 10), (2.8, 10)]]),
    " ": (3.5, []),
}


def words(text, middle, rubber, size=0.92, foot=0.1972, apart=2.2):
    """Raised letters on the outer side, read from outside. `middle` is where they stand, in degrees clockwise from the top."""
    lines, at = [], 0.0
    for one in text:
        wide, shape = LETTERS[one]
        lines += [[((x + at) * size, y * size) for x, y in line] for line in shape]
        at += wide + apart
    made = kit.plate("words", lines, rubber, 0.6, 0.2)
    half = (at - apart) * size / 2000
    for v in made.data.vertices:
        along, up, out = v.co
        r = foot + up
        turn = math.radians(middle) + (along - half) / foot
        v.co = (side(r) + out, r * math.sin(turn), r * math.cos(turn))
    made.data.set_sharp_from_angle(angle=math.radians(20))
    return made


def trimmings(rubber):
    """What a mould leaves on both sides: the band of fine ribs, and a row of dashes under the teeth."""
    corners, faces, heights = [], [], (0.2145, 0.2180, 0.2330, 0.2450, 0.2490)  # with the bends of SIDE among them, or the ribs dive under
    for left in (1, -1):
        for i in range(420):
            turn, first = math.tau * i / 420, len(corners)
            for n, r in enumerate(heights):
                lift = 0.0 if n in (0, len(heights) - 1) else 0.0005
                for aside, up in ((-0.0008, -0.0002), (0.0, lift), (0.0008, -0.0002)):
                    t = turn + aside / r
                    corners.append((left * (side(r) + up), r * math.sin(t), r * math.cos(t)))
            faces += [(first + n * 3 + k, first + n * 3 + k + 1, first + n * 3 + k + 4, first + n * 3 + k + 3)[::left] for n in range(len(heights) - 1) for k in range(2)]
        for i in range(ROUND * 2):
            turn, first = math.tau * (i + 0.25) / (ROUND * 2), len(corners)
            for up in (-0.0004, 0.0007):
                for r, aside in ((0.2583, -0.0030), (0.2583, 0.0030), (0.2608, 0.0030), (0.2608, -0.0030)):
                    t = turn + aside / r
                    corners.append((left * (side(r) + up), r * math.sin(t), r * math.cos(t)))
            faces += [(first + k, first + (k + 1) % 4, first + 4 + (k + 1) % 4, first + 4 + k)[::left] for k in range(4)]
            faces.append((first + 4, first + 5, first + 6, first + 7)[::left])
    return kit.thing("trimmings", corners, faces, rubber, 25)


def rally(rubber):
    line = [*SIDE, *[(r, -x) for r, x in SIDE[-2::-1]]]
    return [kit.turned("carcass", line[::-1], rubber, 176), rally_tread(rubber), trimmings(rubber),
        words("НИИЧЁ-РАЛЛИ", 0, rubber), words("НИИЧЁ-РАЛЛИ", 180, rubber), words("175/70 R13", 90, rubber), words("175/70 R13", 270, rubber)]


# --- The ordinary one ----------------------------------------------------------------------------

def winter(rubber, pitches=58):
    crown = WINTER - 0.0085  # the ground between the blocks
    half = [(0.1700, 0.0480), (0.1765, 0.0535), (0.1815, 0.0620), (0.1850, 0.0705), (0.1900, 0.0738), (0.1908, 0.0750), (0.1924, 0.0752), (0.1934, 0.0745), (0.2050, 0.0785), (0.2180, 0.0808), (0.2190, 0.0818), (0.2206, 0.0818), (0.2216, 0.0809), (0.2330, 0.0803),
        (0.2450, 0.0785), (0.2460, 0.0793), (0.2474, 0.0791), (0.2484, 0.0778), (0.2560, 0.0755), (0.2640, 0.0718), (0.2700, 0.0672), (0.2738, 0.0610), (crown - 0.0012, 0.0500), (crown, 0.0250), (crown, 0.0)]
    line = half + [(r, -x) for r, x in half[-2::-1]]
    parts = [kit.turned("carcass", [*reversed(line)], rubber, 160)]
    # Blocks in five rows, each cut by two fine slits, as on a studless winter tyre.
    rows = [(-0.0660, -0.0420, 0.30, 0.0), (-0.0375, -0.0145, -0.35, 0.5), (-0.0100, 0.0100, 0.22, 0.0), (0.0145, 0.0375, 0.35, 0.5), (0.0420, 0.0660, -0.30, 0.0)]
    corners, faces, chance = [], [], random.Random(2101)
    pitch = math.tau / pitches

    def crest(x):  # the tread is slightly round and falls away at the shoulder
        return WINTER - 0.9 * x * x - max(0.0, abs(x) - 0.052) ** 2 * 34
    for a, b, slant, shift in rows:
        for i in range(pitches):
            start = (i + shift + chance.uniform(-0.03, 0.03)) * pitch
            for piece in range(3):
                t0, t1 = start + pitch * (0.02 + piece * 0.27), start + pitch * (0.02 + piece * 0.27 + 0.245)
                first, edge = len(corners), 0.0009
                for lift, inset in ((-0.0105, 0.0), (-edge, 0.0), (0.0, edge)):
                    for x, t, sx, st in ((a, t0, 1, 1), (b, t0, -1, 1), (b, t1, -1, -1), (a, t1, 1, -1)):
                        x, t = x + sx * inset, t + st * inset / WINTER
                        r, turn = crest(x) + lift, t + slant * (x - (a + b) / 2) / WINTER * 1.6
                        corners.append((x, r * math.sin(turn), r * math.cos(turn)))
                for ring in (0, 4):
                    faces += [(first + ring + k, first + ring + (k + 1) % 4, first + ring + 4 + (k + 1) % 4, first + ring + 4 + k) for k in range(4)]
                faces.append((first + 8, first + 9, first + 10, first + 11))
    blocks = kit.thing("blocks", corners, faces, rubber, 20)
    fix_outside(blocks)
    return [*parts, blocks]
