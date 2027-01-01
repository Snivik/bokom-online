"""Draws what one reads in and on the city bus: the screens, the rules for passengers, and the boards with the route. All texts are ours.

    python3 tools/car/street/bus/inside.py game/car/street/bus       # needs rsvg-convert, ImageMagick and the font Noto Sans

Writes inside.png (left: three screens; right: the rules) and routes.png: a line for every route, a dot for every lamp of the board. 0 to 143 is the board in front, 144 to 191 the one at the back."""
import os
import subprocess
import sys

ROUTES = [("12", "К бабушке"), ("7", "Каток"), ("31", "Малинник"), ("т0", "Депо, тихо"), ("м8", "Край света"), ("105", "Домой, спать"), ("3", "Баня №1"), ("42", "Куда-нибудь")]
FRONT, BACK, HIGH = 144, 48, 16
SCREENS = [("Следующая:", "К бабушке", "#0b3f9a"), ("Шапку", "не забудь!", "#7a1430"), ("Держись.", "Сосед — не поручень", "#0c5a3c")]
RULES = ["Уступай место бабушке.", "Бабушка, уступай внуку.", "Мороженое — за бортом.", "Контролёр добрый,", "но память хорошая.", "Увидел гонщика? Помаши!"]


def words(x, y, size, what, fill="white", weight=600, anchor="start"):
    return f'<text x="{x}" y="{y}" font-family="Noto Sans" font-weight="{weight}" font-size="{size}" fill="{fill}" text-anchor="{anchor}">{what}</text>'


def inside(file):
    out = []
    for i, (small, big, ground) in enumerate(SCREENS):
        y = i * 287
        out.append(f'<rect x="0" y="{y}" width="1024" height="287" fill="{ground}"/>')
        out.append(words(50, y + 105, 72, small, "#bcd6ff", 500) + words(50, y + 228, 76 if len(big) > 14 else 124, big, "white", 700))
        out.append(words(980, y + 84, 54, "−17°", "#ffe08a", 600, "end"))
    out.append('<rect x="1024" y="0" width="1024" height="1024" fill="#f2f2ec"/><rect x="1024" y="0" width="1024" height="200" fill="#1667c9"/>')
    out.append(words(1536, 135, 100, "Правила", "white", 700, "middle"))
    for i, line in enumerate(RULES):
        out.append(words(1075, 318 + i * 118, 64, line, "#16324f"))
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2048 1024" width="1024" height="512">{"".join(out)}</svg>'
    subprocess.run(["rsvg-convert", "-o", file], input=svg.encode(), check=True)


def label(what, wide, size, kerning=0):
    """White on black without half tones, trimmed and set in the middle of its board."""
    return ["(", "-background", "black", "-fill", "white", "+antialias", "-font", "Noto-Sans-Bold", "-pointsize", str(size), "-kerning", str(kerning), f"label:{what}", "-trim", "+repage", "-gravity", "center", "-extent", f"{wide}x{HIGH}", ")"]


def routes(file):
    args = ["magick"]
    for number, where in ROUTES:
        args += ["(", *label(number, 36, 17), *label(where, FRONT - 36, 15), *label(number, BACK, 17), "+append", ")"]
    subprocess.run([*args, "-append", "-alpha", "off", "-colorspace", "Gray", file], check=True)


if __name__ == "__main__":
    inside(os.path.join(sys.argv[1], "inside.png"))
    routes(os.path.join(sys.argv[1], "routes.png"))
