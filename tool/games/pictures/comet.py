"""The pictures of Comet. Part of Retrova, AGPL-3.0."""
import math

from kit import H, W, Picture, art, noise

SPACE, HAZE, PLANET = 0, 1, 2
PALETTES = [
    ("0b0b2a", "3c4290", "f4f4ff", "6f78c8"),
    ("0b0b2a", "17174a", "2a1d66", "3c2a8c"),
    ("0b0b2a", "b896ff", "7b4de0", "4a2aa0"),
    ("0b0b2a",) * 4,
    ("0b0b2a",) * 4,
    ("0b0b2a",) * 4,
    ("0b0b2a", "ffc83d", "e2571e", "f4f4ff"),
    ("0b0b2a", "f4f4ff", "17174a", "3c4290"),
]
LIT = {}
SPRITE_PALETTES = [
    ("000000", "9b6bff", "f4f4ff", "ff8a3d"),
    ("000000", "ffc83d", "fff4d0", "ff7a2e"),
    ("000000", "8a90ac", "c8cce0", "4a506c"),
]
NOTES = [
    ("START", "ffc83d", "CATCH THE COMETS"),
    ("NONE", "f4f4ff", ""),
    ("CAUGHT", "2be36b", "CAUGHT IT! +10"),
    ("FIRE", "ffc83d", "ON FIRE! +10"),
    ("HURT", "ff4455", "A ROCK! -5"),
]
HEADING = " SCORE 0000  RUN 00 "

# The left half; the right one mirrors it.
SHIP = [
    ".......1",
    "......11",
    "......11",
    ".....112",
    ".....122",
    ".....122",
    ".....112",
    "..1..111",
    "..1.1111",
    ".1111111",
    "11111111",
    "11121111",
    "112.1112",
    "11..3333",
    ".....333",
    "......3.",
]


def comet():
    rows = [[0] * 16 for _ in range(16)]
    for y in range(16):
        for x in range(16):
            d = math.hypot(x - 7.5, y - 10)
            # Three tongues of fire behind the head.
            wave = (0, 1, 1, 0)[(y // 2) % 4]
            for middle, top in ((7.5, 0), (4.5, 3), (10.5, 3)):
                if top <= y < 10 and abs(x - middle - wave + 0.5) < (y - top) * 0.3 + 1:
                    rows[y][x] = 3
            if d < 5.4:
                rows[y][x] = 1
            if math.hypot(x - 6, y - 8.5) < 2:
                rows[y][x] = 2
    return rows


def rock():
    rows = [[0] * 16 for _ in range(16)]
    for y in range(16):
        for x in range(16):
            dx, dy = x - 7.5, y - 7.5
            edge = 6.9 + 0.9 * math.sin(math.atan2(dy, dx) * 5 + 1)
            d = math.hypot(dx, dy)
            if d < edge:
                rows[y][x] = 3 if dx + dy > 5 else 2 if dx + dy < -6 else 1
            for cx, cy, r in ((5, 9, 1.8), (10, 5, 1.5), (10, 11, 1.2)):
                if math.hypot(x - cx, y - cy) < r and d < edge:
                    rows[y][x] = 3
    return rows


SPRITES = [art([r + r[::-1] for r in SHIP]), comet(), rock()]


def draw():
    picture = Picture()
    for y in range(H):
        for x in range(W):
            n = noise(x, y)
            if n > 0.992 and y < 128:
                picture.pixels[y][x] = 2 if n > 0.9985 else 3 if n > 0.995 else 1
    # The planet below, with a band of light round it.
    picture.use(PLANET, 0, 16, 20, 18)
    picture.use(HAZE, 0, 15, 20, 16)
    for y in range(120, H):
        for x in range(W):
            # Two by two pixels, as chunky as the sprites are round.
            d = math.hypot(x // 2 * 2 - 79, (y // 2 * 2 - 330) * 1.0)
            if y >= 128 and d < 200:
                shade = 1 if d > 197 else 2 if d > 190 else 3
                if shade == 3 and (x // 2 + y // 2) % 2 and d > 187:
                    shade = 2
                picture.pixels[y][x] = shade
    return picture
