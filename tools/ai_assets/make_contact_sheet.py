#!/usr/bin/env python3
"""Render every processed asset into one review image.

  python tools/ai_assets/make_contact_sheet.py [--out-root DIR] [--output PATH]

Sprites/icons/avatars are upscaled 2x (nearest) on a checkerboard; a red line
marks the feet baseline. Backgrounds/art are shown as 384x216 thumbnails.
"""
import argparse
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import process_sprites as ps  # noqa: E402

MAX_W = 2200
GAP = 10
LABEL_H = 14
BG = (40, 40, 48)


def checker(w, h, s=8):
    img = Image.new("RGBA", (w, h), (70, 70, 80, 255))
    d = ImageDraw.Draw(img)
    for y in range(0, h, s):
        for x in range((y // s) % 2 * s, w, 2 * s):
            d.rectangle([x, y, x + s - 1, y + s - 1], fill=(95, 95, 105, 255))
    return img


def tile_for(path, out, cfg):
    with Image.open(path) as im:
        img = im.convert("RGBA")
        ph = str(im.info.get("placeholder", "")) == "1"
    if out["role"] in ("background", "art"):
        t = img.resize((384, 216), Image.Resampling.LANCZOS)
    else:
        big = img.resize((img.width * 2, img.height * 2), Image.Resampling.NEAREST)
        t = checker(*big.size)
        t.alpha_composite(big)
        if out["role"] in ("hero_frame", "boss_frame"):
            base = cfg["hero" if out["role"] == "hero_frame" else "boss"]
            d = ImageDraw.Draw(t)
            y = base["baseline_y"] * 2 + 1
            d.line([(0, y), (t.width, y)], fill=(255, 60, 60, 160))
            x = base["anchor_x"] * 2
            d.line([(x, y - 6), (x, y + 2)], fill=(60, 255, 60, 200))
    if ph:
        ImageDraw.Draw(t).text((4, 4), "PLACEHOLDER", fill=(255, 220, 0, 255))
    return t


def build(manifest, out_root, output):
    cfg = manifest["processing"]
    font = ImageFont.load_default()
    sections = []
    for a in manifest["assets"]:
        tiles = []
        for out in a.get("outputs", []):
            p = os.path.join(out_root, out["path"])
            if os.path.exists(p):
                tiles.append((os.path.splitext(os.path.basename(out["path"]))[0], tile_for(p, out, cfg)))
        if tiles:
            sections.append((a["id"], tiles))
    if not sections:
        return None
    # layout: one section = title line + wrapped row(s) of tiles
    # sections flow left->right and wrap; each section's title sits above its first tile
    placed, width = [], 0
    x, y, row_h = GAP, GAP, 0
    for title, tiles in sections:
        sec_w = sum(t.width + GAP for _, t in tiles)
        if x > GAP and x + min(sec_w, MAX_W) > MAX_W:
            x, y, row_h = GAP, y + row_h + LABEL_H * 2 + GAP * 2, 0
        placed.append(("title", title, (x, y)))
        for i, (name, t) in enumerate(tiles):
            if x + t.width > MAX_W and x > GAP:
                x, y, row_h = GAP, y + row_h + LABEL_H * 2 + GAP * 2, 0
            placed.append(("tile", (name, t), (x, y + LABEL_H + 4)))
            width = max(width, x + t.width + GAP)
            x += t.width + GAP
            row_h = max(row_h, t.height)
        x += GAP * 2
    y += row_h + LABEL_H * 2 + GAP * 3
    sheet = Image.new("RGBA", (max(width, 400), y), BG + (255,))
    d = ImageDraw.Draw(sheet)
    for kind, obj, (x, yy) in placed:
        if kind == "title":
            d.text((x, yy), obj, fill=(255, 210, 80, 255), font=font)
        else:
            name, t = obj
            sheet.alpha_composite(t, (x, yy))
            d.text((x, yy + t.height + 2), name, fill=(230, 230, 230, 255), font=font)
    os.makedirs(os.path.dirname(os.path.abspath(output)), exist_ok=True)
    sheet.convert("RGB").save(output)
    return output, sum(len(t) for _, t in sections)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out-root", default=ps.ROOT)
    ap.add_argument("--output", default=os.path.join(HERE, "contact_sheet.png"))
    args = ap.parse_args(argv)
    r = build(ps.load_manifest(), args.out_root, args.output)
    if not r:
        print("Nothing to show (no processed assets found).")
        return 1
    print(f"{r[1]} asset files -> {r[0]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
