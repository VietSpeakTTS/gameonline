#!/usr/bin/env python3
"""Validate processed game assets against asset_manifest.json.

  python tools/ai_assets/validate_assets.py [--only ids] [--out-root DIR] [--strict]

Checks: file exists, exact size, alpha where needed, not empty, feet baseline
(lowest opaque row 124 hero / 250 boss), leg-anchor jitter between consecutive
frames of the same animation (>6px -> warning), colour count, placeholders
(PNG tEXt placeholder=1). Exit 1 on errors (and on warnings with --strict).
"""
import argparse
import os
import re
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import process_sprites as ps  # noqa: E402

JITTER_PX = 6


def count_colors(img, opaque_only=True):
    arr = np.asarray(img.convert("RGBA")).reshape(-1, 4)
    if opaque_only:
        arr = arr[arr[:, 3] > 0]
    if arr.size == 0:
        return 0
    packed = (arr[:, 0].astype(np.uint32) << 16) | (arr[:, 1].astype(np.uint32) << 8) | arr[:, 2]
    return int(np.unique(packed).size)


def validate(manifest, out_root, ids=None):
    cfg = manifest["processing"]
    rows = []          # (asset, file, status, detail)
    errors = warnings = placeholders = 0
    anchors = {}       # (asset_id, anim) -> [(frame, x)]
    for a in manifest["assets"]:
        if ids and a["id"] not in ids:
            continue
        for out in a.get("outputs", []):
            rel = out["path"]
            path = os.path.join(out_root, rel)
            issues, warns = [], []
            status = "OK"
            if not os.path.exists(path):
                rows.append((a["id"], rel, "MISSING", ""))
                errors += 1
                continue
            try:
                with Image.open(path) as im:
                    im.load()
                    info = dict(im.info)
                    img = im.convert("RGBA")
                    has_alpha = im.mode in ("RGBA", "LA", "PA") or (im.mode == "P" and "transparency" in im.info)
            except Exception as e:
                rows.append((a["id"], rel, "ERROR", f"unreadable: {e}"))
                errors += 1
                continue
            is_ph = str(info.get("placeholder", "")) == "1"
            role = out["role"]
            want = tuple(out["size"])
            if img.size != want:
                issues.append(f"size {img.size[0]}x{img.size[1]} != {want[0]}x{want[1]}")
            needs_alpha = role in ("hero_frame", "boss_frame", "icon", "avatar")
            if needs_alpha and not has_alpha:
                issues.append("no alpha channel")
            detail = []
            if not is_ph and not issues:
                m = ps.alpha_mask(img, 1)
                bb = ps.mask_bbox(m)
                if needs_alpha:
                    if bb is None:
                        issues.append("empty frame")
                    else:
                        if role in ("hero_frame", "boss_frame"):
                            base = cfg["hero"]["baseline_y"] if role == "hero_frame" else cfg["boss"]["baseline_y"]
                            if bb[3] != base:
                                issues.append(f"baseline {bb[3]} != {base}")
                            detail.append(f"h={bb[3] - bb[1] + 1}")
                            if bb[0] == 0 or bb[2] == img.width - 1 or bb[1] == 0:
                                warns.append("touches canvas edge")
                            center = out.get("frame") in cfg["hero"].get("center_frames", [])
                            if role == "hero_frame" and not center:
                                anim = re.sub(r"_\d+$", "", out["frame"])
                                anchors.setdefault((a["id"], anim), []).append(
                                    (out["frame"], ps.leg_centroid_x(ps.alpha_mask(img, 1)), rel))
                        n = count_colors(img)
                        limit = {"hero_frame": cfg["hero"]["colors"], "boss_frame": cfg["boss"]["colors"],
                                 "icon": cfg["icon"]["colors"], "avatar": cfg["boss"]["colors"]}[role]
                        detail.append(f"colors={n}")
                        if n > limit + 4:   # +outline +black slot +rounding
                            warns.append(f"{n} colors > ~{limit}")
                        if n < 3:
                            warns.append(f"only {n} colors")
                else:
                    n = count_colors(img, opaque_only=False)
                    detail.append(f"colors={n}")
                    if n > cfg["background"]["colors"] + 8:
                        warns.append(f"{n} colors > ~{cfg['background']['colors']}")
                    if n < 8:
                        warns.append(f"only {n} colors (flat image?)")
            if issues:
                status = "ERROR"
                errors += 1
            elif is_ph:
                status = "PLACEHOLDER"
                placeholders += 1
            elif warns:
                status = "WARN"
                warnings += 1
            rows.append((a["id"], rel, status, "; ".join(issues + warns + detail)))

    # anchor jitter between consecutive frames of one animation
    for (aid, anim), fr in anchors.items():
        for (f0, x0, _), (f1, x1, rel1) in zip(fr, fr[1:]):
            if x0 is not None and x1 is not None and abs(x1 - x0) > JITTER_PX:
                rows.append((aid, rel1, "WARN", f"anchor jitter {f0}->{f1}: {x1 - x0:+.1f}px"))
                warnings += 1
    return rows, errors, warnings, placeholders


def print_table(rows):
    w1 = max([5] + [len(r[0]) for r in rows])
    w2 = max([4] + [len(r[1]) for r in rows])
    print(f"{'ASSET':<{w1}}  {'FILE':<{w2}}  {'STATUS':<11}  DETAIL")
    print("-" * (w1 + w2 + 30))
    for r in rows:
        print(f"{r[0]:<{w1}}  {r[1]:<{w2}}  {r[2]:<11}  {r[3]}")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--only", help="comma-separated asset ids")
    ap.add_argument("--out-root", default=ps.ROOT)
    ap.add_argument("--manifest", default=ps.MANIFEST_PATH)
    ap.add_argument("--strict", action="store_true", help="treat warnings as errors")
    ap.add_argument("--quiet", action="store_true", help="only print problems")
    args = ap.parse_args(argv)
    manifest = ps.load_manifest(args.manifest)
    ids = [s.strip() for s in args.only.split(",")] if args.only else None
    rows, errors, warnings, placeholders = validate(manifest, args.out_root, ids)
    print_table([r for r in rows if not args.quiet or r[2] != "OK"])
    ph_assets = sorted({r[0] for r in rows if r[2] == "PLACEHOLDER"})
    print(f"\n{len(rows)} checks: {errors} error(s), {warnings} warning(s), {placeholders} placeholder file(s)")
    if ph_assets:
        print("Still placeholders: " + ", ".join(ph_assets))
    return 1 if errors or (args.strict and warnings) else 0


if __name__ == "__main__":
    sys.exit(main())
