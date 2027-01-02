#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build Mahjong Soul-style table pieces from the user-provided table material."""
import os, colorsys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'art-source', 'user', 'table')
MEDIA = os.path.join(ROOT, 'RiichiTable', 'Media')

def save_tga(img, name):
    img = img.convert('RGBA'); w, h = img.size; px = img.load(); out = bytearray()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]; out += bytes((b, g, r, a))
    hdr = bytes((0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0)) + w.to_bytes(2, 'little') + h.to_bytes(2, 'little') + bytes((32, 0x28))
    with open(os.path.join(MEDIA, name), 'wb') as f: f.write(hdr); f.write(out)
    print('wrote', name, img.size)

def build_table():
    clean = Image.open(os.path.join(SRC, 'riichi_table_clean.png')).convert('RGBA')
    table = clean.resize((704, 704), Image.LANCZOS)
    canvas = Image.new('RGBA', (1024, 704), (10, 13, 18, 255))
    # subtle vignette / shadow in the side margins
    shade = Image.new('RGBA', (1024, 704), (0, 0, 0, 0)); d = ImageDraw.Draw(shade)
    for i in range(24):
        a = int(110 * (1 - i / 24.0) ** 2)
        d.rectangle((160 - i, 0, 160 + 12, 704), fill=(0, 0, 0, a))
        d.rectangle((864 - 12, 0, 864 + i, 704), fill=(0, 0, 0, a))
    canvas.alpha_composite(shade)
    canvas.alpha_composite(table, (160, 0))
    save_tga(canvas, 'table_soul.tga')

def build_dora_panel():
    im = Image.new('RGBA', (250, 100), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle((1, 1, 249, 99), radius=16, fill=(12, 23, 44, 238), outline=(187, 153, 86, 235), width=2)
    d.rounded_rectangle((5, 5, 245, 95), radius=13, outline=(255, 230, 165, 35), width=1)
    save_tga(im, 'dora_panel.tga')

def build_dora_slot():
    src = Image.open(os.path.join(ROOT, 'art-source', 'user', 'tiles', 'back.png')).convert('RGBA')
    w, h = src.size; px = src.load(); out = src.copy(); po = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 8: continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            # preserve the original panel shading, turn the green tile back warm orange
            lum = 0.22 + 0.78 * vv
            nr, ng, nb = colorsys.hsv_to_rgb(0.105, min(1.0, 0.72 + 0.22 * ss), min(1.0, lum * 1.18))
            po[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    out = out.resize((96, 128), Image.LANCZOS)
    save_tga(out, 'dora_slot.tga')

def build_sticks():
    for srcname, outname in (('riichi_stick_1000.png', 'riichi_1000_v.tga'), ('riichi_stick_100.png', 'riichi_100_v.tga')):
        im = Image.open(os.path.join(SRC, srcname)).convert('RGBA')
        # rotate the horizontal stick into a vertical one (red dot remains centred)
        v = im.rotate(90, expand=True).resize((41, 160), Image.LANCZOS)
        save_tga(v, outname)

def build_score_digits():
    """White digit glyphs rotated 90 degrees clockwise for the centre side scores.

    One cell = advance width 26 x line box height 52 before rotation; after
    clockwise rotation each cell is 52x26 and the glyphs read top-to-bottom
    when the cells are stacked. The runtime only needs to tint white glyphs
    with Texture:SetVertexColor, so it works without FontString rotation.
    """
    font = ImageFont.truetype(os.path.join(ROOT, 'RiichiTable', 'Media', 'fonts', 'RiichiSans-Bold.ttf'), 42)
    chars = '0123456789-'
    cell_w, cell_h = 26, 52
    cells = []
    for ch in chars:
        cell = Image.new('RGBA', (cell_w, cell_h), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        d.text((cell_w / 2, cell_h / 2), ch, font=font, fill=(255, 255, 255, 255), anchor='mm')
        # negative angle in Pillow = clockwise
        rot = cell.rotate(-90, expand=True, resample=Image.BICUBIC)
        assert rot.size == (cell_h, cell_w)
        cells.append(rot)
    atlas = Image.new('RGBA', (cell_h * len(cells), cell_w), (0, 0, 0, 0))
    for i, cell in enumerate(cells):
        atlas.alpha_composite(cell, (i * cell_h, 0))
    save_tga(atlas, 'score_digits.tga')

if __name__ == '__main__':
    build_table(); build_dora_panel(); build_dora_slot(); build_sticks(); build_score_digits()
