#!/usr/bin/env python3
"""Pack processed frames into atlases (optional optimisation; the game loads the
individual PNGs today).

  python tools/ai_assets/build_sprite_atlas.py [--out-root DIR]

Writes assets/characters/hero/hero_atlas.png + .json and
assets/bosses/<id>/atlas.png + .json. Frames are packed whole (full canvas, so
anchors/baselines are unchanged) in a grid with 2px padding.
JSON: {"image": ..., "frame_size": [w,h], "padding": 2, "frames": {name: {"x","y","w","h"}}}
"""
import argparse
import json
import math
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import process_sprites as ps  # noqa: E402

PAD = 2


def pack(entries, out_png, out_json):
    """entries: [(name, path)] of same-sized frames. Missing files are skipped."""
    imgs = []
    for name, path in entries:
        if os.path.exists(path):
            with Image.open(path) as im:
                imgs.append((name, im.convert("RGBA")))
    if not imgs:
        return None
    fw = max(i.width for _, i in imgs)
    fh = max(i.height for _, i in imgs)
    cols = math.ceil(math.sqrt(len(imgs)))
    rows = math.ceil(len(imgs) / cols)
    W = PAD + cols * (fw + PAD)
    H = PAD + rows * (fh + PAD)
    atlas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    frames = {}
    for k, (name, im) in enumerate(imgs):
        x = PAD + (k % cols) * (fw + PAD)
        y = PAD + (k // cols) * (fh + PAD)
        atlas.paste(im, (x, y))
        frames[name] = {"x": x, "y": y, "w": im.width, "h": im.height}
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    atlas.save(out_png)
    with open(out_json, "w", encoding="utf-8") as f:
        json.dump({"image": os.path.basename(out_png), "frame_size": [fw, fh], "padding": PAD,
                   "size": [W, H], "frames": frames}, f, indent=2)
    return out_png, len(frames)


def build(manifest, out_root):
    results = []
    hero = []
    for a in manifest["assets"]:
        if a["kind"] == "sheet" and a.get("group") == "hero":
            hero += [(o["frame"], os.path.join(out_root, o["path"])) for o in a["outputs"]]
    hdir = os.path.join(out_root, "assets", "characters", "hero")
    r = pack(hero, os.path.join(hdir, "hero_atlas.png"), os.path.join(hdir, "hero_atlas.json"))
    if r:
        results.append(r)
    for a in manifest["assets"]:
        if a["kind"] == "sheet" and a.get("group") == "boss":
            fr = [(o["frame"], os.path.join(out_root, o["path"])) for o in a["outputs"] if o["role"] == "boss_frame"]
            bdir = os.path.join(out_root, "assets", "bosses", a["boss_id"])
            r = pack(fr, os.path.join(bdir, "atlas.png"), os.path.join(bdir, "atlas.json"))
            if r:
                results.append(r)
    return results


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out-root", default=ps.ROOT)
    args = ap.parse_args(argv)
    res = build(ps.load_manifest(), args.out_root)
    for path, n in res:
        print(f"{n:3d} frames -> {os.path.relpath(path, args.out_root)}")
    if not res:
        print("No frames found.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
