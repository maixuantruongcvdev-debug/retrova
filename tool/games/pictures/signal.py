"""The pictures of Signal. Part of Retrova, AGPL-3.0."""
import math

from kit import H, W, Picture, art, noise

# A tile uses one of eight palettes of four colours.
SKY, RED, AMBER, GREEN, CASE, ROAD = range(6)
PALETTES = [
    ("0b0b2a", "3c4290", "f4f4ff", "17174a"),
    ("05050f", "3a1018", "5e1422", "7a2030"),
    ("05050f", "3a2a0c", "5e4312", "7c5c1a"),
    ("05050f", "0c3018", "0f4a22", "186a34"),
    ("05050f", "343a52", "5a6078", "9aa3c0"),
    ("23233f", "f4f4ff", "05050f", "5a6078"),
    ("0b0b2a", "ffc83d", "e2571e", "f4f4ff"),
    ("0b0b2a", "f4f4ff", "17174a", "3c4290"),
]
LIT = {
    RED: ("05050f", "a01020", "ff3344", "ffc8c8"),
    AMBER: ("05050f", "b06a00", "ffb820", "fff2c0"),
    GREEN: ("05050f", "129a44", "2be36b", "d6ffe0"),
}
SPRITE_PALETTES = [("000000", "f03a48", "f4f4ff", "14141c")]

NOTES = [
    ("START", "ffc83d", "PRESS A ON GREEN"),
    ("WAIT", "f4f4ff", "WAIT..."),
    ("READY", "ffc83d", "READY..."),
    ("GO", "2be36b", "GO! PRESS A!"),
    ("NICE", "2be36b", "NICE! +10"),
    ("FIRE", "ffc83d", "ON FIRE! +10"),
    ("EARLY", "ff4455", "TOO EARLY! -5"),
    ("LATE", "ff8a3d", "TOO SLOW!"),
]
HEADING = " SCORE 0000  RUN 00 "

SPRITES = [art([
    "................................",
    "................................",
    "............3333333.............",
    "...........322223223............",
    "..........3222232222311.........",
    ".111.....322222322222311........",
    ".1111111111111111111111111111...",
    ".11111111111111111111111111111..",
    ".121111111122222211111111111211.",
    ".121111111122112211111111111211.",
    ".11113331111111111111133311111..",
    ".1113333311111111111133333111...",
    "..133222333333333333332223333...",
    "...3322233............3222333...",
    "....33333..............33333....",
    ".....333................333.....",
])]


def draw_sky(picture):
    pixels, box = picture.pixels, picture.box
    for y in range(88):
        for x in range(W):
            if noise(x, y) > 0.994:
                pixels[y][x] = 2 if noise(x, y) > 0.998 else 1
    for i, floors in enumerate([3, 5, 2, 4, 6, 3, 5, 7, 4, 2, 5, 6, 3, 4, 7, 5, 2, 4, 6, 3]):
        x, top = i * 8, 100 - floors * 3
        box(x, top, x + 8, 104, 3)
        for wy in range(top + 2, 103, 4):
            for wx in (x + 2, x + 5):
                if noise(wx, wy) > 0.62:
                    pixels[wy][wx] = 1


def draw_lights(picture):
    pixels, box, use = picture.pixels, picture.box, picture.use
    for tx in (4, 15):  # posts, one tile wide
        use(CASE, tx, 11, tx + 1, 13)
        x = tx * 8
        box(x, 88, x + 8, 104, 2)
        box(x, 88, x + 2, 104, 3)
        box(x + 6, 88, x + 8, 104, 1)
    use(CASE, 2, 5, 18, 11)
    box(16, 40, 144, 88, 1)
    box(16, 40, 144, 42, 3)
    box(16, 40, 18, 88, 3)
    box(16, 86, 144, 88, 0)
    box(142, 40, 144, 88, 0)
    box(20, 45, 140, 83, 0)
    for lamp, tx in ((RED, 3), (AMBER, 8), (GREEN, 13)):
        use(lamp, tx, 6, tx + 4, 10)
        cx, cy = tx * 8 + 15.5, 63.5
        for y in range(48, 80):
            for x in range(tx * 8, tx * 8 + 32):
                # Two by two pixels, as chunky as the cover.
                dx, dy = x // 2 * 2 + 0.5 - cx, y // 2 * 2 + 0.5 - cy
                d = math.hypot(dx, dy)
                colour = 0
                if d < 15.4:
                    colour = 1 if dx + dy > 9 or d > 13.6 else 2
                    if math.hypot(dx + 5, dy + 6) < 3.4:
                        colour = 3
                pixels[y][x] = colour


def draw_road(picture):
    pixels, box, use = picture.pixels, picture.box, picture.use
    use(ROAD, 0, 13, 20, 18)
    box(0, 104, W, 144, 0)
    box(0, 104, W, 106, 3)
    for x in range(0, W, 16):
        box(x, 106, x + 8, 108, 1)
        box(x + 8, 106, x + 16, 108, 2)
    for x in range(0, W, 32):
        box(x + 4, 129, x + 20, 131, 1)
    for y in range(136, 144):
        for x in range(W):
            pixels[y][x] = 1 if (x // 4 + y // 4) % 2 else 2


def draw():
    picture = Picture()
    draw_sky(picture)
    draw_lights(picture)
    draw_road(picture)
    return picture
