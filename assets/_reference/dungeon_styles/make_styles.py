"""Draws the floor and wall textures of the dungeon themes (assets/sprites/rooms/dungeon/).

Usage (from the project folder):  py assets/_reference/dungeon_styles/make_styles.py
Floors are 96 x 96 pixels (4.5 m), walls 64 x 48 (4 m x 3 m); both repeat without a seam.
<name>_glow.png = what shines in the dark (lava, runes); RoomBuilder adds it if the file is there.
Fixed seeds: the same pictures every time.
"""
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "sprites", "rooms", "dungeon")


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def pal(text):
    return [rgb(c) for c in text.split()]


def noise(w, h, cells, rnd):
    """Smooth value noise 0..1 that repeats at the edges; `cells` bumps across."""
    cx, cy = cells, max(1, round(cells * h / w))
    g = [[rnd.random() for _ in range(cx)] for _ in range(cy)]
    out = [[0.0] * w for _ in range(h)]
    for y in range(h):
        fy = y / h * cy
        y0 = int(fy)
        ty = fy - y0
        ty = ty * ty * (3 - 2 * ty)
        for x in range(w):
            fx = x / w * cx
            x0 = int(fx)
            tx = fx - x0
            tx = tx * tx * (3 - 2 * tx)
            a = g[y0 % cy][x0 % cx] * (1 - tx) + g[y0 % cy][(x0 + 1) % cx] * tx
            b = g[(y0 + 1) % cy][x0 % cx] * (1 - tx) + g[(y0 + 1) % cy][(x0 + 1) % cx] * tx
            out[y][x] = a * (1 - ty) + b * ty
    return out


def layered(w, h, cells, rnd):
    a, b, c = noise(w, h, cells, rnd), noise(w, h, cells * 2, rnd), noise(w, h, cells * 5, rnd)
    return [[a[y][x] * 0.5 + b[y][x] * 0.3 + c[y][x] * 0.2 for x in range(w)] for y in range(h)]


def shade(colors, value):
    return colors[max(0, min(len(colors) - 1, int(value * len(colors))))]


def stones(w, h, count, rnd, squash=1.0):
    """Voronoi cells that repeat: per pixel (cell, distance to the border)."""
    points = []
    tries = 0
    want = math.sqrt(w * h / count) * 0.72
    while len(points) < count and tries < 6000:
        tries += 1
        p = (rnd.random() * w, rnd.random() * h)
        if all(math.hypot(min(abs(p[0] - q[0]), w - abs(p[0] - q[0])), min(abs(p[1] - q[1]), h - abs(p[1] - q[1])) * squash) > want for q in points):
            points.append(p)
    out = [[None] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            best = []
            for i, (px, py) in enumerate(points):
                dx, dy = abs(x - px), abs(y - py)
                best.append((math.hypot(min(dx, w - dx), min(dy, h - dy) * squash), i))
            best.sort()
            out[y][x] = (best[0][1], best[1][0] - best[0][0], x - points[best[0][1]][0], y - points[best[0][1]][1])
    return out, len(points)


def put(image, x, y, color):
    image.putpixel((x % image.width, y % image.height), color)


def leaves(image, rnd, count, colors):
    for _ in range(count):
        x, y, c = rnd.randrange(image.width), rnd.randrange(image.height), rnd.choice(colors)
        dark = tuple(int(v * 0.65) for v in c)
        dx = rnd.choice([-1, 1])
        put(image, x, y, c)
        put(image, x + dx, y, c)
        put(image, x + dx, y + 1, dark)
        if rnd.random() < 0.5:
            put(image, x, y - 1, c)


def twigs(image, rnd, count, color):
    for _ in range(count):
        x, y = rnd.randrange(image.width), rnd.randrange(image.height)
        dx, dy = rnd.choice([(1, 0), (1, 1), (1, -1), (0, 1)])
        light = tuple(min(255, int(v * 1.35)) for v in color)
        for i in range(rnd.randint(5, 11)):
            put(image, x + dx * i, y + (dy * i) // 2, light if i % 4 else color)
            put(image, x + dx * i, y + (dy * i) // 2 + 1, tuple(int(v * 0.6) for v in color))


def pebbles(image, rnd, count, colors):
    for _ in range(count):
        x, y = rnd.randrange(image.width), rnd.randrange(image.height)
        w = rnd.randint(2, 4)
        for i in range(w):
            put(image, x + i, y, colors[2])
            put(image, x + i, y + 1, colors[1])
            put(image, x + i, y + 2, colors[0])


def ground(name, seed, earth, patch=None, patch_at=0.6, edge=None, extra=None, size=96):
    """Soft ground: earth in shades; where a second noise is high, `patch` (moss, snow, water)."""
    rnd = random.Random(seed)
    image = Image.new("RGB", (size, size))
    a, b = layered(size, size, 5, rnd), layered(size, size, 4, rnd)
    for y in range(size):
        for x in range(size):
            grain = (rnd.random() - 0.5) * 0.22
            color = shade(earth, (a[y][x] - 0.2) / 0.6 + grain)
            if patch and b[y][x] > patch_at:
                deep = (b[y][x] - patch_at) / (0.85 - patch_at)
                color = shade(patch, deep + grain * 0.7)
                if edge and deep < 0.12:
                    color = edge
            image.putpixel((x, y), color)
    if extra:
        extra(image, rnd)
    return image


def slabs(seed, count, colors, joint, size=96, high=None, crack=None, glow=None, glow_at=0.0, fleck=None, gap=1.5):
    """Uneven stones with joints; light upper left edges. `glow`: colours of shining joints."""
    rnd = random.Random(seed)
    cells, n = stones(size, size, count, rnd)
    image, shine = Image.new("RGB", (size, size)), Image.new("RGB", (size, size))
    tone = [rnd.random() * 0.4 for _ in range(n)]
    grit, heat = layered(size, size, 8, rnd), noise(size, size, 3, rnd)
    for y in range(size):
        for x in range(size):
            i, d, dx, dy = cells[y][x]
            if d < gap:
                color = joint
                if glow and heat[y][x] > glow_at:
                    color = glow[0] if d < gap * 0.55 else glow[1]
                    shine.putpixel((x, y), color)
            else:
                v = tone[i] + grit[y][x] * 0.6 + (rnd.random() - 0.5) * 0.08
                if d < gap + 1.6:
                    v += 0.2 if dx + dy < 0 else -0.2
                color = shade(colors, v)
                if glow and heat[y][x] > glow_at and d < gap + 1.8:
                    color = tuple(int(c * 0.6 + g * 0.4) for c, g in zip(color, glow[-1]))
                    shine.putpixel((x, y), tuple(int(g * 0.3) for g in glow[-1]))
                if fleck and rnd.random() < 0.006:
                    color = fleck
                    shine.putpixel((x, y), tuple(int(c * 0.35) for c in fleck))
            image.putpixel((x, y), color)
    if crack:
        for _ in range(9):
            x, y = rnd.randrange(size), rnd.randrange(size)
            for _ in range(rnd.randint(5, 14)):
                put(image, int(x), int(y), crack)
                x += rnd.choice([1, 1, 0])
                y += rnd.choice([-1, 0, 1])
    return image, shine if glow or fleck else None


def tiles(seed, colors, joint, moss, size=96, tw=32, th=24):
    """Big cut slabs in a running bond, some cracked, moss in the joints (crypt)."""
    rnd = random.Random(seed)
    image = Image.new("RGB", (size, size))
    grit = layered(size, size, 9, rnd)
    tone = {}
    for y in range(size):
        row = y // th
        for x in range(size):
            sx = (x + (tw // 2 if row % 2 else 0)) % size
            key = (row, sx // tw)
            tone.setdefault(key, rnd.random() * 0.3)
            ix, iy = sx % tw, y % th
            if ix == 0 or iy == 0:
                color = moss if grit[y][x] > 0.6 else joint
            else:
                v = tone[key] + grit[y][x] * 0.55 + (rnd.random() - 0.5) * 0.06
                if ix == 1 or iy == 1:
                    v += 0.18
                if ix == tw - 1 or iy == th - 1:
                    v -= 0.2
                color = shade(colors, v)
            image.putpixel((x, y), color)
    for _ in range(5):
        x, y = rnd.randrange(size), rnd.randrange(size)
        for _ in range(rnd.randint(8, 18)):
            put(image, x, y, joint)
            put(image, x + 1, y + 1, colors[-1])
            x += rnd.choice([0, 1, 1])
            y += rnd.choice([0, 1])
    return image


# --- walls (64 x 48) ------------------------------------------------------------------------

def trunks(seed, bark, gap, top=None, vines=None, w=64, h=48, band=None):
    """A wall of tree trunks side by side; `top` = moss or snow on them, `vines` hang down."""
    rnd = random.Random(seed)
    image = Image.new("RGB", (w, h))
    widths = []
    while sum(widths) < w - 7:
        widths.append(rnd.choice([8, 9, 10, 11]))
    widths[-1] += w - sum(widths)
    x0 = 0
    for tw in widths:
        phase, tone = rnd.random() * 9, rnd.random() * 0.12
        knots = [(rnd.randrange(3, max(4, tw - 2)), rnd.randrange(8, h - 5)) for _ in range(rnd.randint(0, 2))]
        for y in range(h):
            for i in range(tw):
                round_ = 1 - abs((i + 0.5) / tw * 2 - 0.8)
                v = 0.12 + tone + round_ * 0.62
                line = math.sin(y * 0.35 + phase + i * 1.9) + math.sin(i * 2.7 + y * 0.09 + phase)
                v -= 0.2 if line > 1.1 else 0
                v += (rnd.random() - 0.5) * 0.1
                color = gap if i == tw - 1 else shade(bark, v)
                for kx, ky in knots:
                    d = math.hypot(i - kx, (y - ky) * 0.8)
                    if d < 1.2:
                        color = gap
                    elif d < 2.3:
                        color = bark[-1]
                if band and h - 14 <= y <= h - 12 or band and 12 <= y <= 14:
                    color = band[1] if (i + y) % 3 else band[0]
                image.putpixel((x0 + i, y), color)
        x0 += tw
    if top:
        for x in range(w):
            deep = int(3 + 2.5 * math.sin(x / w * math.tau * 3 + seed) + 1.5 * math.sin(x / w * math.tau * 7) + rnd.random() * 2)
            for y in range(max(1, deep)):
                image.putpixel((x, y), top[0] if y < deep - 2 else top[1])
    if vines:
        for _ in range(9):
            x, y = rnd.randrange(w), 0
            for i in range(rnd.randint(10, 30)):
                put(image, x, y + i, vines[1] if i % 3 else vines[0])
                if i % 4 == 1:
                    put(image, x + rnd.choice([-1, 1]), y + i, vines[2])
                if rnd.random() < 0.18:
                    x += rnd.choice([-1, 1])
    return image


def rock_wall(seed, colors, joint, count=22, glow=None, glow_at=0.5, beam=None, snow=None, squash=1.5, w=64, h=48, fleck=None):
    rnd = random.Random(seed)
    cells, n = stones(w, h, count, rnd, squash)
    image, shine = Image.new("RGB", (w, h)), Image.new("RGB", (w, h))
    tone = [rnd.random() * 0.4 for _ in range(n)]
    grit, heat = layered(w, h, 7, rnd), noise(w, h, 3, rnd)
    for y in range(h):
        for x in range(w):
            i, d, dx, dy = cells[y][x]
            if d < 1.3:
                color = joint
                if glow and heat[y][x] > glow_at:
                    color = glow[0] if d < 0.8 else glow[1]
                    shine.putpixel((x, y), color)
            else:
                v = tone[i] + grit[y][x] * 0.55 + (0.2 if d < 3 and dy < 0 else 0) - (0.2 if d < 3 and dy > 1 else 0)
                color = shade(colors, v)
                if snow and dy < -1 and d < 3.4:
                    color = snow[0] if d < 2.6 else snow[1]
                if fleck and rnd.random() < 0.012:
                    color = fleck
            image.putpixel((x, y), color)
    if beam:
        for y in range(h):
            for i in range(8):
                x = 28 + i
                c = beam[0] if i in (0, 7) else beam[1 + (1 if (i * 7 + y // 5) % 4 == 0 else 0)]
                image.putpixel((x, y), c)
                shine.putpixel((x, y), (0, 0, 0))
        for x in range(w):
            for i in range(6):
                c = beam[0] if i in (0, 5) else beam[1 + (1 if (x // 6 + i * 3) % 4 == 0 else 0)]
                image.putpixel((x, 3 + i), c)
                shine.putpixel((x, 3 + i), (0, 0, 0))
        for x, y in ((30, 5), (33, 5), (30, 7), (33, 7)):
            image.putpixel((x, y), (150, 145, 135))
    return image, shine if glow else None


def crypt_wall(seed, colors, joint, bone, w=64, h=48):
    """Cut blocks; in the middle a dark niche with a skull."""
    rnd = random.Random(seed)
    image = Image.new("RGB", (w, h))
    grit = layered(w, h, 8, rnd)
    tone = {}
    for y in range(h):
        row = y // 8
        for x in range(w):
            sx = (x + (8 if row % 2 else 0)) % w
            key = (row, sx // 16)
            tone.setdefault(key, rnd.random() * 0.35)
            ix, iy = sx % 16, y % 8
            v = tone[key] + grit[y][x] * 0.5 + (0.18 if iy == 1 else 0) - (0.16 if iy == 7 else 0)
            image.putpixel((x, y), joint if ix == 0 or iy == 0 else shade(colors, v))
    cx, top, bottom = 32, 14, 34
    for y in range(top - 2, bottom + 2):
        for x in range(cx - 9, cx + 9):
            dx = abs(x - cx + 0.5)
            arch = y >= top + 7 or math.hypot(dx, (y - top - 7)) < 7.6
            rim = y >= top + 6 or math.hypot(dx, (y - top - 7)) < 9.4
            if dx < 7.5 and arch and y < bottom:
                image.putpixel((x, y), (12, 10, 18) if y > top + 3 else (6, 5, 10))
            elif rim and dx < 9.5:
                image.putpixel((x, y), colors[-1] if x < cx else colors[-2])
    skull = ["..####..", ".######.", "########", "#..##..#", "#..##..#", "###..###", ".######.", ".#.##.#."]
    for j, line in enumerate(skull):
        for i, c in enumerate(line):
            if c == "#":
                image.putpixel((cx - 4 + i, bottom - 9 + j), bone[0] if j < 3 and i < 5 else bone[1])
    return image


def ice_wall(seed, colors, w=64, h=48):
    rnd = random.Random(seed)
    cells, n = stones(w, h, 15, rnd, 0.55)
    image = Image.new("RGB", (w, h))
    tone = [rnd.random() * 0.55 for _ in range(n)]
    for y in range(h):
        for x in range(w):
            i, d, dx, dy = cells[y][x]
            v = tone[i] + 0.25 + (y / h) * -0.12 + (0.12 if (x + y + i * 5) % 17 < 2 else 0)
            color = colors[-1] if d < 0.9 else shade(colors[:-1], v)
            image.putpixel((x, y), color)
    x = 0
    while x < w:
        length, width = rnd.randint(5, 17), rnd.choice([2, 3, 4])
        for i in range(width):
            for y in range(int(length * (1 - abs(i - width / 2 + 0.5) / width))):
                put(image, x + i, y, colors[-1] if i == 0 else colors[-2])
        x += width + rnd.randint(1, 4)
    return image


def main():
    os.makedirs(OUT, exist_ok=True)
    made = {}
    # --- floors
    made["floor_cellar"] = slabs(3, 46, pal("3a2a20 4a372a 5b4635 6d5641 7d6650"), rgb("1d1410"), crack=rgb("2a1e17"))[0]
    made["floor_mine"] = slabs(8, 30, pal("2b2730 37323b 453d44 544a4e 63585a"), rgb("15121a"), fleck=rgb("f0b840"))
    made["floor_crypt"] = tiles(5, pal("2c2b3c 38374a 454459 54526a 65627c"), rgb("16151f"), rgb("3c5240"))
    made["floor_swamp"] = ground("swamp", 11, pal("2e2a1a 3a3520 474227 555030"), pal("1c3a38 20474a 27555a"), 0.56, rgb("5d6a34"),
            lambda i, r: (leaves(i, r, 34, pal("5f7a2c 76913a 4c6424")), twigs(i, r, 6, rgb("4a3522"))))
    made["floor_camp"] = ground("camp", 12, pal("4a3522 594129 684e32 775b3b"), pal("6b5d33 85743f 9c8a4c"), 0.6, None,
            lambda i, r: (twigs(i, r, 26, rgb("b09a55")), pebbles(i, r, 16, pal("3c352f 6a625a 8f877c"))))
    made["floor_bog"] = ground("bog", 13, pal("1f2318 282d1e 323824 3e452b"), pal("0f2526 14302f 1b3d38"), 0.5, rgb("44582c"),
            lambda i, r: (twigs(i, r, 12, rgb("3a2c22")), leaves(i, r, 22, pal("4f6b2a 6a8a35 39502a"))))
    made["floor_wolfwood"] = ground("wolfwood", 14, pal("2e2219 3a2c20 473728 554331"), pal("8fa3b8 b4c6d6 d6e3ec eef5f9"), 0.57, rgb("6d7c8a"),
            lambda i, r: (leaves(i, r, 60, pal("9a4f22 b8742c 7a3a1c 566b2c")), twigs(i, r, 9, rgb("5a4430"))))
    made["floor_ice"] = slabs(15, 13, pal("3f7fa6 4f93b8 64a9ca 7dbfda 9bd3e8"), rgb("cdeef8"), gap=0.9, crack=rgb("e6fbff"))[0]
    made["floor_summit"] = slabs(16, 26, pal("4a5360 596371 697584 7b8896 909dab"), rgb("dfe9f0"), gap=1.9)[0]
    lava = pal("ffd55a ff8a1f c8390f")
    # Dull on the floor: the bright "Glut-Risse" there are a trap and must stay easy to tell apart.
    embers = pal("742c14 4a1b0f 2b110d")
    made["floor_ember"] = slabs(17, 28, pal("1e181b 292023 35292b 423335 523f3f"), rgb("0d0a0c"), glow=embers, glow_at=0.62)
    made["floor_magma"] = slabs(18, 20, pal("241717 311e1c 402723 51312a 643d32"), rgb("120a0a"), glow=embers, glow_at=0.45, gap=1.6)
    made["floor_hell"] = slabs(19, 18, pal("241423 321a2c 432236 552b40 6a364c"), rgb("0e0710"), glow=pal("8e2038 5e1430 34102a"), glow_at=0.52)
    made["floor_crystal"] = ground("crystal", 20, pal("234a36 2b5a40 356b4a 427d55"), pal("3a7f8c 4c9dab 6cbcc8 9bdde4"), 0.63, rgb("2b6a70"),
            lambda i, r: leaves(i, r, 30, pal("bff4ff 7fd6e8 d9fbff")))
    made["floor_hunt"] = ground("hunt", 21, pal("4f4a22 5f5829 706731 82763a"), pal("5a3f26 6b4c2e 7a5936"), 0.6, None,
            lambda i, r: (leaves(i, r, 46, pal("b8742c d09a3a 9a4f22")), twigs(i, r, 10, rgb("6b5130"))))
    # --- walls
    made["wall_mine"] = rock_wall(31, pal("2a252d 353037 433b42 53494e 64585a"), rgb("131017"), beam=pal("2a1a10 6b4526 85592f"), fleck=rgb("c99a38"))[0]
    made["wall_crypt"] = crypt_wall(32, pal("2e2c3f 3a384e 48465e 58556f 6b6783"), rgb("15141e"), pal("d9d2bd a79f8c"))
    made["wall_swamp"] = trunks(33, pal("231d13 312919 41371f 534727 675a32"), rgb("0f0d08"), top=pal("5f7f2e 40591f"), vines=pal("3b5a22 55802f 8db548"))
    made["wall_camp"] = trunks(34, pal("3d2817 523620 6a472a 825a36 9b7046"), rgb("1c110a"), band=pal("7a6a45 b9a574"))
    made["wall_bog"] = trunks(35, pal("171a14 20251b 2b3223 38412c 475238"), rgb("090b08"), top=pal("34502a 22371e"), vines=pal("22391f 34572d 5f8a45"))
    made["wall_wolfwood"] = trunks(36, pal("1f1a1c 2c2526 3a3232 4a4040 5d5150"), rgb("0c0a0b"), top=pal("e9f2f8 a9bccb"))
    made["wall_ice"] = ice_wall(37, pal("2a5f86 37759e 498db5 60a6ca 80c0dc b6e4f2 eafcff"))
    made["wall_summit"] = rock_wall(38, pal("3f4753 4e5865 5e6a78 707d8c 8593a1"), rgb("262c35"), snow=pal("f2f8fc c3d3e0"), squash=1.9)[0]
    made["wall_ember"] = rock_wall(39, pal("1d1719 292022 372a2b 473536 5a4342"), rgb("0b0809"), glow=lava, glow_at=0.6, squash=0.8)
    made["wall_magma"] = rock_wall(40, pal("231514 321d1a 432721 57332a 6d4133"), rgb("0e0807"), glow=lava, glow_at=0.42, squash=0.6)
    made["wall_hell"] = rock_wall(41, pal("1f1120 2d182b 3d2038 502a45 663655"), rgb("0b050c"), glow=pal("ff5a5a d01c3c 701030"), glow_at=0.55, squash=1.2)
    made["wall_hunt"] = trunks(42, pal("33220f 4a3218 634423 7c5830 95703f"), rgb("170e06"), top=pal("8a7a34 6a5a28"))
    for name, result in made.items():
        image, shine = result if isinstance(result, tuple) else (result, None)
        image.save(os.path.join(OUT, name + ".png"))
        if shine:
            shine.save(os.path.join(OUT, name + "_glow.png"))
    print(len(made), "textures")


if __name__ == "__main__":
    main()
