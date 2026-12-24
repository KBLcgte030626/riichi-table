#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Import the user-provided tile / table / riichi-stick art into RiichiTable.

Sources live in art-source/user/ (copied from the user-provided 麻将插件 folder on the desktop).
Outputs:
  RiichiTable/Media/tiles.tga        8x5 atlas, 120x160 cells (34 tiles + back + 3 derived red fives)
  After rebuilding tiles.tga, run tools/build_river_atlas.py to refresh Media/tiles_river.tga (rotated landscape cells for side rivers).
  RiichiTable/Media/riichi_100.tga   user-supplied 100-point stick, resized
  RiichiTable/Media/riichi_1000.tga  user-supplied 1000-point stick, resized
  RiichiTable/Media/table_preview.tga user-supplied clean table, resized for the lobby illustration
Run after tools/generate_assets.py. Requires Pillow.
"""
import os, sys, colorsys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "_pydeps"))
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art-source", "user")
MEDIA = os.path.join(ROOT, "RiichiTable", "Media")
DERIVED = os.path.join(ROOT, "art-source", "derived")
os.makedirs(MEDIA, exist_ok=True)
os.makedirs(DERIVED, exist_ok=True)
SERIF = "/mnt/c/Windows/Fonts/NotoSerifSC-VF.ttf"

def save_tga(img, name, folder=MEDIA):
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    out = bytearray()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            out += bytes((b, g, r, a))
    hdr = bytes((0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0)) + w.to_bytes(2, "little") + h.to_bytes(2, "little") + bytes((32, 0x28))
    with open(os.path.join(folder, name), "wb") as f:
        f.write(hdr); f.write(out)
    print("wrote", name, img.size)

# ---------------------------------------------------------------------------
# Readability pass for the user-supplied tile faces: keep the original art,
# but bolden every ink stroke by ~2 source pixels and enlarge the face artwork
# by ~15% (crop the inner face, then put the untouched original rounded border
# back on top).  The source PNGs stay unchanged; only the imported atlas changes.
# ---------------------------------------------------------------------------
def _bolden_tile(im, radius=2, core_th=110.0, face_allow=55.0):
    arr = np.array(im.convert("RGBA")).astype(np.float32)
    rgb = arr[:, :, :3].copy(); a = arr[:, :, 3]
    H, W = a.shape
    Y, X = np.mgrid[0:H, 0:W]
    interior = (X > 20) & (X < W - 20) & (Y > 20) & (Y < H - 20)
    face = np.array([249.0, 245.0, 234.0], dtype=np.float32)
    dist = np.abs(rgb - face).max(axis=2)
    solid = interior & (a > 220) & (dist > core_th)
    out = rgb.copy(); src = rgb.copy(); filled = solid.copy()
    for _ in range(radius):
        nf = filled.copy()
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)]:
            ys = slice(max(0, dy), H + min(0, dy)); xs = slice(max(0, dx), W + min(0, dx))
            yt = slice(max(0, -dy), H + min(0, -dy)); xt = slice(max(0, -dx), W + min(0, -dx))
            nb = filled[ys, xs]
            allow = (~nf[yt, xt]) & (~filled[yt, xt]) & nb & (dist[yt, xt] < face_allow) & interior[yt, xt]
            if allow.any():
                dst = out[yt, xt]; n = src[ys, xs]
                dst[allow] = n[allow]; out[yt, xt] = dst
                nf[yt, xt] |= allow
        filled = nf
    res = np.concatenate([np.clip(out, 0, 255), arr[:, :, 3:4]], axis=2).astype(np.uint8)
    return Image.fromarray(res, "RGBA")

def enhance_tile(im, crop=16, radius=2, ring_inset=13):
    """Bolder strokes + ~15% larger artwork; original rounded frame preserved."""
    im = im.convert("RGBA"); W, H = im.size
    bold = _bolden_tile(im, radius=radius)
    zoom = bold.crop((crop, crop, W - crop, H - crop)).resize((W, H), Image.LANCZOS)
    m = Image.new("L", (W, H), 255)
    ImageDraw.Draw(m).rounded_rectangle((ring_inset, ring_inset, W - 1 - ring_inset, H - 1 - ring_inset), radius=24, fill=0)
    m = m.filter(ImageFilter.GaussianBlur(0.8))
    ring = im.copy()
    keep = np.array(ring.getchannel("A")).astype(np.float32) * np.array(m).astype(np.float32) / 255.0
    ring.putalpha(Image.fromarray(keep.astype(np.uint8), "L"))
    return Image.alpha_composite(zoom, ring)

def make_red_five(src_path, mode):
    if isinstance(src_path, Image.Image):
        im = src_path.convert("RGBA")
    else:
        im = Image.open(src_path).convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 8:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            hue = hh * 360.0
            if mode == "man":
                # navy numeral -> crimson; the existing red 萬 stays red
                if 175 <= hue <= 285 and ss > 0.12:
                    nh, ns, nv = 0.992, min(1.0, max(0.70, ss * 1.15 + 0.18)), min(1.0, vv * 1.03)
                    nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
                    px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
            else:
                # all coloured inks become red / vermilion; keep lightness/outline structure
                if ss > 0.18 and vv > 0.12:
                    if hue >= 75 and hue <= 285:
                        nh = 0.992 if hue > 150 else 0.022
                        ns = min(1.0, max(0.68, ss * 1.05 + 0.16))
                        nv = min(1.0, vv * 1.04)
                        nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
                        px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
                    elif (hue < 30 or hue > 330) and ss > 0.3:
                        # red ink: slightly enrich so it matches the new reds
                        ns = min(1.0, ss * 1.04 + 0.06)
                        nr, ng, nb = colorsys.hsv_to_rgb(hh, ns, min(1.0, vv * 1.04))
                        px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    # small 赤 seal at top-right (drawn after recolour so it stays crisp)
    d = ImageDraw.Draw(im, "RGBA")
    bx0, by0, bx1, by1 = 180, 12, 232, 48
    d.rounded_rectangle((bx0 + 2, by0 + 2, bx1 + 2, by1 + 2), radius=9, fill=(0, 0, 0, 80))
    d.rounded_rectangle((bx0, by0, bx1, by1), radius=9, fill=(168, 28, 34, 248), outline=(246, 216, 150, 240), width=2)
    f = ImageFont.truetype(SERIF, 25)
    try:
        f.set_variation_by_axes([900])
    except Exception:
        pass
    d.text(((bx0 + bx1) / 2, (by0 + by1) / 2 - 1), "赤", font=f, fill=(255, 243, 212, 255), anchor="mm")
    return im

def build_atlas():
    files = []
    for n in range(1, 10):
        files.append("wan_%d.png" % n)
    for n in range(1, 10):
        files.append("bing_%d.png" % n)
    for n in range(1, 10):
        files.append("tiao_%d.png" % n)
    files += ["dong.png", "nan.png", "xi.png", "bei.png", "bai.png", "fa.png", "zhong.png"]
    files += ["back.png"]
    assert len(files) == 35  # 34 tile faces followed by the tile back
    cells = []
    for name in files:
        im = Image.open(os.path.join(SRC, "tiles", name)).convert("RGBA")
        if name != "back.png":
            im = enhance_tile(im)
        cells.append(im.resize((120, 160), Image.LANCZOS))
    # red fives derived from user-supplied 5s
    red_specs = [("wan_5.png", "man", "red_wan_5.png"), ("bing_5.png", "pin", "red_bing_5.png"), ("tiao_5.png", "sou", "red_tiao_5.png")]
    for src, mode, outname in red_specs:
        base = enhance_tile(Image.open(os.path.join(SRC, "tiles", src)).convert("RGBA"))
        red = make_red_five(base, mode)
        red.save(os.path.join(DERIVED, outname))
        cells.append(red.resize((120, 160), Image.LANCZOS))
    assert len(cells) == 38  # atlas cells: 0..33 normal tiles, 34 back, 35..37 red fives (5m,5p,5s)
    atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    for idx, cell in enumerate(cells):
        row, col = divmod(idx, 8)
        atlas.alpha_composite(cell, (col * 120, row * 160))
    save_tga(atlas, "tiles.tga")
    # contact sheet for docs
    bg = Image.new("RGBA", atlas.size, (16, 52, 46, 255))
    bg.alpha_composite(atlas)
    bg.crop((0, 0, 960, 800)).save(os.path.join(ROOT, "docs", "_tiles_user_check.png"))

def build_misc():
    for src, dst, size in (("riichi_stick_100.png", "riichi_100.tga", (160, 41)), ("riichi_stick_1000.png", "riichi_1000.tga", (160, 41))):
        im = Image.open(os.path.join(SRC, "table", src)).convert("RGBA")
        save_tga(im.resize(size, Image.LANCZOS), dst)
    t = Image.open(os.path.join(SRC, "table", "riichi_table_clean.png")).convert("RGBA")
    save_tga(t.resize((380, 380), Image.LANCZOS), "table_preview.tga")

if __name__ == "__main__":
    build_atlas()
    build_misc()
    print("Imported user-provided art.")
