"""Throwing star for Smithy Dungeon 2: 16x16, 2 frames (straight +, turned x) = spin."""
import sys
from PIL import Image

OUT = sys.argv[1]
S = 16
OUTLINE = (34, 36, 44, 255)
DARK = (92, 100, 114, 255)
MID = (150, 160, 174, 255)
LIGHT = (214, 222, 232, 255)
SHINE = (250, 252, 255, 255)
WRAP = (128, 44, 40, 255)   # red cloth in the middle
HOLE = (0, 0, 0, 0)

# Frame 0: four blades along the axes (rows of the picture, 15x15 used, centre 7,7).
F0 = [
    "...............",
    ".......L.......",
    ".......LM......",
    "......LLM......",
    "......LMM......",
    "......LMD......",
    ".LLLL.RRR.DDD..",
    "LLLMMRRORRMMDD.",
    "..MMM.RRR.DDDD.",
    "......MMD......",
    "......MMD......",
    "......MDD......",
    ".......DD......",
    ".......D.......",
    "...............",
]
# Frame 1: the same star turned by 45 degrees (blades on the diagonals).
F1 = [
    "...............",
    ".L...........M.",
    "..LL.......MM..",
    "..LLM.....MM...",
    "...LMM...MD....",
    "....MMM.MD.....",
    ".....MRRRD.....",
    "......RORR.....",
    ".....MRRRD.....",
    "....MMD.DDD....",
    "...MMD...DDD...",
    "..MDD.....DD...",
    "..DD.......DD..",
    ".D...........D.",
    "...............",
]
PAL = {"L": LIGHT, "M": MID, "D": DARK, "R": WRAP, "O": HOLE, ".": None}


def frame(rows):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            c = PAL[ch]
            if c:
                img.putpixel((x, y), c)
    # a shine pixel on the upper-left blade
    base = img.copy()
    for y in range(S):
        for x in range(S):
            if base.getpixel((x, y))[3]:
                continue
            if any(0 <= x + dx < S and 0 <= y + dy < S and base.getpixel((x + dx, y + dy))[3]
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                # the centre hole stays open
                if (x, y) != (7, 7):
                    img.putpixel((x, y), OUTLINE)
    return img


sheet = Image.new("RGBA", (S * 2, S), (0, 0, 0, 0))
sheet.paste(frame(F0), (0, 0))
sheet.paste(frame(F1), (S, 0))
sheet.save(OUT + ".png")
sheet.resize((S * 2 * 12, S * 12), Image.NEAREST).save(OUT + "_preview.png")
