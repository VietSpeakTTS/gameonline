#!/usr/bin/env python3
"""The generated hero_sheet_strike contains only 3 poses (punch, punch, kick).
Slice it into 3 and map: punch_0, punch_1, kick_1 = kick; kick_0 = punch_0 (wind-up).
Run after process_sprites.py:  python tools/ai_assets/fix_strike.py"""
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import process_sprites as ps  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    manifest = ps.load_manifest() if hasattr(ps, "load_manifest") else None
    proc = ps.Processor(manifest)
    hc = proc.cfg["hero"]
    scale = proc.hero_scale()
    frames = ps.slice_sheet(proc.load_raw("hero_sheet_strike"), 3, proc.log, "hero_sheet_strike")
    out_dir = os.path.join(ROOT, "assets", "characters", "hero")
    for f, name in zip(frames, ["punch_0", "punch_1", "kick_1"]):
        img = f["img"]
        fs = ps.fit_scale(img, False, hc["canvas"], hc["baseline_y"], hc["anchor_x"])
        out, _ = ps.render_frame(img, min(scale, fs), hc["colors"], hc["canvas"], hc["baseline_y"],
                                 hc["anchor_x"], False, proc.outline, proc.log, name)
        out.save(os.path.join(out_dir, name + ".png"))
        print("wrote", name)
    shutil.copy(os.path.join(out_dir, "punch_0.png"), os.path.join(out_dir, "kick_0.png"))
    print("kick_0 = punch_0")


if __name__ == "__main__":
    main()
