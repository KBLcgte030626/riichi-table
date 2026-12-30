#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Check / deploy the addon for WoW Forever (无限服, interface 16001).

Usage:
  python3 tools/check_forever_install.py            # report only, nonzero on mismatch
  python3 tools/check_forever_install.py --deploy   # copy runtime files into the installed AddOns/RiichiTable

Default client folder: /mnt/d/ZW/World of Warcraft/_forever_  (override with --client PATH)
Only runtime files are deployed (.lua .toc .tga .ttf .txt .ogg .mp3; icon.png/logo.png are not needed).
"""
import os, sys, re, shutil, zipfile, hashlib, argparse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "RiichiTable")
DEFAULT_CLIENT = "/mnt/d/ZW/World of Warcraft/_forever_"
RUNTIME_EXT = (".lua", ".toc", ".tga", ".ttf", ".txt", ".ogg", ".mp3")
SKIP = {"icon.png", "logo.png"}
# Extra files NetEase DD adds when it packages/installs a local addon (author
# marker and listing media/docs). Keep them when deploying so a release check
# never destroys the author/upload state in the live AddOns folder.
PRESERVE = {"dd_author.toc", "CHANGELOG.md", "LICENSE", "NOTICE.md", "Media/icon.png", "Media/logo.png"}
FOREVER_INTERFACE = "16001"

def runtime_files(src=ADDON):
    out = []
    for base, dirs, files in os.walk(src):
        dirs.sort()
        for f in sorted(files):
            if f in SKIP or not f.endswith(RUNTIME_EXT):
                continue
            full = os.path.join(base, f)
            rel = os.path.relpath(full, src).replace(os.sep, "/")
            out.append((rel, full))
    return out

def file_hash(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()

def same_text(path_or_bytes):
    """Compare text files ignoring CRLF vs LF (BigWigs packager emits CRLF)."""
    data = path_or_bytes if isinstance(path_or_bytes, (bytes, bytearray)) else open(path_or_bytes, "rb").read()
    return data.replace(b"\r\n", b"\n")

def read_client_info(client):
    info = {"flavor": None, "version": None, "interface": FOREVER_INTERFACE}
    try:
        fl = open(os.path.join(client, ".flavor.info"), encoding="utf-8", errors="replace").read()
        info["flavor"] = fl.strip().splitlines()[-1] if fl.strip() else None
    except OSError:
        pass
    try:
        bi = open(os.path.join(client, "..", ".build.info"), encoding="utf-8", errors="replace").read()
        m = re.search(r"\b(1\.\d+\.\d+\.\d+)\b", bi)
        if m:
            info["version"] = m.group(1)
    except OSError:
        pass
    return info

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--client", default=DEFAULT_CLIENT)
    ap.add_argument("--deploy", action="store_true")
    ap.add_argument("--zip", default=None)
    args = ap.parse_args()
    client = os.path.abspath(args.client)
    install = os.path.join(client, "Interface", "AddOns", "RiichiTable")
    proj = {rel: full for rel, full in runtime_files()}

    info = read_client_info(client)
    print("client folder :", client)
    print("client flavor :", info["flavor"])
    print("client version:", info["version"], " expected interface:", info["interface"])

    toc = open(os.path.join(ADDON, "RiichiTable.toc"), encoding="utf-8").read()
    first = toc.splitlines()[0]
    m = re.match(r"## Interface:\s*(.+)$", first)
    ifaces = [x.strip() for x in (m.group(1).split(",") if m else [])]
    if not ifaces or ifaces[0] != FOREVER_INTERFACE:
        raise SystemExit("FAIL: TOC first Interface value must be %s (WoW Forever 1.60.x), got %r" % (FOREVER_INTERFACE, ifaces[:1]))
    if FOREVER_INTERFACE not in ifaces:
        raise SystemExit("FAIL: interface 16001 missing from TOC")
    const = open(os.path.join(ADDON, "Core", "Constants.lua"), encoding="utf-8").read()
    vm = re.search(r'NS\.VERSION\s*=\s*"([^"]+)"', const)
    tm = re.search(r"^## Version:\s*(\S+)", toc, re.M)
    if not vm or not tm or vm.group(1) != tm.group(1):
        raise SystemExit("FAIL: version mismatch Constants=%r TOC=%r" % (vm and vm.group(1), tm and tm.group(1)))
    print("addon version :", vm.group(1), "| TOC Interface:", ", ".join(ifaces))
    print("TOC flavor    :", "Forever interface 16001 first; retail 12.x values kept; no AllowLoadGameType needed")

    if args.deploy:
        if not os.path.isdir(client):
            raise SystemExit("FAIL: client directory not found: " + client)
        os.makedirs(os.path.dirname(install), exist_ok=True)
        for rel, full in runtime_files():
            dst = os.path.join(install, rel.replace("/", os.sep))
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(full, dst)
        # remove stale files inside the installed addon folder that are not part of this build
        wanted = set(proj.keys())
        removed = []
        for base, dirs, files in os.walk(install, topdown=False):
            for f in files:
                full = os.path.join(base, f)
                rel = os.path.relpath(full, install).replace(os.sep, "/")
                if rel not in wanted and rel not in PRESERVE:
                    os.remove(full); removed.append(rel)
            if not os.listdir(base) and base != install:
                os.rmdir(base)
        print("deployed ->", install, "| files:", len(wanted), "| removed stale:", removed)

    # compare installed copy (after optional deploy)
    if not os.path.isdir(install):
        raise SystemExit("INSTALL MISSING: %s (does not exist yet)" % install)
    mismatches, missing = [], []
    for rel, full in proj.items():
        dst = os.path.join(install, rel.replace("/", os.sep))
        if not os.path.isfile(dst):
            missing.append(rel)
        elif same_text(dst) != same_text(full):
            mismatches.append(rel)
    extra = []
    for base, dirs, files in os.walk(install):
        for f in files:
            rel = os.path.relpath(os.path.join(base, f), install).replace(os.sep, "/")
            if rel not in proj:
                extra.append(rel)
    print("installed copy:", len(proj) - len(missing) - len(mismatches), "/", len(proj), "files identical; missing", missing, "mismatch", mismatches, "extra", extra)
    if missing or mismatches:
        raise SystemExit("FAIL: installed copy differs from project build. Run with --deploy.")
    inst_toc = open(os.path.join(install, "RiichiTable.toc"), encoding="utf-8").read().splitlines()[0]
    print("installed TOC :", inst_toc)
    if args.zip:
        zp = os.path.abspath(args.zip)
        with zipfile.ZipFile(zp) as z:
            bad = z.testzip()
            names = set(z.namelist())
            for rel, full in proj.items():
                arc = "RiichiTable/" + rel
                if arc not in names or same_text(z.read(arc)) != same_text(full):
                    raise SystemExit("FAIL: zip differs from project runtime file: " + rel)
            if bad:
                raise SystemExit("FAIL: zip CRC error: " + bad)
            print("zip verified  :", zp, "%.2f MB" % (os.path.getsize(zp) / 1048576.0), "| files:", len(names))
    print("OK: WoW Forever (16001) packaging and installed copy check passed")

if __name__ == "__main__":
    main()
