#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Package the installable RiichiTable addon into dist/RiichiTable-1.0.0.zip.

Zip layout: top-level RiichiTable/ folder containing the TOC, Lua sources, Media
(TGA textures, fonts + OFL licence) and LICENSE.txt. Only runtime files are packed.
"""
import os, sys, re, zipfile, hashlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "RiichiTable")
DIST = os.path.join(ROOT, "dist")
m = re.search(r'NS\.VERSION\s*=\s*"([^"]+)"', open(os.path.join(ADDON, "Core", "Constants.lua"), encoding="utf-8").read())
assert m, "NS.VERSION not found"
VERSION = m.group(1)
OUT = os.path.join(DIST, "RiichiTable-%s.zip" % VERSION)
_toc = open(os.path.join(ADDON, "RiichiTable.toc"), encoding="utf-8").read()
assert _toc.splitlines()[0].startswith("## Interface: 16001,"), "TOC must list WoW Forever interface 16001 first"

# runtime files only; icon.png / logo.png are art sources for docs, not needed in-game
ALLOW_EXT = (".lua", ".toc", ".tga", ".ttf", ".txt", ".ogg", ".mp3")
SKIP_NAMES = {"icon.png", "logo.png"}

entries = []
for base, dirs, files in os.walk(ADDON):
    dirs.sort()
    for f in sorted(files):
        if f in SKIP_NAMES or not f.endswith(ALLOW_EXT):
            continue
        full = os.path.join(base, f)
        rel = os.path.relpath(full, ADDON).replace(os.sep, "/")
        entries.append((rel, full))
# TOC first, then alphabetical
entries.sort(key=lambda e: (0 if e[0] == "RiichiTable.toc" else 1, e[0]))
for need in ("RiichiTable.toc", "Bootstrap.lua", "UI/App.lua", "Media/tiles.tga", "Media/tiles_river.tga",
             "Media/fonts/RiichiSans-Regular.ttf", "Media/fonts/RiichiSans-Bold.ttf",
             "Media/fonts/OFL-NotoSansSC.txt", "LICENSE.txt",
             "Media/Sounds/tile_click.mp3", "Media/Sounds/countdown_tick.mp3", "Media/Sounds/CREDITS.txt",
             "Media/Sounds/VOICE_CREDITS.txt", "Media/Sounds/VOICEVOX_MODEL_TERMS.txt",
             "Media/Sounds/Voices/kurono_chi.ogg", "Media/Sounds/Voices/zundamon_tsumo.ogg"):
    if need not in [e[0] for e in entries]:
        raise SystemExit("missing required addon file: " + need)

os.makedirs(DIST, exist_ok=True)
if os.path.exists(OUT):
    os.remove(OUT)
with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for rel, full in entries:
        arc = "RiichiTable/" + rel
        zi = zipfile.ZipInfo(arc, date_time=(2026, 1, 1, 0, 0, 0))
        zi.compress_type = zipfile.ZIP_DEFLATED
        zi.external_attr = 0o644 << 16
        with open(full, "rb") as fh:
            z.writestr(zi, fh.read(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)

with zipfile.ZipFile(OUT) as z:
    bad = z.testzip()
    if bad:
        raise SystemExit("zip CRC failure: " + bad)
    names = z.namelist()
    if any(n.startswith("/") or ".." in n.split("/") for n in names):
        raise SystemExit("unsafe zip path")
    for n in names:
        assert n.startswith("RiichiTable/"), n
        src = os.path.join(ADDON, n[len("RiichiTable/"):].replace("/", os.sep))
        with open(src, "rb") as fh:
            if fh.read() != z.read(n):
                raise SystemExit("packed bytes differ: " + n)
sha = hashlib.sha256(open(OUT, "rb").read()).hexdigest()
print("wrote", OUT, "%.2f MB" % (os.path.getsize(OUT) / 1048576.0), "files", len(names))
print("sha256", sha)
for n in names:
    print("  ", n)
