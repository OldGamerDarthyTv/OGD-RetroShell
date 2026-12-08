#!/usr/bin/env python3
# OGD RetroShell - rewrites .ico files the way Windows' own icons are made (1.7.0.0):
# frames smaller than 256 px as classic 32-bit bitmaps (DIB with alpha + AND mask), only the 256 px frame as PNG.
# Why: the classic Control Panel views (Programs and Features, Control Panel items) and older shell code read
# small PNG-compressed frames badly and show a blank page or a fallback icon. The pictures stay identical.
# Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
# Usage: python3 Fix-IcoFrames.py <file.ico | folder> [...]
import io, os, struct, sys
from PIL import Image


def read_frames(data):
    n = struct.unpack('<H', data[4:6])[0]
    frames = []
    for i in range(n):
        w, h, _c, _r, _p, _b, size, off = struct.unpack('<BBBBHHII', data[6 + 16 * i:22 + 16 * i])
        blob = data[off:off + size]
        if blob[:4] == b'\x89PNG':
            img = Image.open(io.BytesIO(blob)).convert('RGBA')
        else:
            img = dib_to_image(blob)
        frames.append(img)
    return frames


def dib_to_image(blob):
    hdr = struct.unpack('<IiiHHIIiiII', blob[:40])
    w, h2, bpp = hdr[1], hdr[2], hdr[4]
    h = h2 // 2
    if bpp != 32:
        # Not ours: let Pillow decode it through a one-frame icon.
        one = struct.pack('<HHH', 0, 1, 1) + struct.pack('<BBBBHHII', w % 256, h % 256, 0, 0, 1, bpp, len(blob), 22) + blob
        return Image.open(io.BytesIO(one)).convert('RGBA')
    px = blob[40:40 + w * h * 4]
    img = Image.frombuffer('RGBA', (w, h), px, 'raw', 'BGRA', 0, -1)
    return img.copy()


def dib(img):
    w, h = img.size
    bgra = img.convert('RGBA').tobytes('raw', 'BGRA', 0, -1)          # bottom-up rows
    mask_row = ((w + 31) // 32) * 4
    andmask = b'\x00' * (mask_row * h)                                 # alpha decides; mask all "draw"
    header = struct.pack('<IiiHHIIiiII', 40, w, h * 2, 1, 32, 0, len(bgra) + len(andmask), 0, 0, 0, 0)
    return header + bgra + andmask


def png(img):
    b = io.BytesIO(); img.save(b, 'PNG', optimize=True); return b.getvalue()


def write_ico(path, frames):
    frames = sorted({f.size[0]: f for f in frames}.values(), key=lambda f: f.size[0])
    blobs = [png(f) if f.size[0] >= 256 else dib(f) for f in frames]
    out = io.BytesIO()
    out.write(struct.pack('<HHH', 0, 1, len(frames)))
    off = 6 + 16 * len(frames)
    for f, b in zip(frames, blobs):
        w, h = f.size
        out.write(struct.pack('<BBBBHHII', 0 if w >= 256 else w, 0 if h >= 256 else h, 0, 0, 1, 32, len(b), off))
        off += len(b)
    for b in blobs:
        out.write(b)
    with open(path, 'wb') as fh:
        fh.write(out.getvalue())


def fix(path):
    data = open(path, 'rb').read()
    if data[:4] != b'\x00\x00\x01\x00':
        return 'skip'
    frames = read_frames(data)
    n = struct.unpack('<H', data[4:6])[0]
    small_png = any(data[struct.unpack('<I', data[18 + 16 * i:22 + 16 * i])[0]:][:4] == b'\x89PNG' and data[6 + 16 * i] != 0 for i in range(n))
    if not small_png:
        return 'ok'
    write_ico(path, frames)
    return 'fixed'


if __name__ == '__main__':
    counts = {'fixed': 0, 'ok': 0, 'skip': 0}
    for arg in sys.argv[1:]:
        paths = [os.path.join(r, f) for r, _, fs in os.walk(arg) for f in fs if f.lower().endswith('.ico')] if os.path.isdir(arg) else [arg]
        for p in paths:
            counts[fix(p)] += 1
    print('icone corrette: {fixed}, gia a posto: {ok}, saltate: {skip}'.format(**counts))
