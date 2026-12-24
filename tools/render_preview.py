#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Render a captured mock-WoW scene (JSON) to a PNG preview.

Usage: python3 tools/render_preview.py preview/out/table.json docs/preview-table.png
"""
import os, sys, json, re, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "_pydeps"))
from PIL import Image, ImageDraw, ImageFont, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "RiichiTable", "Media")
FONTS = {
    "regular": os.path.join(MEDIA, "fonts", "RiichiSans-Regular.ttf"),
    "bold": os.path.join(MEDIA, "fonts", "RiichiSans-Bold.ttf"),
}
S = 2  # output supersampling relative to 1024x704 UI coordinates
_fontCache = {}
_imgCache = {}

def get_font(key, size):
    k = (key, size)
    if k not in _fontCache:
        _fontCache[k] = ImageFont.truetype(FONTS.get(key, FONTS["regular"]), size=size)
    return _fontCache[k]

def get_img(path):
    if path not in _imgCache:
        _imgCache[path] = Image.open(path).convert("RGBA")
    return _imgCache[path]

def col(c, alpha=1.0):
    r, g, b = c[0], c[1], c[2]
    a = c[3] if len(c) > 3 else 1.0
    return (max(0, min(255, int(round(r * 255)))), max(0, min(255, int(round(g * 255)))), max(0, min(255, int(round(b * 255)))), max(0, min(255, int(round(a * alpha * 255)))))

def wrap_paragraph(par, font, maxw):
    if maxw <= 0:
        return [par]
    lines, cur = [], ""
    for ch in par:
        if ch == "\r":
            continue
        trial = cur + ch
        if cur and font.getlength(trial) > maxw:
            lines.append(cur)
            cur = ch
        else:
            cur = trial
    lines.append(cur)
    return lines

def draw_text(canvas, rec):
    size = max(6, int(round(rec["fontSize"] * S)))
    font = get_font(rec.get("font", "regular"), size)
    w = rec["w"] * S
    h = rec["h"] * S
    x0 = rec["x"] * S
    y0 = rec["y"] * S
    alpha = rec.get("alpha", 1.0)
    color = rec.get("color", [1, 1, 1, 1])
    rgba = col(color, alpha)
    lines = []
    for par in str(rec.get("text", "")).split("\n"):
        if rec.get("wrap"):
            lines.extend(wrap_paragraph(par, font, w - 2))
        else:
            lines.append(par)
    line_h = int(round(rec["fontSize"] * S * 1.36))
    block_h = max(1, len(lines)) * line_h
    jv = rec.get("justifyV", "TOP")
    if jv == "MIDDLE":
        ty = y0 + (h - block_h) / 2
    elif jv == "BOTTOM":
        ty = y0 + h - block_h
    else:
        ty = y0
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i, line in enumerate(lines):
        lw = font.getlength(line)
        jh = rec.get("justifyH", "LEFT")
        if jh == "CENTER":
            tx = x0 + (w - lw) / 2
        elif jh == "RIGHT":
            tx = x0 + w - lw - 1
        else:
            tx = x0 + 1
        yy = ty + i * line_h
        # WoW-style subtle shadow
        sh = (0, 0, 0, int(150 * alpha))
        d.text((tx + 2, yy + 2), line, font=font, fill=sh)
        d.text((tx, yy), line, font=font, fill=rgba)
    canvas.alpha_composite(layer)

def draw_texture(canvas, rec):
    x = int(round(rec["x"] * S)); y = int(round(rec["y"] * S))
    w = max(1, int(round(rec["w"] * S))); h = max(1, int(round(rec["h"] * S)))
    if "fill" in rec:
        layer = Image.new("RGBA", (w, h), col(rec["fill"]))
        canvas.alpha_composite(layer, (x, y))
        return
    path = rec.get("file", "")
    name = re.split(r"[\\/]", path)[-1]
    if not name:
        return
    fp = os.path.join(MEDIA, name)
    if not os.path.exists(fp):
        return
    im = get_img(fp)
    coords = rec.get("coords") or [0, 1, 0, 1]
    if coords != [0, 1, 0, 1] or im.size != (w, h):
        iw, ih = im.size
        box = (coords[0] * iw, coords[2] * ih, coords[1] * iw, coords[3] * ih)
        im = im.crop(tuple(int(round(v)) for v in box))
        im = im.resize((w, h), Image.LANCZOS)
    else:
        im = im.resize((w, h), Image.LANCZOS)
    tint = rec.get("tint", [1, 1, 1, 1])
    if rec.get("desat"):
        im = ImageEnhance.Color(im).enhance(0.0)
    if tint != [1, 1, 1, 1]:
        r, g, b, a = im.split()
        r = r.point(lambda v, k=tint[0]: max(0, min(255, int(v * k))))
        g = g.point(lambda v, k=tint[1]: max(0, min(255, int(v * k))))
        b = b.point(lambda v, k=tint[2]: max(0, min(255, int(v * k))))
        a = a.point(lambda v, k=tint[3]: max(0, min(255, int(v * k))))
        im = Image.merge("RGBA", (r, g, b, a))
    canvas.alpha_composite(im, (x, y))

def render(scene_path, out_path):
    data = json.load(open(scene_path, encoding="utf-8"))
    W, H = data["width"] * S, data["height"] * S
    canvas = Image.new("RGBA", (W, H), (8, 20, 18, 255))
    for rec in data["items"]:
        if rec["kind"] == "texture":
            draw_texture(canvas, rec)
        elif rec["kind"] == "fontstring":
            draw_text(canvas, rec)
    # Trim/scale final output: keep 2x for crisp reading
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    canvas.convert("RGB").save(out_path, "PNG", optimize=True)
    print("rendered", out_path, canvas.size)

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("usage: render_preview.py scene.json out.png")
        sys.exit(1)
    render(sys.argv[1], sys.argv[2])
