#!/usr/bin/env python3
"""Writes assets/licenses/third_party.txt: the notices of every library that is
compiled into the cores. Run from the project root after updating a core.
Format: names (one per line), blank line, text; entries split by a dashed line.
"""
import re
from pathlib import Path

T = Path('packages/orbit_cores/third_party')
OUT = Path('assets/licenses/third_party.txt')
RULE = '\n' + '-' * 80 + '\n'
BS, CL, ME = T / 'bsnes', T / 'clownmdemu/common/clowncd', T / 'melonds/src'
CHD = CL / 'libraries/chd/libchdr'
SL = ME / 'net/libslirp'
MU = T / 'mupen64plus'
GL = MU / 'GLideN64'
MZ = MU / 'mupen64plus-core/subprojects/minizip'


def whole(p):
    return p.read_text(errors='replace').strip('﻿\n ')


def note(p, start, end=None):
    """The comment block of p holding `start`, without its comment marks."""
    text = p.read_text(errors='replace')
    i = text.index(start)
    blocks = re.finditer(r'/\*.*?\*/|(?:^[ \t]*//[^\n]*\n)+', text, re.S | re.M)
    block = next(m.group(0) for m in blocks if m.start() <= i < m.end())
    if not block.startswith('/*'):
        block = re.sub(r'^[ \t]*//+ ?', '', block, flags=re.M)
    else:
        block = re.sub(r'^/\*+|\*+/$', '', block)
        block = re.sub(r'^[ \t]*\*+(?: |$)', '', block, flags=re.M)
    if end:
        block = block[: block.index(end) + len(end)]
    return block.strip()


def slirp():
    seen, out = set(), [whole(SL / 'COPYRIGHT')]
    for p in sorted((SL / 'src').glob('*.[ch]')):
        for m in re.finditer(r'/\*.*?\*/', p.read_text(errors='replace'), re.S):
            if not re.search(r'Copyright', m.group(0)):
                continue
            t = re.sub(r'^/\*+|\*+/$', '', m.group(0))
            t = re.sub(r'^[ \t]*\*+(?: |$)', '', t, flags=re.M).strip()
            key = re.sub(r'\s+', ' ', t)
            if key not in seen:
                seen.add(key)
                out.append(t)
    return '\n\n'.join(out)


BSD3 = whole(CHD / 'LICENSE.txt')
ENTRIES = [
    ('GNU General Public License, version 3', whole(BS / 'GPLv3.txt')),
    ('GNU Lesser General Public License, version 2.1', whole(T / 'nestopia/source/nes_ntsc/license.txt')),
    ('GNU Lesser General Public License, version 3', whole(GL / 'licenses/gles2n64/LICENSE')),
    ('SameBoy', 'Part of the bsnes core (Super Game Boy).\n\n' + whole(BS / 'bsnes/gb/LICENSE')),
    ('snes_ntsc and SPC_DSP', 'Parts of the bsnes core.\n\n' + note(BS / 'bsnes/filter/snes_ntsc/snes_ntsc.c', 'Copyright (C)')
     + '\n\n' + note(BS / 'bsnes/sfc/dsp/SPC_DSP.cpp', 'Copyright (C)')),
    ('DSP-4, ST-0010 and S-DD1 emulation', 'Parts of the bsnes core.\n\n'
     'Copyright (c) 2004-2006 Dreamer Nom, John Weidman, Kris Bleakley, Nach, z80 gaiden\n'
     'Copyright (C) 2003 The Dumper, Matthew Kendora, Overload, Feather\n'
     'S-DD1 decompression: original code written by Andreas Naive (public domain)'),
    ('nes_ntsc', 'Part of the Nestopia UE core.\n\n' + note(T / 'nestopia/source/nes_ntsc/nes_ntsc.inl', 'Copyright (C)')),
    ('LZMA SDK', 'Part of the bsnes and ClownMDEmu cores.\n\nIgor Pavlov : Public domain'),
    ('clowncd and clowncommon', 'Parts of the ClownMDEmu core.\n\n' + whole(CL / 'LICENCE.txt')),
    ('clownresampler', 'Part of the ClownMDEmu core.\n\n' + whole(CL / 'libraries/clownresampler/LICENCE.txt')),
    ('libchdr', 'Part of the ClownMDEmu core.\n\n' + BSD3 + '\n\n' + note(CHD / 'include/libchdr/chd.h', 'Aaron Giles')),
    ('Zstandard', 'Part of the ClownMDEmu core. Used under the BSD license.\n\n'
     'Copyright (c) Meta Platforms, Inc. and affiliates. All rights reserved.\n\n'
     + BSD3[BSD3.index('Redistribution'):].replace('<organization>', 'copyright holder')),
    ('miniz', 'Part of the ClownMDEmu core.\n\n' + note(CHD / 'deps/miniz-3.1.2/miniz.c', 'Martin Raiber')),
    ('dr_flac, dr_mp3, dr_wav', 'Parts of the ClownMDEmu core.\n\n' + note(CL / 'libraries/dr_wav.h', 'ALTERNATIVE 1')),
    ('stb_vorbis', 'Part of the ClownMDEmu core.\n\n' + note(CL / 'libraries/stb_vorbis.c', 'ALTERNATIVE A')),
    ('Teakra', 'Part of the melonDS core.\n\n' + whole(ME / 'teakra/LICENSE')),
    ('FatFs', 'Part of the melonDS core.\n\n' + whole(ME / 'fatfs/LICENSE.txt')),
    ('FreeBIOS', 'Part of the melonDS core.\n\n' + whole(T / 'melonds/freebios/drastic_bios_readme.txt')),
    ('tiny-AES-c', 'Part of the melonDS core.\n\n' + whole(ME / 'tiny-AES-c/unlicense.txt')),
    ('SHA-1 in C', 'Part of the melonDS and Nestopia UE cores.\n\nBy Steve Reid. 100% Public Domain'),
    ('libslirp', 'Part of the melonDS core.\n\n' + slirp()),
    ('xxHash', 'Part of the melonDS, Mupen64Plus-Next and ClownMDEmu cores.\n\n' + note(MU / 'xxHash/xxhash.h', 'Copyright (C) 2012')),
    ('blip_buf', 'Part of the mGBA core.\n\n' + note(T / 'mgba/src/third-party/blip_buf/blip_buf.c', 'Copyright (C) 2003')),
    ('inih', 'Part of the mGBA core.\n\n' + whole(T / 'mgba/src/third-party/inih/LICENSE.txt')),
    ('MurmurHash3 and CRC-32', 'Parts of the mGBA core.\n\nMurmurHash3 was written by Austin Appleby, and is placed in the public domain.\n\n'
     'COPYRIGHT (C) 1986 Gary S. Brown. You may use this program, or code or tables extracted from it, as desired without restriction.'),
    ('Mupen64Plus-Core', 'Part of the Mupen64Plus-Next core.\n\n' + whole(MU / 'mupen64plus-core/LICENSES')),
    ('Mupen64Plus RSP HLE', 'Part of the Mupen64Plus-Next core.\n\n' + whole(MU / 'mupen64plus-rsp-hle/LICENSES')),
    ('GLideN64', 'Part of the Mupen64Plus-Next core.\n\n' + whole(GL / 'LICENSE')),
    ('xBRZ', 'Part of GLideN64, in the Mupen64Plus-Next core.\n\n' + '\n'.join(
        l.strip('/* \t') for l in (GL / 'src/GLideNHQ/TextureFilters_xbrz.cpp').read_text(errors='replace').splitlines()[1:13])),
    ('GLSL-FXAA', 'Part of GLideN64, in the Mupen64Plus-Next core.\n\n' + whole(GL / 'licenses/GLSL-FXAA/LICENSE.md')
     + '\n\n' + note(GL / 'src/Graphics/OpenGLContext/GLSL/glsl_FXAA.cpp', 'Armin Ronacher')),
    ('Glow', 'Part of GLideN64, in the Mupen64Plus-Next core.\n\n' + whole(GL / 'licenses/Glow/LICENSE')),
    ('readerwriterqueue', 'Part of GLideN64, in the Mupen64Plus-Next core.\n\n' + whole(GL / 'licenses/readerwriterqueue/LICENSE.md')),
    ('Khronos OpenGL headers', 'Used by the Mupen64Plus-Next core.\n\n' + note(GL / 'src/inc/GL/glcorearb.h', 'Khronos Group')),
    ('libpng', 'Part of the Mupen64Plus-Next core.\n\n' + note(MU / 'custom/dependencies/libpng/png.h', 'COPYRIGHT NOTICE')),
    ('zlib', 'Used by the Mupen64Plus-Next core.\n\n' + note(MU / 'custom/dependencies/libzlib/zlib.h', 'Jean-loup Gailly')),
    ('MiniZip', 'Part of the Mupen64Plus-Next core.\n\n' + note(MZ / 'unzip.c', 'Gilles Vollant') + '\n\n' + note(MZ / 'skipset.h', 'Mark Adler')),
    ('MD5 (Aladdin Enterprises)', 'Part of the Mupen64Plus-Next core.\n\n' + note(MU / 'mupen64plus-core/subprojects/md5/md5.c', 'Aladdin Enterprises')),
    ('n64_cic_nus_6105', 'Part of the Mupen64Plus-Next core.\n\n' + note(MU / 'mupen64plus-core/src/device/pif/n64_cic_nus_6105.c', 'X-Scale')),
    ('libretro-common', 'Part of all cores.\n\n' + note(ME / 'libretro/libretro-common/compat/compat_strl.c', 'RetroArch team')),
]

OUT.write_text(RULE.join(f'{n}\n\n{t}' for n, t in ENTRIES) + '\n')
print(len(ENTRIES), 'notices,', OUT.stat().st_size, 'bytes')
