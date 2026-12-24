#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Derive 90-degree rotated tile cells for the sideways side rivers.

Reads RiichiTable/Media/tiles.tga (8x5 portrait cells, 120x160 source pixels,
cells 0..37) and writes RiichiTable/Media/tiles_river.tga:

  atlas 1024x512, 80x60 landscape cells, 6 columns x 7 rows per direction
  bank "cw"  at x=0..479    (left-side player: top of face points right)
  bank "ccw" at x=512..991  (right-side player: top of face points left)

Only the geometry/rotation changes; the source tile pixels are reused as-is
(other than the half-size downscale, still ~2x the 37x28 on-screen height).
Run from the project root:
    python3 tools/build_river_atlas.py
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "_pydeps"))
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "RiichiTable", "Media")
SRC_ATLAS = os.path.join(MEDIA, "tiles.tga")
OUT_ATLAS = os.path.join(MEDIA, "tiles_river.tga")

SRC_CELL_W, SRC_CELL_H, SRC_COLS = 120, 160, 8
CELL_W, CELL_H = 80, 60
COLS, ROWS = 6, 7
BANK_X = {"cw": 0, "ccw": 512}
ATLAS_W, ATLAS_H = 1024, 512
CELL_COUNT = 38  # 0..33 tiles, 34 back, 35..37 derived red fives

def save_tga(img, path):
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    out = bytearray()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            out += bytes((b, g, r, a))
    hdr = bytes((0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0)) + w.to_bytes(2, "little") + h.to_bytes(2, "little") + bytes((32, 0x28))
    with open(path, "wb") as f:
        f.write(hdr); f.write(out)

def main():
    src = Image.open(SRC_ATLAS).convert("RGBA")
    atlas = Image.new("RGBA", (ATLAS_W, ATLAS_H), (0, 0, 0, 0))
    for idx in range(CELL_COUNT):
        col, row = idx % SRC_COLS, idx // SRC_COLS
        cell = src.crop((col * SRC_CELL_W, row * SRC_CELL_H, (col + 1) * SRC_CELL_W, (row + 1) * SRC_CELL_H))
        # PIL rotate(+90) is counter-clockwise; top of the upright face moves left.
        ccw = cell.rotate(90, expand=True, resample=Image.BICUBIC).resize((CELL_W, CELL_H), Image.LANCZOS)
        cw = cell.rotate(-90, expand=True, resample=Image.BICUBIC).resize((CELL_W, CELL_H), Image.LANCZOS)
        dc, dr = idx % COLS, idx // COLS
        atlas.alpha_composite(cw, (BANK_X["cw"] + dc * CELL_W, dr * CELL_H))
        atlas.alpha_composite(ccw, (BANK_X["ccw"] + dc * CELL_W, dr * CELL_H))
    save_tga(atlas, OUT_ATLAS)
    print("wrote", os.path.relpath(OUT_ATLAS, ROOT), atlas.size, "cells", CELL_COUNT, "per bank")
    # Optional visual contact sheet for manual checks (not bundled).
    if "--sheet" in sys.argv:
        sheet = Image.new("RGBA", (BANK_X["ccw"] + COLS * CELL_W + 20, ROWS * CELL_H + 20), (16, 52, 46, 255))
        sheet.alpha_composite(atlas, (10, 10))
        sheet.resize((sheet.width * 2, sheet.height * 2), Image.LANCZOS).save("/tmp/river_atlas_check.png")
        print("contact sheet /tmp/river_atlas_check.png")

if __name__ == "__main__":
    main()
