#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate the original UI art used by Riichi Table (table, panels, buttons, logo, icon).

Everything is drawn procedurally here from code and open fonts (Noto Sans/Serif SC, OFL).
The tile atlas, riichi sticks and lobby table preview use the art supplied by the user and are
installed by tools/import_user_assets.py (which must run AFTER this script).
Run from the project root:
    python3 tools/generate_assets.py
    python3 tools/import_user_assets.py
    python3 tools/build_fonts.py
Requires: Pillow, numpy. build_fonts.py also needs fontTools and Noto Sans SC VF on disk.
"""
import os, math, random, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "_pydeps"))
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, 'RiichiTable', 'Media')
FONT_DIR = '/mnt/c/Windows/Fonts'
SANS_VF = os.path.join(FONT_DIR, 'NotoSansSC-VF.ttf')
SERIF_VF = os.path.join(FONT_DIR, 'NotoSerifSC-VF.ttf')
LATO_BOLD = '/usr/share/fonts/truetype/lato/Lato-Bold.ttf'
os.makedirs(MEDIA, exist_ok=True)

GOLD = (232, 197, 123, 255)
GOLD_DIM = (185, 150, 92, 255)
INK = (27, 39, 48, 255)
CRIMSON = (176, 38, 44, 255)
RED_KEY = (196, 30, 38, 255)

def font(path, size, weight=None):
    f = ImageFont.truetype(path, int(round(size)))
    if weight is not None:
        try: f.set_variation_by_axes([weight])
        except Exception: pass
    return f

def vgrad(size, top, bottom, radius=0):
    w, h = size
    img = Image.new('RGBA', (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(int(round(top[i] * (1 - t) + bottom[i] * t)) for i in range(4))
        for x in range(w): px[x, y] = c
    if radius:
        mask = Image.new('L', (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
        img.putalpha(mask)
    return img

def save_tga(img, name):
    """Uncompressed 32-bit BGRA TGA, top-left origin (descriptor 0x28)."""
    img = img.convert('RGBA')
    w, h = img.size
    px = img.load()
    out = bytearray()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            out += bytes((b, g, r, a))
    hdr = bytes((0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0)) + w.to_bytes(2, 'little') + h.to_bytes(2, 'little') + bytes((32, 0x28))
    path = os.path.join(MEDIA, name)
    with open(path, 'wb') as f:
        f.write(hdr); f.write(out)
    print('wrote', name, img.size, len(hdr) + len(out), 'bytes')

def save_png(img, name):
    path = os.path.join(MEDIA, name)
    img.save(path, 'PNG')
    print('wrote', name, img.size)

# ---------------------------------------------------------------------------
# TILE ATLAS  (8 columns x 5 rows, cell 128 x 176, atlas 1024 x 1024)
# cells: 0..33 normal types, 34/35/36 red 5m/5p/5s, 37 tile back
# ---------------------------------------------------------------------------
ATLAS = 1024
COLS, ROWS = 8, 5
CW, CH = 128, 176       # cell size at 1x
S = 3                   # supersampling
SCW, SCH = CW * S, CH * S

def tile_pin_positions(n):
    if n == 1: return [(192, 262, 80)]
    if n == 2: return [(192, 148, 46), (192, 376, 46)]
    if n == 3: return [(102, 116, 42), (192, 262, 42), (282, 408, 42)]
    if n == 4: return [(108, 148, 46), (276, 148, 46), (108, 378, 46), (276, 378, 46)]
    if n == 5: return [(104, 118, 36), (280, 118, 36), (192, 262, 36), (104, 406, 36), (280, 406, 36)]
    if n == 6: return [(112, 102, 36), (272, 102, 36), (112, 262, 36), (272, 262, 36), (112, 422, 36), (272, 422, 36)]
    if n == 7: return [(84, 98, 25), (192, 98, 25), (300, 98, 25), (112, 252, 32), (272, 252, 32), (112, 410, 32), (272, 410, 32)]
    if n == 8: return [(112, 88, 29), (272, 88, 29), (112, 204, 29), (272, 204, 29), (112, 320, 29), (272, 320, 29), (112, 436, 29), (272, 436, 29)]
    if n == 9: return [(82, 92, 31), (192, 92, 31), (302, 92, 31), (82, 262, 31), (192, 262, 31), (302, 262, 31), (82, 432, 31), (192, 432, 31), (302, 432, 31)]

def tile_sou_positions(n):
    # (cx, cy, height, width)
    if n == 1: return [(192, 262, 286, 40)]
    if n == 2: return [(192, 148, 126, 30), (192, 378, 126, 30)]
    if n == 3: return [(192, 116, 118, 28), (104, 386, 126, 30), (280, 386, 126, 30)]
    if n == 4: return [(104, 148, 124, 28), (280, 148, 124, 28), (104, 386, 124, 28), (280, 386, 124, 28)]
    if n == 5: return [(100, 124, 112, 25), (284, 124, 112, 25), (192, 264, 112, 27), (100, 404, 112, 25), (284, 404, 112, 25)]
    if n == 6: return [(112, 96, 92, 24), (272, 96, 92, 24), (112, 262, 92, 24), (272, 262, 92, 24), (112, 428, 92, 24), (272, 428, 92, 24)]
    if n == 7: return [(104, 88, 70, 18), (192, 88, 70, 18), (280, 88, 70, 18), (112, 252, 86, 23), (272, 252, 86, 23), (112, 414, 86, 23), (272, 414, 86, 23)]
    if n == 8: return [(112, 88, 80, 22), (272, 88, 80, 22), (112, 204, 80, 22), (272, 204, 80, 22), (112, 320, 80, 22), (272, 320, 80, 22), (112, 436, 80, 22), (272, 436, 80, 22)]
    if n == 9: return [(84, 94, 98, 20), (192, 94, 98, 20), (300, 94, 98, 20), (84, 262, 98, 20), (192, 262, 98, 20), (300, 262, 98, 20), (84, 430, 98, 20), (192, 430, 98, 20), (300, 430, 98, 20)]

def draw_circle_tile(d, n, red=False):
    for idx, (cx, cy, r) in enumerate(tile_pin_positions(n)):
        is_center = (n == 1) or (n == 5 and idx == 2)
        if red:
            outer, mid, dot = (168, 28, 34), (190, 40, 42), (244, 205, 122)
        else:
            if is_center: outer, mid, dot = (164, 36, 40), (196, 58, 54), (230, 184, 100)
            else: outer, mid, dot = (28, 75, 112), (38, 96, 137), (230, 184, 100)
        # shadow
        d.ellipse((cx - r + 3, cy - r + 5, cx + r + 3, cy + r + 5), fill=(40, 30, 18, 65))
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=outer)
        # highlight arc-ish crescent
        d.ellipse((cx - r + 4, cy - r + 4, cx + r - 4, cy + r - 4), fill=mid)
        rr = r * 0.80
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=outer)
        rr = r * 0.66
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=(248, 238, 212))
        rr = r * 0.50
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=outer)
        rr = r * 0.31
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=dot)
        rr = r * 0.14
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=(255, 246, 224, 230))

def draw_bamboo(d, cx, cy, h, w, red=False, big=False):
    x0, y0, x1, y1 = cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2
    rad = w * 0.42
    body = (186, 36, 40) if red else (27, 118, 76)
    body_hi = (224, 72, 66) if red else (55, 164, 110)
    body_dk = (112, 16, 24) if red else (12, 72, 49)
    outline = (92, 16, 22) if red else (10, 56, 40)
    # shadow
    d.rounded_rectangle((x0 + 3, y0 + 4, x1 + 3, y1 + 4), radius=rad, fill=(30, 24, 14, 55))
    d.rounded_rectangle((x0, y0, x1, y1), radius=rad, fill=outline)
    d.rounded_rectangle((x0 + 2, y0 + 2, x1 - 2, y1 - 2), radius=rad - 1, fill=body)
    # left highlight and right shade
    d.rounded_rectangle((x0 + 4, y0 + 5, x0 + 4 + max(2, w * 0.24), y1 - 5), radius=max(1, w * 0.12), fill=body_hi)
    d.rounded_rectangle((x1 - 4 - max(2, w * 0.18), y0 + 6, x1 - 4, y1 - 6), radius=max(1, w * 0.08), fill=body_dk)
    # nodes / gold bands
    for frac in (0.28, 0.72):
        yy = y0 + h * frac
        d.rounded_rectangle((x0 - (2 if big else 1), yy - max(2, h * 0.018), x1 + (2 if big else 1), yy + max(2, h * 0.018)), radius=2, fill=(231, 190, 108))
        d.line((x0 + 3, yy + 3, x1 - 3, yy + 3), fill=(102, 72, 32, 150), width=1)
    if big:
        # decorative red/gold caps for 1s
        capcol = (190, 42, 44) if not red else (246, 206, 124)
        d.rounded_rectangle((x0 - 5, y0 - 2, x1 + 5, y0 + 15), radius=8, fill=capcol)
        d.rounded_rectangle((x0 - 5, y1 - 15, x1 + 5, y1 + 2), radius=8, fill=capcol)
        d.ellipse((cx - 5, y0 + 4, cx + 5, y0 + 12), fill=(247, 220, 154))
        d.ellipse((cx - 5, y1 - 12, cx + 5, y1 - 4), fill=(247, 220, 154))

def draw_tile_face(d, cell, kind, num, red=False, white_dragon=False):
    # shadow
    d.rounded_rectangle((14, 16, 374, 524), radius=28, fill=(0, 0, 0, 105))
    # side lip
    d.rounded_rectangle((22, 22, 370, 520), radius=26, fill=(142, 123, 90))
    # face gradient (vertical), clipped by rounded mask
    face = Image.new('RGBA', (384, 528), (0, 0, 0, 0))
    grad = vgrad((348, 492), (255, 253, 244), (235, 222, 194))
    face.paste(grad, (18, 12))
    mask = Image.new('L', (384, 528), 0)
    ImageDraw.Draw(mask).rounded_rectangle((18, 12, 366, 504), radius=25, fill=255)
    face.putalpha(mask)
    d._image.alpha_composite(face) if False else None
    return face

def cell_image(cell):
    img = Image.new('RGBA', (SCW, SCH), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, 'RGBA')
    # scale draw calls via coordinate transform: draw in 1x coordinates? We use helper below with *S.
    return img, d

def t(x): return int(round(x * S))

def u(v): return int(round(v * S / 3.0))   # coordinates already expressed at 3x

def make_tile(cell):
    img = Image.new('RGBA', (SCW, SCH), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, 'RGBA')
    idx = cell
    red = cell in (34, 35, 36)
    if cell == 37:
        draw_tile_back(img, d)
    elif cell < 34:
        typ = cell + 1
        if typ <= 9:
            draw_manzu(img, d, typ, False)
        elif typ <= 18:
            draw_pinzu(img, d, typ - 9, False)
        elif typ <= 27:
            draw_souzu(img, d, typ - 18, False)
        elif typ <= 31:
            draw_wind(img, d, typ - 27)
        elif typ == 32:
            draw_dragon(img, d, 'white')
        elif typ == 33:
            draw_dragon(img, d, 'green')
        else:
            draw_dragon(img, d, 'red')
    else:
        if cell == 34: draw_manzu(img, d, 5, True)
        elif cell == 35: draw_pinzu(img, d, 5, True)
        else: draw_souzu(img, d, 5, True)
    return img.resize((CW, CH), Image.LANCZOS)

def base_tile(d):
    # shadow and depth
    d.rounded_rectangle((t(10), t(13), t(119), t(173)), radius=t(10), fill=(0, 0, 0, 100))
    d.rounded_rectangle((t(13), t(12), t(117), t(175)), radius=t(10), fill=(137, 117, 84))
    d.rounded_rectangle((t(14), t(12), t(116), t(171)), radius=t(10), fill=(172, 150, 110))
    # face gradient via numpy
    w, h = t(96), t(156)
    grad = np.zeros((h, w, 4), dtype=np.uint8)
    top = np.array([255, 254, 247, 255]); bot = np.array([234, 221, 194, 255])
    for y in range(h):
        k = y / max(1, h - 1)
        c = (top * (1 - k) + bot * k).astype(np.uint8)
        grad[y, :, :] = c
    gimg = Image.fromarray(grad, 'RGBA')
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=t(8), fill=255)
    gimg.putalpha(mask)
    img = d._image
    img.alpha_composite(gimg, (t(17), t(9)))
    # border
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((t(17), t(9), t(113), t(165)), radius=t(8), outline=(196, 173, 131), width=t(1.5))
    d.line((t(24), t(12.5), t(106), t(12.5)), fill=(255, 255, 255, 170), width=t(1))
    # subtle inner corner ticks
    for (cx, cy, dx, dy) in ((24, 19, 7, 0), (24, 19, 0, 7), (104, 19, -7, 0), (104, 19, 0, 7),
                              (24, 155, 7, 0), (24, 155, 0, -7), (104, 155, -7, 0), (104, 155, 0, -7)):
        d.line((t(cx), t(cy), t(cx + dx), t(cy + dy)), fill=(191, 160, 104, 110), width=t(1))
    return d

def red_badge(d):
    d.rounded_rectangle((t(86), t(12), t(110), t(28)), radius=t(4), fill=(184, 34, 40, 245), outline=(246, 213, 146, 220), width=t(1))
    f = font(SANS_VF, t(11.5), 700)
    d.text((t(98), t(20)), '赤', font=f, fill=(255, 244, 216), anchor='mm')

def draw_manzu(img, d, n, red):
    d = base_tile(d)
    numeral = '一二三四五六七八九'[n - 1]
    f1 = font(SERIF_VF, t(61), 900)
    f2 = font(SERIF_VF, t(64), 900)
    c1 = RED_KEY if red else (27, 42, 54, 255)
    c2 = RED_KEY if red else (170, 34, 38, 255)
    # slight letterpress shadow
    d.text((t(64 + 1.3), t(59 + 1.8)), numeral, font=f1, fill=(60, 40, 22, 55), anchor='mm')
    d.text((t(64), t(59)), numeral, font=f1, fill=c1, anchor='mm')
    d.text((t(64 + 1.3), t(116 + 1.8)), '萬', font=f2, fill=(60, 40, 22, 55), anchor='mm')
    d.text((t(64), t(116)), '萬', font=f2, fill=c2, anchor='mm')
    if red: red_badge(d)

def draw_pinzu(img, d, n, red):
    d = base_tile(d)
    # draw circles at 1x coordinates scaled by S on the supersampled canvas
    for idx, (cx, cy, r) in enumerate(tile_pin_positions(n)):
        is_center = (n == 1) or (n == 5 and idx == 2)
        if red:
            outer, mid, dot = (160, 26, 32), (201, 45, 46), (247, 211, 130)
        elif is_center:
            outer, mid, dot = (164, 36, 40), (201, 58, 54), (236, 191, 105)
        else:
            outer, mid, dot = (27, 70, 107), (40, 100, 143), (233, 188, 106)
        def ell(rr, fill, ox=0, oy=0):
            d.ellipse((u(cx - rr + ox), u(cy - rr + oy), u(cx + rr + ox), u(cy + rr + oy)), fill=fill)
        ell(r + 2.2, (35, 25, 15, 55), 1.8, 2.6)
        ell(r, outer)
        ell(r * 0.88, mid)
        ell(r * 0.80, outer)
        ell(r * 0.66, (249, 239, 214))
        ell(r * 0.50, outer)
        ell(r * 0.31, dot)
        ell(r * 0.14, (255, 247, 225, 240))
    if red: red_badge(d)

def draw_bamboo_hd(d, cx, cy, h, w, red=False, big=False):
    x0, y0, x1, y1 = cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2
    rad = w * 0.44
    body = (180, 34, 40) if red else (24, 114, 73)
    body_hi = (227, 74, 68) if red else (59, 170, 115)
    body_dk = (112, 16, 24) if red else (12, 68, 46)
    outline = (92, 16, 22) if red else (10, 55, 39)
    d.rounded_rectangle((u(x0 + 2.2), u(y0 + 3), u(x1 + 2.2), u(y1 + 3)), radius=u(rad), fill=(30, 22, 12, 58))
    d.rounded_rectangle((u(x0), u(y0), u(x1), u(y1)), radius=u(rad), fill=outline)
    d.rounded_rectangle((u(x0 + 1.5), u(y0 + 1.5), u(x1 - 1.5), u(y1 - 1.5)), radius=u(rad - 1), fill=body)
    d.rounded_rectangle((u(x0 + 3), u(y0 + 4), u(x0 + 3 + max(2.5, w * 0.26)), u(y1 - 4)), radius=u(max(1.5, w * 0.13)), fill=body_hi)
    d.rounded_rectangle((u(x1 - 3 - max(2.2, w * 0.20)), u(y0 + 5), u(x1 - 3), u(y1 - 5)), radius=u(max(1.2, w * 0.1)), fill=body_dk)
    for frac in (0.28, 0.72):
        yy = y0 + h * frac
        pad = 2.2 if big else 1.4
        d.rounded_rectangle((u(x0 - pad), u(yy - max(2.2, h * 0.018)), u(x1 + pad), u(yy + max(2.2, h * 0.018))), radius=u(1.6), fill=(233, 192, 111))
        d.line((u(x0 + 2.5), u(yy + 2.4), u(x1 - 2.5), u(yy + 2.4)), fill=(96, 66, 28, 160), width=max(1, u(0.8)))
    if big:
        capcol = (246, 207, 125) if red else (190, 42, 46)
        d.rounded_rectangle((u(x0 - 4), u(y0 - 1), u(x1 + 4), u(y0 + 11)), radius=u(5), fill=capcol)
        d.rounded_rectangle((u(x0 - 4), u(y1 - 11), u(x1 + 4), u(y1 + 1)), radius=u(5), fill=capcol)
        d.ellipse((u(cx - 3.2), u(y0 + 3), u(cx + 3.2), u(y0 + 8.5)), fill=(250, 226, 168))
        d.ellipse((u(cx - 3.2), u(y1 - 8.5), u(cx + 3.2), u(y1 - 3)), fill=(250, 226, 168))

def draw_souzu(img, d, n, red):
    d = base_tile(d)
    for idx, (cx, cy, h, w) in enumerate(tile_sou_positions(n)):
        center_red = red or (n == 5 and idx == 2)
        draw_bamboo_hd(d, cx, cy, h, w, red=center_red and (red or (n == 5 and idx == 2)), big=(n == 1))
    if red: red_badge(d)

def draw_wind(img, d, idx):
    d = base_tile(d)
    ch = '東南西北'[idx - 1]
    f = font(SERIF_VF, t(80), 900)
    d.text((t(64 + 1.6), t(91 + 2.2)), ch, font=f, fill=(50, 35, 20, 50), anchor='mm')
    d.text((t(64), t(91)), ch, font=f, fill=(27, 43, 57, 255), anchor='mm')
    # small gold underline flourish
    d.line((t(42), t(143), t(86), t(143)), fill=(191, 154, 92, 150), width=t(1.3))
    d.ellipse((t(61), t(140), t(67), t(146)), fill=(191, 154, 92, 180))

def draw_dragon(img, d, kind):
    d = base_tile(d)
    if kind == 'white':
        ch, col = '白', (36, 73, 108, 255)
        d.rounded_rectangle((t(27), t(26), t(101), t(146)), radius=t(5), outline=(43, 84, 122, 150), width=t(1.6))
        d.rounded_rectangle((t(31), t(30), t(97), t(142)), radius=t(4), outline=(43, 84, 122, 80), width=t(1))
        fs = 68
    elif kind == 'green':
        ch, col, fs = '發', (16, 119, 71, 255), 78
    else:
        ch, col, fs = '中', (188, 31, 37, 255), 82
    f = font(SERIF_VF, t(fs), 900)
    d.text((t(64 + 1.6), t(88 + 2.2)), ch, font=f, fill=(50, 35, 20, 55), anchor='mm')
    d.text((t(64), t(88)), ch, font=f, fill=col, anchor='mm')

def draw_tile_back(img, d):
    d.rounded_rectangle((t(10), t(13), t(119), t(173)), radius=t(10), fill=(0, 0, 0, 105))
    d.rounded_rectangle((t(13), t(12), t(117), t(175)), radius=t(10), fill=(7, 29, 27))
    d.rounded_rectangle((t(14), t(12), t(116), t(171)), radius=t(10), fill=(27, 91, 79))
    # face gradient
    w, h = t(96), t(156)
    top = np.array([20, 87, 74, 255]); bot = np.array([8, 43, 40, 255])
    grad = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        k = y / max(1, h - 1)
        grad[y, :, :] = (top * (1 - k) + bot * k).astype(np.uint8)
    gimg = Image.fromarray(grad, 'RGBA')
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=t(8), fill=255)
    gimg.putalpha(mask)
    img.alpha_composite(gimg, (t(17), t(9)))
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((t(17), t(9), t(113), t(165)), radius=t(8), outline=(207, 172, 104), width=t(1.6))
    d.rounded_rectangle((t(22), t(14), t(108), t(160)), radius=t(6), outline=(207, 172, 104, 105), width=t(1))
    # lattice diamond pattern
    for k in range(1, 8):
        off = k * 10
        d.line((t(22), t(14 + off), t(22 + off), t(14)), fill=(222, 190, 126, 34), width=max(1, t(0.9)))
        d.line((t(108), t(14 + off), t(108 - off), t(14)), fill=(222, 190, 126, 34), width=max(1, t(0.9)))
        d.line((t(22), t(160 - off), t(22 + off), t(160)), fill=(222, 190, 126, 34), width=max(1, t(0.9)))
        d.line((t(108), t(160 - off), t(108 - off), t(160)), fill=(222, 190, 126, 34), width=max(1, t(0.9)))
    # central seal diamond
    cx, cy = 64, 86
    pts = [(cx, cy - 35), (cx + 29, cy), (cx, cy + 35), (cx - 29, cy)]
    d.polygon([(t(x), t(y)) for x, y in pts], fill=(9, 37, 34, 230), outline=(233, 198, 128, 230))
    inner = [(cx, cy - 27), (cx + 22, cy), (cx, cy + 27), (cx - 22, cy)]
    d.polygon([(t(x), t(y)) for x, y in inner], fill=(151, 31, 37, 255), outline=(244, 212, 144, 240))
    f = font(SERIF_VF, t(34), 900)
    d.text((t(cx), t(cy - 0.5)), '雀', font=f, fill=(250, 225, 168), anchor='mm')
    # small corner diamonds
    for (px, py) in ((29, 23), (99, 23), (29, 151), (99, 151)):
        d.polygon([(t(px), t(py - 4)), (t(px + 4), t(py)), (t(px), t(py + 4)), (t(px - 4), t(py))], fill=(235, 200, 128, 210))

def build_tiles():
    atlas = Image.new('RGBA', (ATLAS, ATLAS), (0, 0, 0, 0))
    for cell in range(38):
        row, col = divmod(cell, COLS)
        tile = make_tile(cell)
        atlas.alpha_composite(tile, (col * CW, row * CH))
    save_tga(atlas, 'tiles.tga')

# ---------------------------------------------------------------------------
# TABLE BACKGROUND 1024 x 704
# ---------------------------------------------------------------------------
def rounded_mask(size, radius):
    m = Image.new('L', size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return m

def build_table_bg():
    W, H = 1024, 704
    # felt gradient + noise at 1x, then upscale-draw ornaments at 2x? do everything at 2x for shapes
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    # outer shadow
    sh = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((4, 6, W - 3, H - 2), radius=22, fill=(0, 0, 0, 150))
    sh = sh.filter(ImageFilter.GaussianBlur(7))
    img.alpha_composite(sh)
    # wood frame
    wood = vgrad((W, H), (54, 39, 25, 255), (24, 17, 12, 255), radius=20)
    img.alpha_composite(wood)
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((1, 1, W - 2, H - 2), radius=20, outline=(166, 132, 80, 210), width=2)
    d.rounded_rectangle((6, 5, W - 7, H - 6), radius=16, outline=(10, 8, 6, 190), width=2)
    # felt area mask
    fx0, fy0, fx1, fy1 = 10, 10, W - 11, H - 11
    fw, fh = fx1 - fx0 + 1, fy1 - fy0 + 1
    yy, xx = np.mgrid[0:fh, 0:fw].astype(np.float32)
    cx, cy = fw * 0.5, fh * 0.50
    dist = np.sqrt(((xx - cx) / (fw * 0.62)) ** 2 + ((yy - cy) / (fh * 0.68)) ** 2)
    t = np.clip(dist, 0, 1.25) / 1.25
    c0 = np.array([29, 92, 79], dtype=np.float32)
    c1 = np.array([13, 57, 50], dtype=np.float32)
    c2 = np.array([6, 33, 31], dtype=np.float32)
    t1 = np.clip(t * 2, 0, 1)[..., None]; t2 = np.clip(t * 2 - 1, 0, 1)[..., None]
    felt = (c0 * (1 - t1) + c1 * t1) * (1 - t2) + c2 * t2
    # fine felt weave
    rng = np.random.default_rng(20261224)
    noise = rng.normal(0, 2.0, (fh, fw, 1)).astype(np.float32)
    weave = (np.sin(xx * 1.1) * np.sin(yy * 1.1) * 1.8)[..., None].astype(np.float32)
    felt = np.clip(felt + noise + weave, 0, 255)
    felt_img = Image.fromarray(np.dstack([felt.astype(np.uint8), np.full((fh, fw), 255, dtype=np.uint8)]), 'RGBA')
    fmask = rounded_mask((fw, fh), 13)
    img.paste(felt_img, (fx0, fy0), fmask)
    d = ImageDraw.Draw(img, 'RGBA')
    # inner shadow around felt
    d.rounded_rectangle((fx0, fy0, fx1, fy1), radius=13, outline=(3, 17, 15, 220), width=3)
    d.rounded_rectangle((fx0 + 2, fy0 + 2, fx1 - 2, fy1 - 2), radius=12, outline=(196, 160, 98, 85), width=1)
    # gold line inset
    d.rounded_rectangle((23, 23, W - 24, H - 24), radius=10, outline=(206, 170, 102, 92), width=1)
    # corner ornaments
    def corner(cx, cy, sx, sy):
        for k, alpha in ((0, 185), (9, 120)):
            x = cx + sx * k; y = cy + sy * k
            d.line((x, y, x + sx * 34, y), fill=(230, 196, 128, alpha), width=1)
            d.line((x, y, x, y + sy * 34), fill=(230, 196, 128, alpha), width=1)
        # small diamond
        px, py = cx + sx * 42, cy + sy * 42
        d.polygon([(px, py - 5), (px + 5, py), (px, py + 5), (px - 5, py)], fill=(230, 196, 128, 190))
        d.line((px - 9, py, px + 9, py), fill=(230, 196, 128, 120), width=1)
        d.line((px, py - 9, px, py + 9), fill=(230, 196, 128, 120), width=1)
    corner(34, 34, 1, 1); corner(W - 35, 34, -1, 1); corner(34, H - 35, 1, -1); corner(W - 35, H - 35, -1, -1)
    # header strip
    hd = Image.new('RGBA', (W - 48, 40), (0, 0, 0, 0))
    hgrad = vgrad((W - 48, 40), (7, 31, 28, 195), (5, 22, 20, 170), radius=9)
    hd.alpha_composite(hgrad)
    img.alpha_composite(hd, (24, 14))
    d = ImageDraw.Draw(img, 'RGBA')
    d.line((36, 53, W - 36, 53), fill=(206, 170, 102, 90), width=1)
    # centre medallion
    mcx, mcy, mr = 512, 352, 88
    # outer glow
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((mcx - mr - 12, mcy - mr - 12, mcx + mr + 12, mcy + mr + 12), fill=(0, 0, 0, 95))
    glow = glow.filter(ImageFilter.GaussianBlur(9))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img, 'RGBA')
    d.ellipse((mcx - mr, mcy - mr, mcx + mr, mcy + mr), fill=(7, 33, 30, 236), outline=(214, 178, 108, 220), width=2)
    d.ellipse((mcx - mr + 7, mcy - mr + 7, mcx + mr - 7, mcy + mr - 7), outline=(214, 178, 108, 95), width=1)
    d.ellipse((mcx - mr + 14, mcy - mr + 14, mcx + mr - 14, mcy + mr - 14), outline=(214, 178, 108, 40), width=1)
    # compass points around medallion
    for i in range(8):
        ang = i * math.pi / 4 - math.pi / 2
        rr = mr - (9 if i % 2 else 5)
        px, py = mcx + math.cos(ang) * rr, mcy + math.sin(ang) * rr
        s = 5 if i % 2 == 0 else 3.5
        d.polygon([(px, py - s), (px + s, py), (px, py + s), (px - s, py)], fill=(230, 196, 128, 200 if i % 2 == 0 else 130))
    # soft radial rays inside medallion
    for i in range(16):
        ang = i * math.pi / 8
        d.line((mcx, mcy, mcx + math.cos(ang) * (mr - 20), mcy + math.sin(ang) * (mr - 20)), fill=(217, 181, 113, 20), width=1)
    save_tga(img, 'table_bg.tga')

# ---------------------------------------------------------------------------
# PANELS & BUTTONS
# ---------------------------------------------------------------------------
def draw_glass_panel(w, h, radius=20, tint=(7, 28, 26), alpha=242, name='panel.tga'):
    S2 = 2
    W, H = w * S2, h * S2
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    # shadow
    sh = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((10, 14, W - 10, H - 6), radius=radius * S2, fill=(0, 0, 0, 150))
    sh = sh.filter(ImageFilter.GaussianBlur(10 * S2))
    img.alpha_composite(sh)
    grad = vgrad((W - 24, H - 24), (tint[0] + 9, tint[1] + 16, tint[2] + 13, alpha), (tint[0], tint[1], tint[2], alpha), radius=radius * S2)
    img.alpha_composite(grad, (12, 12))
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((12, 12, W - 13, H - 13), radius=radius * S2, outline=(190, 155, 92, 215), width=2 * S2)
    d.rounded_rectangle((12 + 7 * S2, 12 + 7 * S2, W - 13 - 7 * S2, H - 13 - 7 * S2), radius=radius * S2 - 5 * S2, outline=(222, 188, 122, 55), width=S2)
    # corner ornaments
    for (cx, cy, sx, sy) in ((32, 32, 1, 1), (W - 33, 32, -1, 1), (32, H - 33, 1, -1), (W - 33, H - 33, -1, -1)):
        for k, a in ((0, 200), (7 * S2, 120)):
            x = cx + sx * k; y = cy + sy * k
            d.line((x, y, x + sx * 26 * S2, y), fill=(235, 202, 134, a), width=S2)
            d.line((x, y, x, y + sy * 26 * S2), fill=(235, 202, 134, a), width=S2)
        px, py = cx + sx * 34 * S2, cy + sy * 34 * S2
        r = 4 * S2
        d.polygon([(px, py - r), (px + r, py), (px, py + r), (px - r, py)], fill=(235, 202, 134, 195))
    out = img.resize((w, h), Image.LANCZOS)
    save_tga(out, name)
    return out

def build_panels():
    draw_glass_panel(760, 560, radius=20, name='result_bg.tga')
    draw_glass_panel(840, 590, radius=22, tint=(6, 29, 27), alpha=246, name='lobby_bg.tga')
    # small rounded button plate for the minimap/icon? generic flat image
    draw_glass_panel(256, 64, radius=10, tint=(8, 32, 29), alpha=235, name='btn_dark.tga')

def make_button(name, top, bottom, border, glow=None, hover=False):
    W, H, S2 = 256, 64, 2
    w, h = W * S2, H * S2
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    # shadow
    sh = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((6, 9, w - 7, h - 3), radius=18, fill=(0, 0, 0, 120))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(5)))
    grad = vgrad((w - 10, h - 10), top, bottom, radius=15)
    img.alpha_composite(grad, (5, 4))
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((5, 4, w - 6, h - 7), radius=15, outline=border, width=4)
    if hover:
        d.rounded_rectangle((11, 9, w - 12, h - 13), radius=11, outline=(255, 241, 205, 95), width=2)
    d.line((22, 13, w - 23, 13), fill=(255, 255, 255, 60 if not hover else 90), width=3)
    out = img.resize((W, H), Image.LANCZOS)
    save_tga(out, name)

def build_buttons():
    make_button('btn_gold.tga', (241, 214, 150, 255), (184, 137, 74, 255), (250, 228, 175, 240))
    make_button('btn_gold_hover.tga', (255, 234, 178, 255), (211, 164, 92, 255), (255, 244, 208, 255), hover=True)
    make_button('btn_green.tga', (38, 128, 105, 255), (12, 66, 58, 255), (216, 180, 112, 235))
    make_button('btn_green_hover.tga', (52, 156, 128, 255), (18, 86, 74, 255), (250, 216, 146, 255), hover=True)
    make_button('btn_red.tga', (170, 47, 52, 255), (105, 23, 31, 255), (236, 198, 126, 235))
    make_button('btn_red_hover.tga', (202, 64, 64, 255), (132, 32, 39, 255), (255, 224, 160, 255), hover=True)
    make_button('btn_dark.tga', (22, 60, 54, 255), (7, 26, 24, 255), (190, 155, 92, 235))
    make_button('btn_dark_hover.tga', (34, 82, 73, 255), (12, 38, 35, 255), (244, 212, 144, 250), hover=True)

def make_big_button(name, top, bottom, border, hover=False):
    """Larger 2:1 button skin for the floating action dock (192x96 TGA)."""
    W, H, S2 = 192, 96, 2
    w, h = W * S2, H * S2
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    sh = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((8, 12, w - 8, h - 4), radius=30, fill=(0, 0, 0, 130))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(8)))
    grad = vgrad((w - 20, h - 18), top, bottom, radius=24)
    img.alpha_composite(grad, (10, 7))
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((10, 7, w - 11, h - 12), radius=24, outline=border, width=5)
    if hover:
        d.rounded_rectangle((18, 15, w - 19, h - 21), radius=18, outline=(255, 242, 205, 110), width=3)
    d.line((34, 21, w - 35, 21), fill=(255, 255, 255, 70 if not hover else 105), width=4)
    out = img.resize((W, H), Image.LANCZOS)
    save_tga(out, name)

def build_big_buttons():
    make_big_button('btn_big_gold.tga', (247, 220, 156, 255), (190, 140, 72, 255), (252, 232, 182, 245))
    make_big_button('btn_big_gold_hover.tga', (255, 240, 190, 255), (218, 170, 94, 255), (255, 248, 214, 255), hover=True)
    make_big_button('btn_big_green.tga', (40, 140, 114, 255), (11, 68, 58, 255), (228, 194, 124, 240))
    make_big_button('btn_big_green_hover.tga', (54, 172, 140, 255), (18, 90, 76, 255), (255, 224, 156, 255), hover=True)
    make_big_button('btn_big_dark.tga', (22, 62, 55, 255), (7, 26, 24, 255), (202, 168, 104, 240))
    make_big_button('btn_big_dark_hover.tga', (36, 88, 78, 255), (12, 40, 36, 255), (250, 220, 152, 255), hover=True)

def build_action_dock():
    """Wide rounded translucent panel behind the floating action buttons (1008x88 TGA)."""
    W, H, S2 = 1008, 88, 2
    w, h = W * S2, H * S2
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    sh = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((10, 12, w - 10, h - 2), radius=20, fill=(0, 0, 0, 150))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(7)))
    grad = vgrad((w - 16, h - 14), (12, 42, 37, 244), (4, 20, 18, 250), radius=17)
    img.alpha_composite(grad, (8, 5))
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((8, 5, w - 9, h - 10), radius=17, outline=(226, 190, 122, 205), width=3)
    d.rounded_rectangle((15, 11, w - 16, h - 17), radius=12, outline=(255, 232, 170, 45), width=2)
    d.line((42, 14, w - 43, 14), fill=(255, 235, 180, 70), width=2)
    out = img.resize((W, H), Image.LANCZOS)
    save_tga(out, 'action_dock.tga')
    out.save(os.path.join(ROOT, 'docs', '_action_dock_check.png'))

# ---------------------------------------------------------------------------
# LOGO, ICON
# ---------------------------------------------------------------------------
def build_logo():
    W, H, S2 = 512, 128, 3
    img = Image.new('RGBA', (W * S2, H * S2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, 'RGBA')
    f_main = font(SERIF_VF, 74 * S2, 900)
    f_sub = font(SANS_VF, 14 * S2, 500)
    f_seal = font(SERIF_VF, 21 * S2, 900)
    text = '雀友日麻'
    x = 12 * S2; y = 6 * S2
    # shadow
    d.text((x + 3 * S2, y + 4 * S2), text, font=f_main, fill=(0, 0, 0, 150))
    # gold main
    d.text((x, y), text, font=f_main, fill=(238, 204, 132, 255))
    # subtle top highlight by redrawing shifted 1px lighter? skip
    # seal
    sx, sy, sw, sh = 330 * S2, 17 * S2, 54 * S2, 62 * S2
    d.rounded_rectangle((sx + 3 * S2, sy + 4 * S2, sx + sw + 3 * S2, sy + sh + 4 * S2), radius=8 * S2, fill=(0, 0, 0, 110))
    d.rounded_rectangle((sx, sy, sx + sw, sy + sh), radius=8 * S2, fill=(165, 33, 39, 255), outline=(244, 214, 150, 235), width=2 * S2)
    d.rounded_rectangle((sx + 5 * S2, sy + 5 * S2, sx + sw - 5 * S2, sy + sh - 5 * S2), radius=5 * S2, outline=(244, 214, 150, 110), width=S2)
    d.text((sx + sw / 2, sy + 17 * S2), '立', font=f_seal, fill=(253, 236, 196), anchor='mm')
    d.text((sx + sw / 2, sy + 40 * S2), '直', font=f_seal, fill=(253, 236, 196), anchor='mm')
    # decorative side line + tag
    d.line((404 * S2, 36 * S2, 500 * S2, 36 * S2), fill=(218, 184, 116, 160), width=S2)
    f_tag = font(SANS_VF, 13 * S2, 500)
    d.text((452 * S2, 36 * S2), '日麻', font=f_tag, fill=(228, 199, 139, 230), anchor='mm')
    d.line((404 * S2, 58 * S2, 476 * S2, 58 * S2), fill=(218, 184, 116, 90), width=S2)
    d.ellipse((486 * S2, 52 * S2, 498 * S2, 64 * S2), fill=(165, 33, 39, 230))
    # subtitle with letter spacing
    sub = 'R I I C H I   T A B L E   ·   好友桌游'
    d.text((16 * S2, 94 * S2), sub, font=f_sub, fill=(214, 191, 148, 225))
    out = img.resize((W, H), Image.LANCZOS)
    save_tga(out, 'logo.tga')
    save_png(out, 'logo.png')

def build_icon():
    W = H = 64; S2 = 4
    img = Image.new('RGBA', (W * S2, H * S2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, 'RGBA')
    # rounded square gradient
    grad = vgrad((56 * S2, 56 * S2), (31, 103, 87, 255), (8, 42, 38, 255), radius=13 * S2)
    img.alpha_composite(grad, (4 * S2, 4 * S2))
    d.rounded_rectangle((4 * S2, 4 * S2, 60 * S2 - 1, 60 * S2 - 1), radius=13 * S2, outline=(226, 191, 121, 255), width=2 * S2)
    d.rounded_rectangle((8 * S2, 8 * S2, 56 * S2 - 1, 56 * S2 - 1), radius=9 * S2, outline=(226, 191, 121, 90), width=S2)
    # red seal circle
    d.ellipse((14 * S2, 14 * S2, 50 * S2, 50 * S2), fill=(154, 31, 37, 255), outline=(247, 219, 157, 240), width=2 * S2)
    f = font(SERIF_VF, 30 * S2, 900)
    d.text((32 * S2, 31 * S2), '雀', font=f, fill=(250, 228, 174), anchor='mm')
    # corner dots
    for (x, y) in ((10, 10), (54, 10), (10, 54), (54, 54)):
        d.ellipse(((x - 1.6) * S2, (y - 1.6) * S2, (x + 1.6) * S2, (y + 1.6) * S2), fill=(239, 207, 142, 230))
    out = img.resize((W, H), Image.LANCZOS)
    save_tga(out, 'icon.tga')
    save_png(out, 'icon.png')

def build_dora_badge():
    """Gold coin-style '宝' corner badge overlaid on every tile that counts as a dora."""
    W = 96; S = 4; size = W * S
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, 'RGBA')
    # soft drop shadow, dark rim and gold coin face
    d.ellipse((5 * S, 7 * S, size - 4 * S, size - 2 * S), fill=(0, 0, 0, 110))
    d.ellipse((3 * S, 3 * S, size - 4 * S, size - 4 * S), fill=(86, 34, 10, 255), outline=(44, 16, 4, 255), width=2 * S)
    inner = size - 14 * S
    grad = vgrad((inner, inner), (255, 234, 150, 255), (238, 154, 40, 255), radius=inner // 2)
    img.alpha_composite(grad, (7 * S, 6 * S))
    d2 = ImageDraw.Draw(img, 'RGBA')
    d2.ellipse((7 * S, 6 * S, size - 7 * S, size - 8 * S), outline=(255, 247, 208, 235), width=S)
    f = font(SERIF_VF, 57 * S, 900)
    d2.text((size / 2 - 0.5 * S, size / 2 - 1 * S), '宝', font=f, fill=(118, 20, 18, 255), anchor='mm')
    out = img.resize((W, W), Image.LANCZOS)
    save_tga(out, 'dora_badge.tga')
    out.save(os.path.join(ROOT, 'docs', '_dora_badge_check.png'))
    print('wrote dora_badge.tga', out.size)

def build_action_dock_compact():
    """Compact right-blank dock (250x84 TGA) used when one or two big buttons/cards fit."""
    W, H, S2 = 250, 84, 4
    w, h = W * S2, H * S2
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    sh = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((10, 12, w - 10, h - 2), radius=20, fill=(0, 0, 0, 150))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(7)))
    grad = vgrad((w - 16, h - 14), (12, 42, 37, 244), (4, 20, 18, 250), radius=17)
    img.alpha_composite(grad, (8, 5))
    d = ImageDraw.Draw(img, 'RGBA')
    d.rounded_rectangle((8, 5, w - 9, h - 10), radius=17, outline=(226, 190, 122, 205), width=3)
    d.rounded_rectangle((15, 11, w - 16, h - 17), radius=12, outline=(255, 232, 170, 45), width=2)
    out = img.resize((W, H), Image.LANCZOS)
    save_tga(out, 'action_dock_compact.tga')
    out.save(os.path.join(ROOT, 'docs', '_action_dock_compact_check.png'))

if __name__ == '__main__':
    # The original hand-drawn tiles (build_tiles, legacy atlas layout) are intentionally NOT
    # generated any more: RiichiTable/Media/tiles.tga comes from the user's tile art via
    # import_user_assets.py. Run that script after this one.
    build_table_bg()
    build_panels()
    build_buttons()
    build_big_buttons()
    build_logo()
    build_icon()
    build_dora_badge()
    build_action_dock()
    build_action_dock_compact()
    print('Done. Now run tools/import_user_assets.py to install the user tile / table / stick art.')
