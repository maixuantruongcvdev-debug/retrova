"""The pictures of Echo. Part of Retrova, AGPL-3.0."""
from kit import H, W, Picture, noise

BACK, UP, DOWN, LEFT, RIGHT, CASE = range(6)
PALETTES = [
    ("0b0b2a", "17174a", "3c4290", "f4f4ff"),
    ("05050f", "0c2a3a", "0f4258", "2a6a82"),
    ("05050f", "3a2a0c", "5e4312", "8a6a24"),
    ("05050f", "3a1030", "5c1a4c", "86366f"),
    ("05050f", "0c3018", "0f4a22", "2a7a48"),
    ("05050f", "343a52", "5a6078", "9aa3c0"),
    ("0b0b2a", "ffc83d", "e2571e", "f4f4ff"),
    ("0b0b2a", "f4f4ff", "17174a", "3c4290"),
]
LIT = {
    UP: ("05050f", "0f8fc0", "3cd0ff", "f4ffff"),
    DOWN: ("05050f", "b06a00", "ffb820", "fffbe8"),
    LEFT: ("05050f", "b0208c", "ff5cd0", "fff0fc"),
    RIGHT: ("05050f", "129a44", "2be36b", "f0fff4"),
}
SPRITE_PALETTES = []
SPRITES = []
NOTES = [
    ("START", "ffc83d", "REPEAT THE LIGHTS"),
    ("WATCH", "f4f4ff", "WATCH..."),
    ("TURN", "2be36b", "YOUR TURN!"),
    ("NICE", "2be36b", "NICE! ONE MORE"),
    ("WRONG", "ff4455", "NOT THAT ONE! -5"),
]
HEADING = " SCORE 0000 STEP 00 "

# An arrow up, 16 by 16, the left half.
ARROW = [
    ".......3",
    "......33",
    ".....333",
    "....3333",
    "...33333",
    "..333333",
    ".3333333",
    "33333333",
    ".....333",
    ".....333",
    ".....333",
    ".....333",
    ".....333",
    ".....333",
    ".....333",
    "........",
]


def pad(picture, palette, tx, ty, turn):
    picture.use(palette, tx, ty, tx + 4, ty + 4)
    x0, y0 = tx * 8, ty * 8
    arrow = [[c == "3" for c in r + r[::-1]] for r in ARROW]
    for y in range(32):
        for x in range(32):
            # Corners cut in steps of two, as pixel art rounds them.
            cx, cy = min(x, 31 - x) // 2, min(y, 31 - y) // 2
            if cx + cy < 3:
                continue
            edge = min(cx, cy) == 0 or cx + cy == 3
            colour = 1 if edge or y > 27 else 2
            ax, ay = x - 8, y - 8
            for _ in range(turn):
                ax, ay = ay, 15 - ax
            if 0 <= ax < 16 and 0 <= ay < 16 and arrow[ay][ax]:
                colour = 3
            picture.pixels[y0 + y][x0 + x] = colour


def draw():
    picture = Picture()
    for y in range(H):
        for x in range(W):
            # Rings that spread from the middle, as an echo does.
            d = ((x // 2 * 2 - 79) ** 2 + (y // 2 * 2 - 87) ** 2) ** 0.5
            if 32 < y and int(d) % 22 < 3 and d > 50:
                picture.pixels[y][x] = 1
            if noise(x, y) > 0.996 and y > 32:
                picture.pixels[y][x] = 2
    picture.use(CASE, 8, 9, 12, 13)
    for y in range(72, 104):
        for x in range(64, 96):
            dx, dy = x // 2 * 2 - 79, y // 2 * 2 - 87
            d = (dx * dx + dy * dy) ** 0.5
            picture.pixels[y][x] = 3 if d < 4 else 1 if d < 7 else 2 if d < 9 else 0
    pad(picture, UP, 8, 5, 0)
    pad(picture, DOWN, 8, 13, 2)
    pad(picture, LEFT, 4, 9, 3)
    pad(picture, RIGHT, 12, 9, 1)
    return picture
