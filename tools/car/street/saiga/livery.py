"""Draws what is printed on the light lorries: firms that do not exist, and a tow service. Ours from the first line to the last.

    python3 tools/car/street/saiga/livery.py <folder>              # one picture for each firm, needs rsvg-convert, Open Sans and Noto Serif
    python3 tools/car/street/saiga/livery.py atlas <file.png>      # all of them as the game wants them

A picture shows, from left to right, the side of the body (SIDE wide) and its back (BACK wide), both TALL high. Both sides of a lorry get the same
picture, so nothing in it may point ahead. The tow truck has strips of its own, see tow(). Change the words here, build again, done."""
import math
import os
import subprocess
import sys

SIDE, BACK, TALL = 3.20, 2.10, 1.60  # metres
FINE = 240  # dots for a metre in the game
SANS, SERIF, THIN = "Open Sans", "Noto Serif", "Open Sans Condensed"


def text(x, y, high, words, fill="white", font=SANS, weight=800, anchor="start", more="", turn=0, wide=1.0):
    """`high` is the height of a capital letter, y its foot, measured from the top of the picture."""
    return f'<text transform="translate({x:.3f} {y:.3f}) rotate({turn}) scale({0.001 * wide:.6f} 0.001)" font-family="{font}" font-weight="{weight}" font-size="{high * 1400:.0f}" text-anchor="{anchor}" fill="{fill}" {more}>{words}</text>'


def at(x, y, size, drawing, turn=0, flip=1):
    """Something drawn in a square from -1 to 1, y up."""
    return f'<g transform="translate({x:.3f} {y:.3f}) rotate({turn}) scale({size * flip:.4f} {-size:.4f})">{drawing}</g>'


def box(x, y, w, h, fill, r=0.0):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"/>'


# --- Who rides along -------------------------------------------------------------------------------------

def duck(body="#ffcf1f", ink="#15351f"):
    """A courier: a fat duck in a cap, a shopping net over its wing."""
    return f'''<path d="M-0.95 -0.10 C-0.80 -0.02 -0.60 0.02 -0.40 -0.02 C-0.20 0.02 -0.02 0.10 0.02 0.28 C-0.12 0.62 0.08 0.92 0.38 0.92 C0.68 0.92 0.84 0.66 0.76 0.40 C0.70 0.20 0.66 0.10 0.68 -0.12 C0.72 -0.66 0.30 -0.86 -0.14 -0.86 C-0.64 -0.86 -0.94 -0.56 -0.95 -0.10Z" fill="{body}"/>
    <path d="M0.72 0.62 C0.90 0.66 1.12 0.62 1.26 0.50 C1.12 0.36 0.90 0.34 0.74 0.40Z" fill="#f2711c"/><circle cx="0.50" cy="0.64" r="0.065" fill="{ink}"/>
    <path d="M0.02 0.74 C0.06 1.06 0.64 1.12 0.72 0.80 L1.00 0.76 C0.98 0.68 0.90 0.68 0.72 0.70Z" fill="#e6392b"/>
    <path d="M-0.62 -0.24 C-0.40 -0.06 0.00 -0.04 0.24 -0.20 C0.20 -0.50 -0.10 -0.62 -0.36 -0.56 C-0.52 -0.50 -0.62 -0.40 -0.62 -0.24Z" fill="none" stroke="{ink}" stroke-width="0.055"/>
    <path d="M-0.20 -0.86 L-0.24 -1.04 L-0.02 -1.04 M0.24 -0.84 L0.22 -1.04 L0.46 -1.04" fill="none" stroke="#f2711c" stroke-width="0.08" stroke-linecap="round"/>'''


def whiskers(ink="#ffc61a"):
    """A hard hat and a moustache. Nobody is between them, and everybody knows him."""
    return f'''<path d="M-0.74 0.12 C-0.74 0.84 -0.36 1.00 0 1.00 C0.36 1.00 0.74 0.84 0.74 0.12Z" fill="{ink}"/><path d="M-0.98 0.14 C-0.60 0.02 0.60 0.02 0.98 0.14 L0.98 0.00 C0.60 -0.14 -0.60 -0.14 -0.98 0.00Z" fill="{ink}"/>
    <path d="M-0.14 0.98 L-0.10 0.20 M0.14 0.98 L0.10 0.20" stroke="#14264f" stroke-width="0.06"/>
    <path d="M0 -0.42 C-0.16 -0.26 -0.44 -0.28 -0.58 -0.50 C-0.68 -0.66 -0.84 -0.66 -0.96 -0.56 C-0.86 -0.92 -0.30 -1.02 0 -0.66 C0.30 -1.02 0.86 -0.92 0.96 -0.56 C0.84 -0.66 0.68 -0.66 0.58 -0.50 C0.44 -0.28 0.16 -0.26 0 -0.42Z" fill="white"/>'''


def piano(ink="white"):
    """An upright piano that leaves on two legs which are not its own."""
    keys = "".join(f'<path d="M{-0.56 + i * 0.16:.2f} -0.02 v-0.15" stroke="{ink}" stroke-width="0.03"/>' for i in range(8))
    return f'''<path d="M-0.72 0.86 L0.72 0.86 L0.72 0.10 L0.86 0.02 L0.86 -0.18 L0.72 -0.24 L0.72 -0.46 L-0.72 -0.46 L-0.72 -0.24 L-0.86 -0.18 L-0.86 0.02 L-0.72 0.10Z" fill="none" stroke="{ink}" stroke-width="0.09" stroke-linejoin="round"/>{keys}
    <path d="M-0.34 -0.48 L-0.52 -0.74 L-0.42 -0.98 L-0.64 -0.98 M0.30 -0.48 L0.50 -0.70 L0.64 -0.96 L0.40 -1.00" fill="none" stroke="{ink}" stroke-width="0.12" stroke-linecap="round" stroke-linejoin="round"/>'''


def window(ink="white"):
    """A window, and what comes through it."""
    return f'''<path d="M-0.80 -0.84 L-0.80 0.90 L0.40 0.90 L0.40 -0.84Z M-0.20 -0.84 L-0.20 0.90 M-0.80 0.24 L0.40 0.24" fill="none" stroke="{ink}" stroke-width="0.12" stroke-linejoin="round"/>
    <path d="M-0.05 0.55 C0.45 0.75 0.80 0.35 1.05 0.60 C1.20 0.80 0.95 0.98 0.85 0.78 M-0.05 0.00 C0.45 0.18 0.90 -0.22 1.30 0.06 M-0.05 -0.50 C0.40 -0.30 0.72 -0.66 1.00 -0.44 C1.16 -0.28 0.98 -0.10 0.86 -0.24" fill="none" stroke="#bfe6ff" stroke-width="0.09" stroke-linecap="round"/>'''


def dumpling(dough="#fff3dc", ink="#8f1d22"):
    edge = "".join(f'<circle cx="{0.86 * math.cos(a):.3f}" cy="{0.10 + 0.72 * math.sin(a):.3f}" r="0.15" fill="{dough}"/>' for a in [math.pi * i / 9 for i in range(10)])
    return f'''{edge}<path d="M-0.94 0.10 C-0.94 1.00 0.94 1.00 0.94 0.10 C0.80 -0.52 -0.80 -0.52 -0.94 0.10Z" fill="{dough}"/><path d="M-0.66 0.14 C-0.62 0.66 0.62 0.66 0.66 0.14" fill="none" stroke="{ink}" stroke-width="0.04" stroke-dasharray="0.09 0.07"/>
    <circle cx="-0.24" cy="0.12" r="0.06" fill="{ink}"/><circle cx="0.24" cy="0.12" r="0.06" fill="{ink}"/><path d="M-0.14 -0.04 Q0 -0.18 0.14 -0.04" fill="none" stroke="{ink}" stroke-width="0.05" stroke-linecap="round"/>'''


def tree(ink="#bfe8c4"):
    return f'<path d="M0 1.00 L0.36 0.48 L0.20 0.48 L0.56 0.00 L0.34 0.00 L0.76 -0.58 L0.12 -0.58 L0.12 -0.90 L-0.12 -0.90 L-0.12 -0.58 L-0.76 -0.58 L-0.34 0.00 L-0.56 0.00 L-0.20 0.48 L-0.36 0.48Z" fill="{ink}"/>'


def loaf(crust="#c9782b"):
    cuts = "".join(f'<path d="M{x} -0.16 L{x + 0.26} 0.30" stroke="#ffe3ae" stroke-width="0.11" stroke-linecap="round"/>' for x in (-0.66, -0.30, 0.06, 0.42))
    return f'<path d="M-1.15 0.00 C-1.15 0.48 -0.70 0.50 0 0.50 C0.70 0.50 1.15 0.48 1.15 0.00 C1.15 -0.42 0.70 -0.40 0 -0.40 C-0.70 -0.40 -1.15 -0.42 -1.15 0.00Z" fill="{crust}"/>{cuts}' + "".join(f'<path d="M{x} 0.68 c-0.12 0.12 0.12 0.20 0 0.34" fill="none" stroke="#c9782b" stroke-width="0.07" stroke-linecap="round"/>' for x in (-0.4, 0.0, 0.4))


def crocodile(skin="#0d7a45", belly="#d9f032"):
    """What Moscow calls its green tow trucks. It holds a small car as if it were an egg."""
    teeth = "".join(f'<path d="M{x:.2f} 0.06 l0.05 -0.12 l0.05 0.12Z" fill="white"/>' for x in [0.28 + i * 0.13 for i in range(6)])
    under = "".join(f'<path d="M{x:.2f} -0.24 l0.05 0.12 l0.05 -0.12Z" fill="white"/>' for x in [0.34 + i * 0.13 for i in range(5)])
    back = "".join(f'<path d="M{-1.10 + i * 0.16:.2f} {0.10 + 0.012 * i:.2f} l0.08 0.15 l0.08 -0.15Z" fill="{skin}"/>' for i in range(7))
    return f'''{back}<path d="M-1.75 -0.34 C-1.40 0.00 -1.20 0.16 -0.60 0.16 C-0.30 0.18 -0.10 0.20 0.02 0.34 C0.14 0.42 0.26 0.36 0.28 0.22 C0.60 0.20 0.90 0.24 1.02 0.24 C1.16 0.22 1.16 0.06 1.04 0.05 L0.10 0.05 L0.12 -0.22 L1.00 -0.24 C1.08 -0.30 1.02 -0.40 0.90 -0.40 L-0.90 -0.44 C-1.30 -0.44 -1.50 -0.42 -1.75 -0.34Z" fill="{skin}"/>
    <path d="M-0.90 -0.44 L0.60 -0.40 L0.30 -0.32 L-0.70 -0.34Z" fill="{belly}"/><circle cx="0.12" cy="0.27" r="0.05" fill="white"/><circle cx="0.13" cy="0.27" r="0.024" fill="#111"/>{teeth}{under}
    <path d="M-0.70 -0.42 L-0.72 -0.60 L-0.52 -0.60 M-0.02 -0.42 L0.00 -0.60 L0.20 -0.60" fill="none" stroke="{skin}" stroke-width="0.11" stroke-linecap="round"/>'''


DOORS = (0.55, 1.55)  # the middle of each back door in the picture of a back. Rods and hinges leave 0.84 m of each free


# --- The firms -------------------------------------------------------------------------------------------
# Each: the colour of the body (also of the roof and the front, which have no picture), what is on its side and what on its back.

def duckery():
    leaf, yolk, ink = "#2fa84f", "#ffcf1f", "#15351f"
    side = [f'<path d="M0 {TALL} L0 1.18 C0.9 1.02 1.7 1.42 {SIDE} 1.12 L{SIDE} {TALL}Z" fill="{yolk}"/>', at(0.56, 0.68, 0.43, duck()),
        text(1.14, 0.78, 0.32, "УТКОВОЗ", "white", wide=0.85), text(1.16, 1.02, 0.115, "Кря — и ужин дома", yolk, weight=700), text(0.16, 1.47, 0.10, "молоко · хлеб · яйца · всё, что плохо плавает", ink, weight=700, font=THIN)]
    left, right = DOORS
    back = [f'<path d="M0 {TALL} L0 1.22 C0.6 1.06 1.3 1.40 {BACK} 1.18 L{BACK} {TALL}Z" fill="{yolk}"/>', text(left, 0.46, 0.20, "НЕ", "white", anchor="middle"), text(left, 0.70, 0.135, "КРЯКАЙ!", "white", anchor="middle", wide=0.82), text(left, 0.96, 0.100, "Везём яйца", yolk, anchor="middle", wide=0.90), at(right - 0.03, 0.72, 0.35, duck())]
    return leaf, side, back


def puncher():
    navy, sun = "#14264f", "#ffc61a"
    side = [box(0, 1.18, SIDE, 0.10, sun), at(0.50, 0.66, 0.38, whiskers()), text(1.00, 0.78, 0.29, "ПЕРФОРАТЫЧ", "white", wide=0.68), text(1.04, 1.03, 0.10, "стройматериалы с характером", sun, weight=700, wide=0.86),
        text(SIDE / 2, 1.47, 0.105, "Сделаем к майским. К каким — увидим.", "white", weight=700, anchor="middle", wide=0.92)]
    back = [box(0, 1.18, BACK, 0.10, sun), at(BACK / 2, 0.50, 0.33, whiskers()), text(BACK / 2, 1.06, 0.13, "Гвоздь держит,", "white", anchor="middle", wide=0.95), text(BACK / 2, 1.47, 0.12, "Перфоратыч везёт", sun, anchor="middle", wide=0.88)]
    return navy, side, back


def movers():
    red = "#c2271f"
    side = [at(0.46, 0.70, 0.36, piano()), text(0.94, 0.76, 0.255, "ПИАНИНО УШЛО", "white", wide=0.67), text(0.96, 1.02, 0.12, "переезды без слёз*", "#ffe08a", weight=700), text(0.96, 1.40, 0.075, "* соседи плачут, но от радости", "white", weight=600)]
    back = [text(BACK / 2, 0.42, 0.155, "ОСТОРОЖНО!", "#ffe08a", anchor="middle"), text(BACK / 2, 0.74, 0.145, "Внутри", "white", anchor="middle"), text(BACK / 2, 0.98, 0.145, "бабушкин сервиз", "white", anchor="middle", wide=0.92), text(BACK / 2, 1.38, 0.085, "и сама бабушка", "#ffe08a", weight=600, anchor="middle")]
    return red, side, back


def draught():
    sky = "#2b7fb8"
    side = [at(0.52, 0.72, 0.38, window()), text(1.14, 0.80, 0.30, "СКВОЗНЯК", "white", wide=0.78), text(1.16, 1.03, 0.115, "окна и балконы", "#d8f1ff", weight=700), text(SIDE / 2, 1.43, 0.11, "Дует? Значит, ещё не наши!", "white", weight=700, anchor="middle")]
    left, right = DOORS
    back = [text(left, 0.50, 0.20, "НЕ", "white", anchor="middle"), text(left, 0.76, 0.125, "СТУЧАТЬ:", "white", anchor="middle", wide=0.84), text(left, 1.04, 0.150, "СТЕКЛО", "#ffe45c", anchor="middle", wide=0.86), at(right - 0.06, 0.66, 0.34, window()), text(right, 1.20, 0.085, "Было", "#d8f1ff", weight=700, anchor="middle"), text(right, 1.34, 0.085, "двенадцать окон", "#d8f1ff", weight=700, anchor="middle", wide=0.74)]
    return sky, side, back


def dumplings():
    beet, cream = "#8f1d22", "#fff3dc"
    side = [at(0.56, 0.72, 0.42, dumpling()), text(1.14, 0.62, 0.235, "ДЯДЯ ПЕЛЬМЕНЬ", cream, SERIF, 900, wide=0.63), text(1.16, 0.90, 0.12, "ручная лепка", "#ffc65a", SERIF, 700), text(SIDE / 2, 1.42, 0.115, "Сметана едет следующей машиной", cream, SERIF, 700, "middle", wide=0.92)]
    left, right = DOORS
    back = [text(left, 0.52, 0.115, "Внутри", cream, SERIF, 900, "middle"), text(left, 0.84, 0.215, "−18°", cream, SERIF, 900, "middle"), text(left, 1.10, 0.095, "Снаружи", "#ffc65a", SERIF, 700, "middle"), text(left, 1.27, 0.095, "как повезёт", "#ffc65a", SERIF, 700, "middle", wide=0.92), at(right, 0.74, 0.39, dumpling())]
    return beet, side, back


def trees():
    wood, frost = "#12452e", "#bfe8c4"
    side = [*(at(0.36 + i * 0.26, 0.78 - 0.10 * (i == 1), 0.36 + 0.10 * (i == 1), tree("white" if i == 1 else frost)) for i in (0, 2, 1)), text(1.28, 0.74, 0.245, "ЁЛКИ НА ДОМ", "white", SERIF, 900, wide=0.69), text(1.30, 1.00, 0.11, "сами растут, сами едут", frost, SERIF, 700, wide=0.95),
        text(SIDE / 2, 1.42, 0.115, "Вынос к 8 Марта — бесплатно", "#ffd35c", SERIF, 700, "middle")]
    back = [at(BACK / 2, 0.56, 0.44, tree("white")), text(BACK / 2, 1.22, 0.135, "Иголки —", "white", SERIF, 900, "middle"), text(BACK / 2, 1.42, 0.115, "это к счастью", "#ffd35c", SERIF, 700, "middle")]
    return wood, side, back


def baker():
    flour, crust, ink = "#f4e3c1", "#c9782b", "#5a2c0f"
    side = [at(0.60, 0.74, 0.42, loaf()), text(1.22, 0.72, 0.235, "СУХАРЬ МЕДОВИЧ", ink, SERIF, 900, wide=0.57), text(1.24, 0.98, 0.12, "хлеб ещё тёплый", crust, SERIF, 700), box(0, 1.20, SIDE, 0.05, crust), text(SIDE / 2, 1.45, 0.10, "Горбушку не обещаем: водитель тоже человек", ink, SERIF, 700, "middle", wide=0.86)]
    left, right = DOORS
    back = [text(left, 0.48, 0.125, "Тише", ink, SERIF, 900, "middle"), text(left, 0.69, 0.125, "едешь —", ink, SERIF, 900, "middle", wide=0.95), text(left, 0.92, 0.115, "корка", crust, SERIF, 900, "middle"), text(left, 1.10, 0.115, "целее", crust, SERIF, 900, "middle"), at(right, 0.74, 0.34, loaf()), box(0, 1.20, BACK, 0.05, crust)]
    return flour, side, back


def plain():
    """A faded tent without any firm."""
    return "#5b7184", [], []


# --- A finger in the dirt --------------------------------------------------------------------------------
# On hard bodies without a firm. In the picture is only where the finger went: the game leaves out the grime there, so the paint shines through.

def finger(x, y, high, words, turn=0, wide=1.0):
    """Somebody in gloves: thick, round strokes."""
    return text(x, y, high, words, "white", SANS, 400, "middle", f'stroke="white" stroke-width="{high * 110:.0f}" stroke-linejoin="round" stroke-linecap="round" font-style="italic"', turn, wide)


def face(x, y, size):
    return at(x, y, size, '<path d="M-0.9 0 A0.9 0.9 0 1 0 0.9 0 A0.9 0.9 0 1 0 -0.9 0 M-0.34 0.36 v-0.16 M0.34 0.36 v-0.16 M-0.48 -0.22 Q0 -0.70 0.48 -0.22" fill="none" stroke="white" stroke-width="0.15" stroke-linecap="round"/>')


def wash_me():
    left, right = DOORS
    return "#dcdcd6", [finger(2.30, 1.14, 0.12, "тут был Вася", -4)], [finger(left, 0.66, 0.145, "Помой", -6), finger(left + 0.02, 0.90, 0.145, "меня!", -5), finger(right, 1.02, 0.105, "сам", 4), finger(right, 1.20, 0.105, "помойся", 3, 0.95)]


def was_white():
    left, right = DOORS
    return "#dcdcd6", [finger(0.80, 1.20, 0.11, "помой меня!", 3)], [finger(left, 0.84, 0.12, "тут был", -5), finger(left, 1.04, 0.14, "Вася", -3), face(right, 0.84, 0.22)]


BY_HAND = ("wash_me", "was_white")  # those whose picture is a finger's, not a printer's


FIRMS = {"utkovoz": duckery, "perforatych": puncher, "movers": movers, "skvoznyak": draught, "pelmen": dumplings, "elki": trees, "suhar": baker, "plain": plain, "wash_me": wash_me, "was_white": was_white}


# --- The tow truck ---------------------------------------------------------------------------------------
GREEN, LEMON = "#0d8a4c", "#d9f032"
SKIRT, DOOR, HEAD, BOARD = (4.80, 0.25), (1.00, 0.72), (2.00, 0.25), (2.00, 0.25)  # along the bed, the cab's door, the screen behind the cab, the back of the bed


def teeth(x0, x1, y, size, fill, down=True):
    many = round((x1 - x0) / size)
    w = (x1 - x0) / many
    return f'<path d="M{x0} {y} ' + " ".join(f"l{w / 2:.4f} {size * (0.9 if down else -0.9):.4f} l{w / 2:.4f} {-size * (0.9 if down else -0.9):.4f}" for _ in range(many)) + f'Z" fill="{fill}"/>'


def tow():
    w, h = SKIRT
    skirt = [box(0, 0, w, h, GREEN), teeth(0, w, 0, 0.10, "white"), text(0.14, h - 0.04, 0.085, "ЦЕНТР АККУРАТНОГО ПЕРЕМЕЩЕНИЯ", "white", wide=0.95), text(w - 0.14, h - 0.04, 0.085, "«Цап» — наш. «Царап» — не наш.", LEMON, anchor="end", wide=0.95)]
    w, h = DOOR
    door = [at(0.56, 0.19, 0.27, crocodile()), text(w / 2, 0.58, 0.18, "ЦАП", GREEN, anchor="middle"), text(w / 2, 0.69, 0.05, "пристёгнут — значит, наш", GREEN, weight=700, anchor="middle", wide=0.95)]
    w, h = HEAD
    head = [box(0, 0, w, h, GREEN), text(w / 2, 0.19, 0.13, "ЦАП", LEMON, anchor="middle")]
    w, h = BOARD
    board = [box(0, 0, w, h, LEMON), text(w / 2, 0.165, 0.088, "ЕДУ МЕДЛЕННО, УВОЖУ БЫСТРО", "#0b3d24", anchor="middle", wide=0.9)]
    return skirt, door, head, board


# --- Small cars ------------------------------------------------------------------------------------------
PARCEL, HATCH, FRUIT, STONES = (1.40, 0.96), (1.60, 0.96), (1.00, 0.46), (1.30, 0.13)  # side and back of the каблучок's box, and the front doors and the tailgate of the taxi
INK, RED = "#1b1b1d", "#d8322a"


def net(ink=INK, thing=RED):
    """A string bag, and in it a parcel. Perhaps yours."""
    cords = "".join(f'<path d="M{-0.62 + i * 0.31:.2f} 0.16 Q{-0.80 + i * 0.40:.2f} -0.40 {-0.30 + i * 0.15:.2f} -0.90" fill="none" stroke="{ink}" stroke-width="0.055"/>' for i in range(5))
    across = "".join(f'<path d="M{-w} {y} Q0 {y - 0.12} {w} {y}" fill="none" stroke="{ink}" stroke-width="0.055"/>' for w, y in ((0.70, -0.12), (0.66, -0.42), (0.50, -0.70)))
    return (f'<path d="M-0.44 0.34 L0.40 0.44 L0.48 -0.52 L-0.36 -0.62Z" fill="{thing}"/><path d="M-0.02 0.39 L0.06 -0.57" stroke="#ffe08a" stroke-width="0.10"/>{cords}{across}'
        f'<path d="M-0.64 0.16 C-0.60 1.10 -0.10 1.10 -0.06 0.20 M0.06 0.20 C0.10 1.10 0.60 1.10 0.64 0.16" fill="none" stroke="{ink}" stroke-width="0.09"/>')


def cherries(red="#c8102e", leaf="#1f8a3b", stalk="#3b2a1a"):
    fruit = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{red}"/><circle cx="{x - 0.15}" cy="{y + 0.15}" r="0.08" fill="white"/>' for x, y, r in ((-0.46, -0.48, 0.44), (0.48, -0.56, 0.42)))
    return (f'<path d="M-0.42 -0.20 C-0.30 0.30 0.00 0.66 0.34 0.90 M0.46 -0.30 C0.48 0.20 0.44 0.60 0.34 0.90" fill="none" stroke="{stalk}" stroke-width="0.09" stroke-linecap="round"/>'
        f'<path d="M0.34 0.88 C-0.10 1.10 -0.50 0.96 -0.66 0.62 C-0.24 0.46 0.14 0.56 0.34 0.88Z" fill="{leaf}"/>{fruit}')


def heel(ink=RED):
    """A каблучок is also the small heel of a shoe."""
    return f'<path d="M-0.98 0.62 C-0.80 0.86 -0.62 0.80 -0.52 0.62 C-0.20 0.06 0.40 -0.30 0.92 -0.44 C1.10 -0.52 1.06 -0.76 0.86 -0.76 L0.22 -0.76 C-0.10 -0.66 -0.40 -0.40 -0.62 -0.10 C-0.74 -0.30 -0.76 -0.56 -0.76 -0.80 L-0.94 -0.80 C-0.92 -0.30 -1.06 0.20 -0.98 0.62Z" fill="{ink}"/>'


def small():
    w, h = PARCEL
    side = [at(0.26, 0.44, 0.23, net()), text(0.50, 0.40, 0.17, "ГДЕ-ТО", INK, wide=0.95), text(0.50, 0.61, 0.13, "МАРКЕТ", RED, wide=0.95), text(w / 2, 0.86, 0.078, "Найдётся. Когда-нибудь.", INK, weight=700, anchor="middle", wide=0.92)]
    w, h = HATCH
    left, right = 0.25 * w, 0.75 * w + 0.02  # one half for each door
    back = [at(left, 0.28, 0.21, net()), text(left, 0.66, 0.085, "ВАШ ЗАКАЗ", INK, anchor="middle", wide=0.88), text(left, 0.81, 0.085, "ПОЧТИ ТУТ", INK, anchor="middle", wide=0.88), at(right, 0.28, 0.22, heel()),
        text(right, 0.66, 0.080, "Каблучок,", RED, weight=700, anchor="middle", wide=0.95), text(right, 0.81, 0.080, "не наступи", RED, weight=700, anchor="middle", wide=0.95)]
    w, h = FRUIT
    door = [at(0.17, 0.25, 0.17, cherries()), text(0.36, 0.17, 0.098, "ЧЕРЕШНЯ", INK, wide=0.95), text(0.36, 0.30, 0.094, "такси без", INK, weight=700, wide=0.88), text(0.36, 0.41, 0.094, "косточек", INK, weight=700, wide=0.88)]
    gate = [text(STONES[0] / 2, 0.095, 0.092, "такси без косточек", INK, weight=700, anchor="middle", wide=0.90)]
    return side, back, door, gate


# --- The road patrol -------------------------------------------------------------------------------------
FLANK, GATE = (1.86, 0.46), (1.40, 0.30)  # along both doors of the pickup, and its tailgate


def patrol():
    w, h = FLANK
    flank = [teeth(0, w, 0, 0.09, LEMON), at(0.42, 0.25, 0.22, crocodile(LEMON, "white")), text(0.86, 0.30, 0.140, "ЦАП", "white"), text(1.34, 0.30, 0.082, "патруль", LEMON, weight=700, wide=0.86), text(0.865, 0.415, 0.058, "Прикроем хвостом", "white", weight=700)]
    w, h = GATE
    gate = [box(0, 0, w, h, LEMON, 0.03), text(w / 2, 0.135, 0.085, "ОБЪЕЗЖАЙ,", "#0b3d24", anchor="middle"), text(w / 2, 0.255, 0.085, "НЕ ГЛАЗЕЙ", "#0b3d24", anchor="middle")]
    return flank, gate


def clip(x, y, w, h, drawn):
    return f'<svg x="{x}" y="{y}" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{"".join(drawn)}</svg>'


def save(file, wide, tall, drawn, fine=FINE):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {wide} {tall}" width="{wide * fine:.0f}" height="{tall * fine:.0f}">{"".join(drawn)}</svg>'
    subprocess.run(["rsvg-convert", "-o", file], input=svg.encode(), check=True)


WIDE, HIGH = SIDE + BACK, TALL * len(FIRMS) + 2.0  # of the atlas, metres


def places():
    """Where each picture of the atlas lies: name -> x, y, width, height in metres. For the firms the back is beside the side."""
    row = TALL * len(FIRMS)
    return {"skirt": (0, row, *SKIRT), "door": (0, row + 0.26, *DOOR), "head": (1.05, row + 0.26, *HEAD), "board": (1.05, row + 0.53, *BOARD), "parcel": (0, row + 1.02, *PARCEL), "hatch": (1.45, row + 1.02, *HATCH), "fruit": (3.10, row + 1.02, *FRUIT), "stones": (3.10, row + 1.85, *STONES), "flank": (3.15, row + 0.30, *FLANK), "gate": (3.10, row + 1.52, *GATE)}


def linear(colour):
    """#rrggbb as the game's shader counts it."""
    parts = [int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [round(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4, 4) for c in parts]


def list_for_game():
    """What the game must know about the picture: in which row each firm is, and the colour under its print."""
    return {"rows": {name: i for i, name in enumerate(FIRMS)}, "ground": [linear(firm()[0]) for firm in FIRMS.values()], "by_hand": [list(FIRMS).index(one) for one in BY_HAND], "row": round(TALL / HIGH, 6), "side": round(SIDE / WIDE, 6), "strips": round(TALL * len(FIRMS) / HIGH, 6)}


def atlas(file, fine=FINE, ground=True):
    """Without `ground` what is not printed is clear, and the body's own colour shows there: so the game wants it."""
    out = []
    for i, firm in enumerate(FIRMS.values()):
        colour, side, back = firm()
        under = lambda w: [box(0, 0, w, TALL, colour)] if ground else []
        out += [clip(0, i * TALL, SIDE, TALL, [*under(SIDE), *side]), clip(SIDE, i * TALL, BACK, TALL, [*under(BACK), *back])]
    for (x, y, w, h), drawn in zip(places().values(), (*tow(), *small(), *patrol())):
        out.append(clip(x, y, w, h, drawn))
    save(file, WIDE, HIGH, out, fine)


if __name__ == "__main__":
    if sys.argv[1] == "atlas":
        atlas(sys.argv[2], ground=False)
    else:
        os.makedirs(sys.argv[1], exist_ok=True)
        atlas(os.path.join(sys.argv[1], "all.png"), 200)
