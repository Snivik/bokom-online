"""Draws what is printed on the city bus: lettering, ornament, emblem, little signs. Ours from the first line to the last; see docs/cars/bus/design.md.

    python3 tools/car/street/bus/livery.py <folder> [purr|horns|wave]       # needs rsvg-convert and the font Noto Sans

    python3 tools/car/street/bus/livery.py atlas game/car/street/bus/livery.png

Writes side.png (the whole side as one sees it, 12 m by 3.4 m), front.png and back.png (2.6 m by 3.4 m), all with an empty ground: the paint is not part of it."""
import math
import os
import subprocess
import sys

TALL = 3.4
SIDE, END = 12.0, 2.6
DOT = 1000 / 3.0  # dots for a metre
FONT = "Noto Sans"
SAYS = {
    "purr": {"high": 0.37, "big": "Это мурлобус.", "small": [["Не гудит,", "а мурлычет"], ["Усы, лапы", "и аккумулятор"]], "ornament": "paws", "back": "Это мурлобус."},
    "horns": {"high": 0.315, "big": "Это не троллейбус.", "small": [["Рога", "отпали сами"], ["Не привязан,", "просто гуляет"]], "ornament": "plugs", "back": "Рогов нет."},
    "wave": {"high": 0.37, "big": "Машем всем.", "small": [["Обгоняешь?", "Улыбнись"], ["Детям —", "место у окна"]], "ornament": "mittens", "back": "Помаши нам."},
}
BIG = 0.685  # foot of the big letters: they end below the panes where the children sit


def text(x, z, high, words, weight=500, anchor="start", fill="white"):
    """`high` is the height of a capital letter, in metres."""
    return f'<text transform="translate({x:.3f} {TALL - z:.3f}) scale(0.001)" font-family="{FONT}" font-weight="{weight}" font-size="{high * 1400:.0f}" text-anchor="{anchor}" letter-spacing="{-12 * high:.1f}" fill="{fill}">{words}</text>'


def at(x, z, size, drawing, turn=0):
    """Something drawn in a square from -1 to 1, y up."""
    return f'<g transform="translate({x:.3f} {TALL - z:.3f}) rotate({turn}) scale({size:.3f} {-size:.3f})">{drawing}</g>'


def emblem(ink="white", ground="none"):
    """A drop that points down, as on a map, and in it a cat: two ears, eyes shut, whiskers, a smile."""
    return f'''<path d="M0 -1.25 C-0.28 -0.85 -0.92 -0.55 -0.92 0.12 L-0.92 0.98 L-0.45 0.72 A0.92 0.92 0 0 0 0.45 0.72 L0.92 0.98 L0.92 0.12 C0.92 -0.55 0.28 -0.85 0 -1.25Z" fill="{ink}"/>
    <g fill="none" stroke="{ground if ground != "none" else "#0b0c0d"}" stroke-width="0.11" stroke-linecap="round"><path d="M-0.56 0.16 Q-0.38 0.36 -0.20 0.16"/><path d="M0.20 0.16 Q0.38 0.36 0.56 0.16"/><path d="M0 -0.12 Q-0.16 -0.34 -0.32 -0.20"/><path d="M0 -0.12 Q0.16 -0.34 0.32 -0.20"/>
    <path d="M-0.58 -0.10 L-0.80 -0.04"/><path d="M0.58 -0.10 L0.80 -0.04"/></g>'''


def paw(ink="white"):
    toes = "".join(f'<ellipse cx="{x}" cy="{y}" rx="0.20" ry="0.28" transform="rotate({t} {x} {y})" fill="{ink}"/>' for x, y, t in ((-0.66, 0.14, 24), (-0.25, 0.56, 8), (0.25, 0.56, -8), (0.66, 0.14, -24)))
    return toes + f'<path d="M0 0.16 C0.34 0.16 0.62 -0.34 0.50 -0.58 C0.38 -0.80 0.18 -0.62 0 -0.62 C-0.18 -0.62 -0.38 -0.80 -0.50 -0.58 C-0.62 -0.34 -0.34 0.16 0 0.16Z" fill="{ink}"/>'


def mitten(ink="white"):
    return f'<path d="M-0.42 -0.52 L-0.50 0.20 C-0.52 0.72 -0.28 0.98 0.02 0.98 C0.34 0.98 0.50 0.72 0.48 0.30 C0.60 0.46 0.86 0.50 0.92 0.30 C0.98 0.08 0.62 -0.18 0.44 -0.52Z" fill="{ink}"/><path d="M-0.50 -0.64 L0.50 -0.64 L0.50 -0.92 L-0.50 -0.92Z" fill="{ink}"/>'


def sledge():
    return '<g fill="none" stroke="white" stroke-width="0.17" stroke-linecap="round"><path d="M-0.72 0.22 L0.62 0.22"/><path d="M-0.78 -0.42 L0.52 -0.42 Q0.92 -0.38 0.86 0.10"/><path d="M-0.45 0.2 L-0.45 -0.4 M0.30 0.2 L0.30 -0.4"/></g>'


def bag():
    return '<path d="M-0.56 0.14 L0.56 0.14 L0.44 -0.72 L-0.44 -0.72Z" fill="white"/><path d="M-0.30 0.10 C-0.30 0.86 0.30 0.86 0.30 0.10" fill="none" stroke="white" stroke-width="0.16"/>'


def sign(x, z, size, drawing):
    return at(x, z, size, f'<circle r="1.35" fill="#1667c9" stroke="white" stroke-width="0.12"/>{drawing}')


def ornament(kind, x0, x1, z):
    """The row along the edge of the roof. On the real ones a white line winds there; ours is a line too, but of other things."""
    out, step = [], 0.34
    many = int((x1 - x0) / step)
    if kind == "paws":  # somebody walked along here
        for i in range(many):
            out.append(at(x0 + (i + 0.5) * step, z + (0.050 if i % 2 else -0.050), 0.105, paw(), 78 + (8 if i % 2 else -8)))
    elif kind == "mittens":
        for i in range(many):
            out.append(at(x0 + (i + 0.5) * step, z, 0.105, mitten() if i % 2 else f'<g transform="scale(-1 1)">{mitten()}</g>', -22 if i % 2 else 22))
        out.append(f'<path d="M{x0} {TALL - z + 0.125} ' + " ".join(f"q{step / 2} 0.05 {step} 0" for _ in range(many)) + '" fill="none" stroke="white" stroke-width="0.018"/>')
    else:  # a cord that winds, and now and then a plug that looks for its socket
        d, x = f"M{x0} {TALL - z}", x0
        while x < x1 - 1.6:
            for _ in range(8):
                d += " c0.05 -0.15 0.10 -0.15 0.085 0 c-0.015 0.15 0.035 0.15 0.085 0"
                x += 0.17
            d += " l0.10 0"
            out.append(f'<g transform="translate({x + 0.10:.3f} {TALL - z:.3f})"><path d="M0 -0.055 L0.07 -0.085 L0.15 -0.085 L0.15 0.085 L0.07 0.085 L0 0.055Z" fill="white"/><path d="M0.15 -0.045 L0.23 -0.045 M0.15 0.045 L0.23 0.045" stroke="white" stroke-width="0.022"/><circle cx="0.39" cy="0" r="0.085" fill="none" stroke="white" stroke-width="0.022"/><circle cx="0.36" cy="-0.03" r="0.014" fill="white"/><circle cx="0.42" cy="-0.03" r="0.014" fill="white"/></g>')
            d += f" m0.37 0 l0.10 0"
            x += 0.57
        out.append(f'<path d="{d}" fill="none" stroke="white" stroke-width="0.026" stroke-linecap="round"/>')
    return "".join(out)


def side(says):
    """Both sides read from left to right, so they get the same picture: on the right one its left end is the tail, on the left one the nose."""
    out = [text(SIDE / 2, BIG, says["high"], says["big"], 500, "middle")]
    (a, b), (c, d) = says["small"]
    for x, lines in ((3.86, (a, b)), (7.02, (c, d))):
        for i, line in enumerate(lines):
            out.append(text(x, 0.465 - i * 0.125, 0.078, line, 500))
    out += [at(5.02, 0.440, 0.088, emblem(ground="#1a86d8")), text(5.15, 0.405, 0.060, "Мургортранс", 500)]
    return out + [ornament(says["ornament"], 1.0, 11.0, 2.89)]


def front(says):
    x = END / 2
    out = [at(x, 0.775, 0.115, emblem()), text(x + 0.44, 0.90, 0.062, "003003", 600, "middle")]
    for i, one in enumerate((paw(), mitten(), sledge(), bag())):
        out.append(sign(x - 0.70 + i * 0.145, 0.905, 0.044, one))
    return out


def back(says):
    x = END / 2
    return [text(x, 1.525 - 0.035, 0.155, says["back"], 500, "middle"), at(x, 1.175, 0.085, emblem(ground="#1a86d8")), text(x + 0.13, 1.145, 0.055, "Мургортранс", 500), text(x + 0.88, 1.28, 0.050, "003003", 600, "end"),
        text(x - 0.86, 1.15, 0.055, "Машем в ответ", 500)]


def save(file, wide, drawn):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {wide} {TALL}" width="{wide * DOT:.0f}" height="{TALL * DOT:.0f}">{"".join(drawn)}</svg>'
    subprocess.run(["rsvg-convert", "-o", file], input=svg.encode(), check=True)


# What the game gets: of every picture only the bands where something is printed, one below the other. The same numbers stand in city_bus.gdshader.
FINE = 256  # dots for a metre
LOW, HIGH, AHEAD, BEHIND = (0.20, 1.20), (2.74, 3.05), (0.62, 1.02), (1.04, 1.74)  # metres above the road


def atlas(file):
    rows, z = [], 0.0
    clip = lambda k, x, top, wide, band, drawn: f'<svg x="{x}" y="{top}" width="{wide}" height="{band[1] - band[0]}" viewBox="0 {TALL - band[1]} {wide} {band[1] - band[0]}">{"".join(drawn)}</svg>'
    for i, says in enumerate(SAYS.values()):
        for band in (LOW, HIGH):
            rows.append(clip(i, 0, z, SIDE, band, side(says)))
            z += band[1] - band[0]
    for i, says in enumerate(SAYS.values()):
        rows.append(clip(i, i * END, z, END, AHEAD, front(says)))
        rows.append(clip(i, i * END, z + 0.40, END, BEHIND, back(says)))
    tall = 1288 / FINE  # 5.03 m, and a multiple of four dots
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {SIDE} {tall}" width="{SIDE * FINE:.0f}" height="{tall * FINE:.0f}">{"".join(rows)}</svg>'
    subprocess.run(["rsvg-convert", "-o", file], input=svg.encode(), check=True)


def main():
    if sys.argv[1] == "atlas":
        return atlas(sys.argv[2])
    folder, which = (sys.argv[1:] + ["purr"])[:2]
    os.makedirs(folder, exist_ok=True)
    says = SAYS[which]
    save(os.path.join(folder, "side.png"), SIDE, side(says))
    save(os.path.join(folder, "front.png"), END, front(says))
    save(os.path.join(folder, "back.png"), END, back(says))


if __name__ == "__main__":
    main()
