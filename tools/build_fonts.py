#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build compact static Chinese UI fonts (Regular/Medium + Bold) from Noto Sans SC (OFL).

The subset contains every character used by the addon's Lua UI plus all GB2312 characters,
so player names and chat-facing labels render in WoW regardless of the client locale.
"""
import os, sys, glob
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "_pydeps"))
from fontTools.ttLib import TTFont
from fontTools import subset
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = "/mnt/c/Windows/Fonts/NotoSansSC-VF.ttf"
OUT = os.path.join(ROOT, "RiichiTable", "Media", "fonts")
os.makedirs(OUT, exist_ok=True)

chars = set(chr(cp) for cp in range(0x20, 0x7f))
# UI characters from all Lua sources
for path in glob.glob(os.path.join(ROOT, "RiichiTable", "**", "*.lua"), recursive=True):
    text = open(path, encoding="utf-8").read()
    for ch in text:
        if ord(ch) >= 0xA0:
            chars.add(ch)
# common punctuation and symbols
for ch in "，。！？：；、（）「」『』《》【】〈〉·—…×÷←→↑↓●○★☆✓✕–−＋＝％～｜“”‘’":
    chars.add(ch)
# GB2312 full set (level 1 + level 2, punctuation, fullwidth forms)
for hi in range(0xA1, 0xF8):
    for lo in range(0xA1, 0xFF):
        try:
            chars.add(bytes((hi, lo)).decode("gb2312"))
        except Exception:
            pass
# extra symbols occasionally produced by formatting
for ch in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz":
    chars.add(ch)
chars = sorted(c for c in chars if c != "\x00")
print("glyph targets:", len(chars))

for weight, outname in ((500, "RiichiSans-Regular.ttf"), (700, "RiichiSans-Bold.ttf")):
    font = TTFont(SRC)
    instantiateVariableFont(font, {"wght": weight}, inplace=True, updateFontNames=False)
    opts = subset.Options()
    opts.name_IDs = ["*"]
    opts.name_legacy = True
    opts.name_languages = ["*"]
    opts.notdef_outline = True
    opts.recommended_glyphs = True
    opts.layout_features = ["kern", "mark", "mkmk", "ccmp", "locl"]
    ss = subset.Subsetter(options=opts)
    ss.populate(unicodes=[ord(c) for c in chars])
    ss.subset(font)
    out = os.path.join(OUT, outname)
    font.save(out)
    print("wrote", outname, os.path.getsize(out), "bytes")
