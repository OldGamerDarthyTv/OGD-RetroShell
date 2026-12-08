#!/usr/bin/env python3
# OGD RetroShell - converts 1024 px PNG icons into .ico files with 10 PNG frames (16-256 px).
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio)
# SPDX-License-Identifier: GPL-3.0-or-later
# Usage: python3 Build-Icons.py <png-folder> <ico-folder>   (keeps the sub-folder structure)
import io, struct, sys
from pathlib import Path
from PIL import Image, ImageFilter

SIZES = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]

def frame(img, size):
    f = img.resize((size, size), Image.LANCZOS)
    if size <= 48:  # small sizes: light sharpening so lines stay readable
        f = f.filter(ImageFilter.UnsharpMask(radius=0.6, percent=60, threshold=1))
    b = io.BytesIO(); f.save(b, 'PNG', optimize=True); return b.getvalue()

def build(png, ico):  # 1.7.0.0: afterwards run Tools/Fix-IcoFrames.py (small frames as bitmaps, Windows format)
    img = Image.open(png).convert('RGBA')
    frames = [frame(img, s) for s in SIZES]
    out = bytearray(struct.pack('<HHH', 0, 1, len(frames)))
    offset = 6 + 16 * len(frames)
    for s, data in zip(SIZES, frames):
        d = 0 if s >= 256 else s
        out += struct.pack('<BBBBHHII', d, d, 0, 0, 1, 32, len(data), offset)
        offset += len(data)
    for data in frames: out += data
    ico.parent.mkdir(parents=True, exist_ok=True); ico.write_bytes(bytes(out))

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
n = 0
for png in sorted(src.rglob('*.png')):
    build(png, dst / png.relative_to(src).with_suffix('.ico')); n += 1
print(f'{n} icone convertite in {dst}')
