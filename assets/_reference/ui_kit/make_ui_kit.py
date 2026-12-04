"""Builds the pixel-art UI kit of Smithy Dungeon 2 (assets/ui/kit/*.png).

Usage (from the project folder):  py assets/_reference/ui_kit/make_ui_kit.py
Then open the Godot editor once (or godot --headless --import) so the new pictures are imported.

Every picture is a 9-slice: the theme (assets/ui/theme.tres) and UiStyle (scripts/core/ui_style.gd)
cut it at MARGINS below. Style: dark walnut inside, a bevelled bronze-gold frame with a dark
outline, small gold studs in the corners. Colours: PALETTE. Change them here and run it again.
"""
import os
import random

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "ui", "kit")

PALETTE = {
    "outline": (20, 11, 8),
    "outline_in": (14, 9, 7),
    "gold_hi": (246, 216, 138),
    "gold": (214, 168, 74),
    "bronze": (160, 108, 46),
    "bronze_dark": (96, 62, 28),
    "bronze_deep": (62, 40, 20),
    "wood": (33, 23, 19),
    "wood_dark": (27, 18, 15),
    "wood_light": (40, 28, 22),
    "inset": (20, 14, 11),
    "inset_shadow": (11, 7, 6),
    "inset_rim": (52, 38, 29),
    "leather_top": (98, 62, 42),
    "leather_bottom": (62, 39, 28),
    "leather_hi": (130, 86, 58),
    "plate": (58, 22, 20),
    "plate_dark": (40, 15, 14),
}

# Name -> 9-slice margins (left, top, right, bottom); UiStyle and the theme use the same numbers.
MARGINS = {
    "panel": 12, "panel_light": 12, "inset": 5, "slot": 4, "slot_hover": 4, "slot_safe": 4,
    "button": 5, "button_hover": 5, "button_pressed": 5, "button_disabled": 5, "button_on": 5,
    "tooltip": 5, "plate": 6, "bar_back": 2, "bar_fill": 2, "grabber": 3, "grabber_hover": 3,
    "track": 2, "divider": 8,
}


def new(w, h, color=(0, 0, 0, 0)):
    return Image.new("RGBA", (w, h), color)


def px(img, x, y, c, a=255):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), tuple(c[:3]) + (a,))


def frame_ring(img, d, color_tl, color_br=None):
    """Ring at distance d from the edge; top/left in color_tl, bottom/right in color_br."""
    color_br = color_br or color_tl
    w, h = img.size
    for x in range(d, w - d):
        px(img, x, d, color_tl)
        px(img, x, h - 1 - d, color_br)
    for y in range(d, h - d):
        px(img, d, y, color_tl)
        px(img, w - 1 - d, y, color_br)


def fill(img, x0, y0, x1, y1, c, noise=0, seed=0, a=255):
    rnd = random.Random(seed)
    for y in range(y0, y1):
        for x in range(x0, x1):
            n = rnd.randint(-noise, noise) if noise else 0
            px(img, x, y, tuple(max(0, min(255, v + n)) for v in c), a)


def stud(img, cx, cy):
    """A small gold diamond with a highlight (corner ornament)."""
    p = PALETTE
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if abs(dx) + abs(dy) == 2:
                px(img, cx + dx, cy + dy, p["outline"])
            elif abs(dx) + abs(dy) < 2:
                px(img, cx + dx, cy + dy, p["gold"])
    px(img, cx, cy - 1, p["gold_hi"])
    px(img, cx - 1, cy, p["gold_hi"])
    px(img, cx + 1, cy, p["bronze"])
    px(img, cx, cy + 1, p["bronze"])


def mirror_corners(img, size):
    """Copies the top-left corner (size x size) into the other three corners, mirrored."""
    w, h = img.size
    corner = img.crop((0, 0, size, size))
    img.paste(corner.transpose(Image.FLIP_LEFT_RIGHT), (w - size, 0))
    img.paste(corner.transpose(Image.FLIP_TOP_BOTTOM), (0, h - size))
    img.paste(corner.transpose(Image.ROTATE_180), (w - size, h - size))


def panel(light=False):
    """Window: outline, bevelled bronze frame (4 px), dark outline inside, walnut with grain."""
    p = PALETTE
    size = 48
    img = new(size, size)
    wood = p["wood_light"] if light else p["wood"]
    fill(img, 5, 5, size - 5, size - 5, wood, noise=2, seed=7)
    # Faint grain: a few darker horizontal streaks.
    rnd = random.Random(3)
    for _ in range(14):
        y = rnd.randint(6, size - 7)
        x = rnd.randint(6, size - 14)
        for i in range(rnd.randint(3, 8)):
            px(img, x + i, y, p["wood_dark"])
    frame_ring(img, 0, p["outline"])
    frame_ring(img, 1, p["gold"])
    frame_ring(img, 2, p["bronze"])
    frame_ring(img, 3, p["bronze_dark"])
    frame_ring(img, 4, p["outline_in"])
    frame_ring(img, 5, p["wood_dark"])
    # Corner: a gold bracket and a stud.
    corner = 12
    for i in range(1, 10):
        px(img, i, 1, p["gold_hi"])
        px(img, 1, i, p["gold_hi"])
    for i in range(2, 9):
        px(img, i, 2, p["gold"])
        px(img, 2, i, p["gold"])
    stud(img, 6, 6)
    tl = img.crop((0, 0, corner, corner))
    # The bottom/right corners keep the same ornament (mirrored) for a symmetric frame.
    img2 = img.copy()
    img2.paste(tl, (0, 0))
    mirror_corners(img2, corner)
    return img2


def inset():
    """A recessed area: dark, shadow at the top left, a faint rim at the bottom right."""
    p = PALETTE
    img = new(16, 16)
    fill(img, 1, 1, 15, 15, p["inset"], noise=1, seed=11)
    frame_ring(img, 0, p["bronze_deep"], p["inset_rim"])
    for i in range(1, 15):
        px(img, i, 1, p["inset_shadow"])
        px(img, 1, i, p["inset_shadow"])
        px(img, i, 2, (16, 11, 9))
        px(img, 2, i, (16, 11, 9))
    return img


def slot(border, corner_dots):
    """An item slot: bronze edge, dark recess with a bevel, gold dots in the corners."""
    p = PALETTE
    img = new(12, 12)
    fill(img, 2, 2, 10, 10, (24, 17, 14))
    frame_ring(img, 0, border)
    frame_ring(img, 1, p["inset_shadow"], (44, 32, 25))
    for i in range(2, 10):
        px(img, i, 2, (17, 12, 10))
        px(img, 2, i, (17, 12, 10))
    for x, y in ((0, 0), (11, 0), (0, 11), (11, 11)):
        px(img, x, y, corner_dots)
    return img


def button(kind):
    p = PALETTE
    img = new(16, 16)
    if kind == "disabled":
        top, bottom, hi, edge_t, edge, edge_b = (70, 60, 56), (52, 45, 42), (84, 74, 68), (110, 98, 88), (88, 78, 70), (60, 52, 47)
    elif kind == "hover":
        top, bottom, hi, edge_t, edge, edge_b = (122, 80, 52), (80, 51, 36), (160, 112, 74), p["gold_hi"], p["gold"], p["bronze"]
    elif kind == "pressed":
        top, bottom, hi, edge_t, edge, edge_b = (48, 30, 22), (66, 42, 30), (40, 25, 18), p["bronze_dark"], p["bronze"], p["gold"]
    elif kind == "on":
        top, bottom, hi, edge_t, edge, edge_b = (92, 66, 30), (62, 42, 20), (140, 104, 50), p["gold_hi"], p["gold_hi"], p["gold"]
    else:
        top, bottom, hi, edge_t, edge, edge_b = p["leather_top"], p["leather_bottom"], p["leather_hi"], p["gold"], p["bronze"], p["bronze_dark"]
    for y in range(2, 14):
        t = (y - 2) / 11.0
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(2, 14):
            px(img, x, y, c)
    for x in range(2, 14):
        px(img, x, 2, hi)
    frame_ring(img, 0, p["outline"])
    for x in range(1, 15):
        px(img, x, 1, edge_t)
        px(img, x, 14, edge_b)
    for y in range(2, 14):
        px(img, 1, y, edge)
        px(img, 14, y, edge)
    # Rounded: the outer corners are see-through.
    for x, y in ((0, 0), (15, 0), (0, 15), (15, 15)):
        px(img, x, y, (0, 0, 0), 0)
    for x, y in ((1, 1), (14, 1), (1, 14), (14, 14)):
        px(img, x, y, p["outline"])
    return img


def tooltip():
    p = PALETTE
    img = new(16, 16)
    fill(img, 2, 2, 14, 14, (26, 18, 15), a=248)
    frame_ring(img, 0, p["outline"])
    frame_ring(img, 1, p["gold"], p["bronze"])
    for x, y in ((1, 1), (14, 1), (1, 14), (14, 14)):
        px(img, x, y, p["gold_hi"])
    return img


def plate():
    """A title plaque: dark red with a gold edge and notched ends."""
    p = PALETTE
    img = new(20, 14)
    for y in range(2, 12):
        c = p["plate"] if y < 7 else p["plate_dark"]
        for x in range(2, 18):
            px(img, x, y, c)
    frame_ring(img, 0, p["outline"])
    frame_ring(img, 1, p["gold_hi"], p["bronze"])
    for x in range(2, 18):
        px(img, x, 2, (92, 40, 34))
    # Notches at the ends (middle of the left and right edge).
    for y in (6, 7):
        px(img, 0, y, (0, 0, 0), 0)
        px(img, 1, y, p["outline"])
        px(img, 2, y, p["gold"])
        px(img, 19, y, (0, 0, 0), 0)
        px(img, 18, y, p["outline"])
        px(img, 17, y, p["gold"])
    return img


def bar(fill_bar):
    p = PALETTE
    img = new(6, 6)
    if fill_bar:
        rows = [p["gold_hi"], p["gold"], p["gold"], p["bronze"], p["bronze"], p["bronze_dark"]]
        for y, c in enumerate(rows):
            for x in range(6):
                px(img, x, y, c)
    else:
        fill(img, 0, 0, 6, 6, (12, 8, 7))
        frame_ring(img, 0, p["bronze_deep"], (50, 36, 27))
    return img


def grabber(hover):
    p = PALETTE
    img = new(8, 8)
    fill(img, 1, 1, 7, 7, p["gold"] if hover else p["bronze"])
    frame_ring(img, 0, p["outline"])
    for i in range(1, 7):
        px(img, i, 1, p["gold_hi"] if hover else p["gold"])
        px(img, i, 6, p["bronze_dark"])
    return img


def track():
    p = PALETTE
    img = new(6, 6)
    fill(img, 0, 0, 6, 6, (14, 10, 8))
    frame_ring(img, 0, p["bronze_deep"])
    return img


def divider():
    """A thin gold line with a small diamond at each end (stretches in the middle)."""
    p = PALETTE
    img = new(32, 5)
    for x in range(4, 28):
        px(img, x, 2, p["gold"])
        px(img, x, 3, p["bronze_deep"])
    for cx in (3, 28):
        for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
            px(img, cx + dx, 2 + dy, p["gold_hi"] if (dx, dy) == (0, 0) else p["gold"])
        px(img, cx - 2, 2, p["outline"])
        px(img, cx + 2, 2, p["outline"])
    return img


def icon_sort():
    """Three gold bars, longest at the bottom, and a small arrow down on the left (sort)."""
    p = PALETTE
    img = new(12, 12)
    for row, (y, length) in enumerate(((2, 4), (5, 6), (8, 8))):
        for x in range(4, 4 + length):
            px(img, x, y, p["gold_hi"] if row == 0 else p["gold"])
            px(img, x, y + 1, p["bronze_dark"])
    for y in range(1, 9):
        px(img, 1, y, p["gold"])
    for x, y in ((0, 7), (2, 7), (1, 9), (0, 8), (2, 8)):
        px(img, x, y, p["gold_hi"])
    return img


def icon_sell():
    """A gold coin with an arrow out of it to the right (sell everything)."""
    p = PALETTE
    img = new(12, 12)
    for y in range(12):
        for x in range(12):
            d = ((x - 4.5) ** 2 + (y - 6.0) ** 2) ** 0.5
            if d <= 3.6:
                px(img, x, y, p["gold"] if d < 2.6 else p["bronze"])
    for x, y in ((3, 4), (4, 4), (3, 5)):
        px(img, x, y, p["gold_hi"])
    for y in range(5, 8):
        px(img, 4, y, p["bronze_dark"])
    for x in range(8, 12):
        px(img, x, 6, p["gold_hi"])
    for x, y in ((9, 4), (10, 5), (10, 7), (9, 8)):
        px(img, x, y, p["gold_hi"])
    return img


# Shop bar icons (16 x 16): one letter = one pixel. "." = clear, the rest: MASK_COLOURS.
MASK_COLOURS = {
    "o": "outline", "G": "gold_hi", "g": "gold", "b": "bronze", "d": "bronze_dark",
    "D": "bronze_deep", "w": "wood_light", "l": "leather_hi", "L": "leather_top",
    "p": "parchment", "P": "parchment_dark", "r": "red", "R": "red_dark",
}

SHOP_ICONS = {
    # Main menu: a wooden door in a gold arch, a knob.
    "icon_menu": [
        "....oooooooo....",
        "...oGGGGGGGGo...",
        "..oGbbbbbbbbgo..",
        "..oGbLLlLLLbgo..",
        ".oGbLLLlLLLLbgo.",
        ".oGbLLLlLLLLbgo.",
        ".oGbLLLlLLLLbgo.",
        ".oGbLLLlLLLLbgo.",
        ".oGbLLLlLLGGbgo.",
        ".oGbLLLlLLGGbgo.",
        ".oGbLLLlLLLLbgo.",
        ".oGbLLLlLLLLbgo.",
        ".oGbLLLlLLLLbgo.",
        ".oGbLLLlLLLLbgo.",
        "oGGGGGGGGGGGGGGo",
        "oddddddddddddddo",
    ],
    # Dungeons: an unrolled map with a dotted way to a red cross.
    "icon_dungeons": [
        "................",
        ".oooooooooooooo.",
        "oGpppppppppppppo",
        "oGpPppppppprpRpo",
        "oGpdpppppppprRpo",
        "oGppdppppppRprpo",
        "oGpppdpppppppppo",
        "oGppppdpdpppppPo",
        "oGpppppppdppdppo",
        "oGppPppppppppppo",
        "oGpppppPpppppPpo",
        "oGppppppppPppppo",
        "oGpppppppppppppo",
        ".oooooooooooooo.",
        "................",
        "................",
    ],
    # Skills: three gold frames joined by lines, like the skill tree.
    "icon_skills": [
        "......oooo......",
        ".....oGGGGo.....",
        ".....oGddgo.....",
        ".....oGddgo.....",
        "......obbo......",
        ".......bb.......",
        "..bbbbbbbbbbbb..",
        "..bb........bb..",
        "..bb........bb..",
        ".oooo......oooo.",
        "oGGGGo....oGGGGo",
        "oGddgo....oGddgo",
        "oGddgo....oGddgo",
        ".obbo......obbo.",
        "................",
        "................",
    ],
    # Quests: a rolled-up note with a red "!".
    "icon_quests": [
        "..oooooooooooo..",
        ".oDbbbbbbbbbbDo.",
        "..oppppppppppo..",
        "..oppppRRppppo..",
        "..opppprrppppo..",
        "..opppprrppppo..",
        "..opppprrppppo..",
        "..opppprrppppo..",
        "..oppppRRppppo..",
        "..oppppppppppo..",
        "..oppppRRppppo..",
        "..opppprrppppo..",
        "..oPppppppppPo..",
        ".oDbbbbbbbbbbDo.",
        "..oooooooooooo..",
        "................",
    ],
    # Egon's hand (shows how to drag): a glove pointing up, the fingertip at (4, 0).
    "icon_hand": [
        "....oo..........",
        "...oppo.........",
        "...oppo.........",
        "...oppo.........",
        "...oppoooooo....",
        "...oppoppoppoo..",
        "...oppoppoppopo.",
        ".ooopppppppppppo",
        "oppopppppppppppo",
        "oppppppppppppppo",
        ".opppppppppppppo",
        "..oppppppppPPPo.",
        "...opppppPPPPo..",
        "....oPPPPPPPo...",
        ".....obbbbbbo...",
        ".....oooooooo...",
    ],
    # Achievements: a gold cup with handles on a dark foot.
    "icon_achievements": [
        "..oooooooooooo..",
        ".ooGGGGGGGGGgoo.",
        "oGoGGGggggggboGo",
        "ogoGGgggggggboGo",
        "ogoGGgggggggbogo",
        ".oboGgggggggbobo",
        "..ooGgggggggboo.",
        "....oGgggggbo...",
        ".....oGgggbo....",
        "......oggbo.....",
        ".......obo......",
        ".......obo......",
        ".....oogggoo....",
        "....oGGGGGGgo...",
        "....oddddddddo..",
        "....oooooooooo..",
    ],
}


def icon_from_mask(rows):
    """A 16 x 16 icon from SHOP_ICONS (one letter per pixel)."""
    colours = dict(PALETTE)
    colours.update({"parchment": (214, 190, 140), "parchment_dark": (170, 140, 96),
                    "red": (200, 50, 40), "red_dark": (130, 26, 22)})
    img = new(16, 16)
    for y, row in enumerate(rows):
        for x, letter in enumerate(row):
            if letter != ".":
                px(img, x, y, colours[MASK_COLOURS[letter]])
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    p = PALETTE
    pictures = {
        "panel": panel(),
        "panel_light": panel(light=True),
        "inset": inset(),
        "slot": slot(p["bronze_deep"], p["bronze"]),
        "slot_hover": slot(p["gold"], p["gold_hi"]),
        "slot_safe": slot((150, 112, 40), p["gold_hi"]),
        "button": button("normal"),
        "button_hover": button("hover"),
        "button_pressed": button("pressed"),
        "button_disabled": button("disabled"),
        "button_on": button("on"),
        "tooltip": tooltip(),
        "plate": plate(),
        "bar_back": bar(False),
        "bar_fill": bar(True),
        "grabber": grabber(False),
        "grabber_hover": grabber(True),
        "track": track(),
        "divider": divider(),
        "icon_sort": icon_sort(),
        "icon_sell": icon_sell(),
    }
    for name, rows in SHOP_ICONS.items():
        assert len(rows) == 16 and all(len(r) == 16 for r in rows), name
        pictures[name] = icon_from_mask(rows)
    for name, img in pictures.items():
        img.save(os.path.join(OUT, name + ".png"))
    print("%d pictures written to %s" % (len(pictures), OUT))


if __name__ == "__main__":
    main()
