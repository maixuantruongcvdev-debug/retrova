"""Draws the pictures of a game and puts its ROM together.

Part of Retrova, AGPL-3.0.
"""
import math
import pathlib

from asm import Assembler

HERE = pathlib.Path(__file__).parent
W, H = 160, 144
TEXT, NOTE = 6, 7  # palettes of the top line and of the note

FONT = {
    "A": "0e11111f111111", "B": "1e11111e11111e", "C": "0e11101010110e",
    "D": "1e11111111111e", "E": "1f10101e10101f", "F": "1f10101e101010",
    "G": "0e11101711110f", "I": "0e04040404040e", "L": "1010101010101f",
    "N": "11191513111111", "O": "0e11111111110e", "P": "1e11111e101010",
    "R": "1e11111e141211", "S": "0f10100e01011e", "T": "1f040404040404",
    "U": "1111111111110e", "W": "11111115151b11", "Y": "11110a04040404",
    "0": "0e11131519110e", "1": "040c040404040e", "2": "0e11010204081f",
    "3": "1f02040201110e", "4": "02060a121f0202", "5": "1f101e0101110e",
    "6": "0608101e11110e", "7": "1f010204080808", "8": "0e11110e11110e",
    "9": "0e11110f01020c", "!": "04040404040004", "+": "0004041f040400",
    "-": "0000001f000000", ".": "00000000000c0c", " ": "00000000000000",
    "H": "1111111f111111", "J": "0702020202120c", "K": "11121418141211",
    "M": "111b1515111111", "Q": "0e11111115120d", "V": "11111111110a04",
    "X": "11110a040a1111", "Z": "1f01020408101f",
}
FONT_TILES = 0xC0
SPRITE_TILES = 0xF0


def noise(x, y):
    n = math.sin(x * 127.1 + y * 311.7) * 43758.5453
    return n - math.floor(n)


class Picture:
    """160 by 144 pixels of four colours, a palette for each tile."""

    def __init__(self):
        self.pixels = [[0] * W for _ in range(H)]
        self.palettes = [[0] * 20 for _ in range(18)]

    def box(self, x0, y0, x1, y1, colour):
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.pixels[y][x] = colour

    def use(self, palette, tx0, ty0, tx1, ty1):
        for y in range(ty0, ty1):
            for x in range(tx0, tx1):
                self.palettes[y][x] = palette


def art(rows):
    return [[0 if c == "." else int(c) for c in row] for row in rows]


def tile(rows):
    out = []
    for row in rows:
        low = high = 0
        for colour in row:
            low, high = low << 1 | colour & 1, high << 1 | colour >> 1
        out += [low, high]
    return tuple(out)


def cut(picture, tx, ty):
    return tile(row[tx * 8 : tx * 8 + 8] for row in picture[ty * 8 : ty * 8 + 8])


def colour(text):
    r, g, b = (int(text[i : i + 2], 16) >> 3 for i in (0, 2, 4))
    return (r | g << 5 | b << 10).to_bytes(2, "little")


def colours(palette):
    return b"".join(colour(c) for c in palette)


def letters(text):
    return bytes(FONT_TILES + list(FONT).index(c) for c in text)


def data(game):
    """`game` is a module such as pictures/signal.py."""
    picture = game.draw()
    tiles = {tile([[0] * 8] * 8): 0}
    places, attributes = bytearray(), bytearray()
    for ty in range(18):
        for tx in range(20):
            if ty in (1, 3):  # the score line and the note
                places += letters(game.HEADING[tx]) if ty == 1 else b"\0"
                attributes.append(TEXT if ty == 1 else NOTE)
            else:
                piece = cut(picture.pixels, tx, ty)
                places.append(tiles.setdefault(piece, len(tiles)))
                attributes.append(picture.palettes[ty][tx])
    assert len(tiles) <= FONT_TILES, f"{len(tiles)} tiles"
    assert len(FONT) <= SPRITE_TILES - FONT_TILES
    font = bytearray()
    for code in FONT.values():
        font += bytes(2)
        for row in bytes.fromhex(code):
            font += bytes([row << 1, 0])
    # Sprites are 16 high, so they go column by column.
    sprites = b"".join(
        bytes(cut(s, tx, ty))
        for s in game.SPRITES
        for tx in range(len(s[0]) // 8)
        for ty in range(2)
    )
    assert len(sprites) <= 16 * 16
    lamps = [(game.PALETTES[k], lit) for k, lit in game.LIT.items()]
    assert list(game.LIT) == list(range(1, len(lamps) + 1))
    sprite_colours = list(game.SPRITE_PALETTES)
    sprite_colours += [("000000",) * 4] * (8 - len(sprite_colours))
    assert all(len(t) <= 20 for _, _, t in game.NOTES) and len(game.HEADING) == 20
    return {
        "Tiles": b"".join(bytes(t) for t in tiles),
        "Font": bytes(font),
        "Sprites": sprites,
        "Map": bytes(places),
        "Attributes": bytes(attributes),
        "Palettes": b"".join(map(colours, [*game.PALETTES, *sprite_colours])),
        "Lamps": b"".join(colours(off) + colours(lit) for off, lit in lamps),
        "Notes": b"".join(
            colour(c) + letters(t.center(20)) for _, c, t in game.NOTES
        ),
    }


def build(game):
    """The ROM. `name.asm` has the rules, common.asm what all games share."""
    name = game.__name__.split(".")[-1]
    rom = bytearray(0x8000)
    names = {
        "SPRITE_TILES": SPRITE_TILES,
        "ZERO": letters("0")[0],
        "LAMPS": len(game.LIT),
    }
    names |= {f"NOTE_{n}": i for i, (n, _, _) in enumerate(game.NOTES)}
    at = 0x1000
    for part_name, part in data(game).items():
        rom[at : at + len(part)] = part
        names[part_name] = at
        names[f"{part_name.upper()}_SIZE"] = len(part)
        at += len(part)
    assert len(rom) == 0x8000
    assembler = Assembler(names)
    code = assembler.assemble(
        (HERE / "common.asm").read_text() + (HERE / f"{name}.asm").read_text(), 0x150
    )
    assert len(code) < 0x1000 - 0x150
    rom[0x150 : 0x150 + len(code)] = code

    start = assembler.names["Start"]
    rom[0x100:0x104] = bytes([0x00, 0xC3, start & 0xFF, start >> 8])
    # Four bytes by which the emulator knows a Game Boy game. The rest of the
    # space, where cartridges carry a logo, stays empty.
    rom[0x104:0x108] = bytes.fromhex("ceed6666")
    rom[0x134 : 0x134 + len(name)] = name.upper().encode()
    rom[0x143] = 0xC0  # needs the colour model
    check = 0
    for b in rom[0x134:0x14D]:
        check = (check - b - 1) & 0xFF
    rom[0x14D] = check
    rom[0x14E:0x150] = (sum(rom) & 0xFFFF).to_bytes(2, "big")
    return bytes(rom)
