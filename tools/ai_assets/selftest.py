#!/usr/bin/env python3
"""Offline self-test (no network, no API key needed). Everything is written to
tools/ai_assets/_test/ (safe to delete).

  python tools/ai_assets/selftest.py [--src DIR_WITH_RAW_PNGS]

1. builds synthetic raw sheets (uneven gaps, y offsets, specks, a detached
   piece -> merge path, two touching sprites -> split path) from real AI sprites
2. slices them and checks the 4/6 frames are found at the true positions
3. runs process_sprites -> _test/out, validate_assets, atlas, contact sheet
4. runs generate_assets.main() with a fake API layer: caching/resume,
   dependency skip on failure, budget/max-count, and that the key never leaks
"""
import argparse
import contextlib
import io
import json
import os
import random
import shutil
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import process_sprites as ps  # noqa: E402

TEST = os.path.join(HERE, "_test")
RAW = os.path.join(TEST, "raw")
OUT = os.path.join(TEST, "out")
DEFAULT_SRC = os.path.normpath(os.path.join(ps.ROOT, "..", "roller_hero", "tools", "_raw"))

FAILS = []


def check(cond, msg):
    print(("  PASS " if cond else "  FAIL ") + msg)
    if not cond:
        FAILS.append(msg)


def load_sprite(src, name):
    with Image.open(os.path.join(src, name + ".png")) as im:
        im = im.convert("RGBA")
    return im.crop(ps.mask_bbox(ps.alpha_mask(im)))


def scaled(im, h):
    s = h / im.height
    return im.resize((max(1, round(im.width * s)), h), Image.Resampling.LANCZOS)


def compose(sprites, size=(1536, 1024), gaps=None, baseline=900, yjitter=None, rng=None, fit=0.92):
    """Paste sprites left->right with uneven gaps; returns (sheet, true x-ranges)."""
    rng = rng or random.Random(1)
    W, H = size
    gaps = gaps or [rng.randint(15, 80) for _ in range(len(sprites) + 1)]
    total = sum(s.width for s in sprites) + sum(gaps)
    if total > W * fit:   # shrink everything uniformly
        k = (W * fit - sum(gaps)) / sum(s.width for s in sprites)
        sprites = [s.resize((max(1, int(s.width * k)), max(1, int(s.height * k))), Image.Resampling.LANCZOS) for s in sprites]
        total = sum(s.width for s in sprites) + sum(gaps)
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    x = (W - total) // 2 + gaps[0]
    truth = []
    for i, s in enumerate(sprites):
        dy = (yjitter[i] if yjitter else rng.randint(-15, 15))
        sheet.alpha_composite(s, (x, baseline - s.height + dy))
        truth.append((x, x + s.width - 1))
        x += s.width + gaps[i + 1]
    return sheet, truth


def speck(sheet, x, y, r=2, color=(255, 255, 255, 255)):
    for yy in range(y - r, y + r + 1):
        for xx in range(x - r, x + r + 1):
            sheet.putpixel((xx, yy), color)


def make_fixtures(src, manifest):
    rng = random.Random(42)
    os.makedirs(RAW, exist_ok=True)
    truths = {}
    hero_pool = ["player", "squid", "shrimp", "crab", "snail", "spider"]
    p = load_sprite(src, "player")
    # concept + reference
    concept = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    concept.alpha_composite(scaled(p, 760), (150, 120))
    concept.save(os.path.join(RAW, "hero_concept.png"))
    ref, _ = compose([scaled(p, 700), scaled(p.transpose(0), 700), scaled(p, 700), scaled(p, 300)], rng=rng)
    ref.save(os.path.join(RAW, "hero_reference.png"))

    for a in manifest["assets"]:
        aid = a["id"]
        if a["kind"] == "sheet":
            n = len(a["frames"])
            if aid == "hero_sheet_move":
                spr = [scaled(p, 720), scaled(p, 705), scaled(load_sprite(src, "shrimp"), 520), scaled(p, 690)]
            else:
                spr = [scaled(load_sprite(src, rng.choice(hero_pool)), rng.randint(450, 700)) for _ in range(n)]
            if aid == "hero_sheet_state":    # knockdown: lying -> wide & short
                spr[1] = spr[1].rotate(90, expand=True)
                spr[1] = spr[1].crop(ps.mask_bbox(ps.alpha_mask(spr[1])))
                spr[1] = spr[1].resize((min(spr[1].width, 380), max(60, int(spr[1].height * min(1, 380 / spr[1].width)))))
            sheet, truth = compose(spr, rng=rng, gaps=[40, 60, 150, 60, 40] if aid == "hero_sheet_air" else None)
            if aid == "hero_sheet_air":      # detached piece next to frame 2 -> 5 runs -> merge path
                blob = scaled(load_sprite(src, "bullet_pistol"), 30)
                x = truth[1][1] + 12
                sheet.alpha_composite(blob, (x, 500))
                truth[1] = (truth[1][0], x + blob.width - 1)
            if aid == "hero_sheet_strike":   # frames 3 & 4 touching -> 3 runs -> split path
                spr2 = spr[:]
                sheet, truth = compose(spr2, gaps=[40, 60, 70, -25, 40], rng=rng)
            # specks in gaps + far corner
            for k in range(len(truth) - 1):
                gx = (truth[k][1] + truth[k + 1][0]) // 2
                if truth[k + 1][0] - truth[k][1] > 8:
                    speck(sheet, gx, rng.randint(300, 800))
            speck(sheet, 1530, 20)
            sheet.save(os.path.join(RAW, aid + ".png"))
            truths[aid] = truth
        elif a["kind"] == "icon_sheet":
            names = ["pistol", "laser", "shotgun", "spread", "heart", "ink"]
            spr = [scaled(load_sprite(src, nm), rng.randint(140, 220)) for nm in names]
            sheet, truth = compose(spr, baseline=600, rng=rng)
            sheet.save(os.path.join(RAW, aid + ".png"))
            truths[aid] = truth
        elif a["kind"] in ("background", "art"):
            nm = rng.choice(["title", "game_over"])
            with Image.open(os.path.join(src, nm + ".png")) as im:
                im.convert("RGB").save(os.path.join(RAW, aid + ".png"))
    return truths


def test_slicing(manifest, truths):
    print("\n[slicing]")
    for aid, truth in truths.items():
        a = manifest["by_id"][aid]
        with Image.open(os.path.join(RAW, aid + ".png")) as im:
            log = ps.Log(quiet=True)
            frames = ps.slice_sheet(im, len(a["frames"]), log, aid)
        boxes = [f["box"] for f in frames]
        ok = len(frames) == len(truth) and all(b is not None for b in boxes)
        err = max(max(abs(b[0] - t[0]), abs(b[2] - t[1])) for b, t in zip(boxes, truth)) if ok else 999
        if aid == "hero_sheet_strike":  # touching sprites: split is approximate -> each box centre inside its true range
            good = ok and all(t[0] <= (b[0] + b[2]) / 2 <= t[1] for b, t in zip(boxes, truth))
            check(good and frames[0]["method"] == "gaps+split", f"{aid}: touching poses split via {frames[0]['method']}")
            continue
        check(ok and err <= 3, f"{aid}: {len(frames)} frames via {frames[0]['method']}, max edge error {err}px")
    # equal-split fallback: one wide blob
    blob = Image.new("RGBA", (1536, 1024), (0, 0, 0, 0))
    blob.paste((200, 50, 50, 255), (100, 300, 1400, 700))
    log = ps.Log(quiet=True)
    fr = ps.slice_sheet(blob, 4, log)
    check(len(fr) == 4, f"solid blob -> 4 frames via {fr[0]['method']}")
    # edge-touch warning
    edge = Image.new("RGBA", (1536, 1024), (0, 0, 0, 0))
    for i in range(4):
        edge.paste((50, 200, 50, 255), (i * 400, 200, i * 400 + 300, 900))
    log = ps.Log(quiet=True)
    with contextlib.redirect_stdout(io.StringIO()):
        ps.slice_sheet(edge, 4, log, "edge")
    check(any("edge" in w for w in log.warnings), "frame touching sheet edge -> warning")


def test_processing(manifest):
    print("\n[processing]")
    if os.path.exists(OUT):
        shutil.rmtree(OUT)
    results, log = ps.process_ids(None, RAW, OUT, manifest)
    n_files = sum(len(v) for v in results.values() if v)
    expected = sum(len(a["outputs"]) for a in manifest["assets"])
    check(n_files == expected, f"process_sprites wrote {n_files}/{expected} files ({len(log.warnings)} warnings)")
    with Image.open(os.path.join(OUT, "assets/characters/hero/idle_0.png")) as im:
        bb = ps.mask_bbox(ps.alpha_mask(im.convert("RGBA"), 1))
    check(abs((bb[3] - bb[1] + 1) - 96) <= 1, f"idle_0 height {bb[3] - bb[1] + 1} ~= 96")


def test_validate_atlas_contact(manifest):
    import validate_assets as va
    import build_sprite_atlas as ba
    import make_contact_sheet as mc
    print("\n[validate]")
    rows, errors, warnings, ph = va.validate(manifest, OUT)
    for r in rows:
        if r[2] != "OK":
            print("   ", r)
    check(errors == 0, f"validate_assets: {len(rows)} checks, {errors} errors, {warnings} warnings")
    # placeholder detection
    from PIL import PngImagePlugin
    info = PngImagePlugin.PngInfo()
    info.add_text("placeholder", "1")
    ph_root = os.path.join(TEST, "out_placeholder")
    p = os.path.join(ph_root, "assets/weapons/blaster.png")
    os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.new("RGBA", (32, 32), (255, 0, 255, 255)).save(p, pnginfo=info)
    rows, errors, _, ph = va.validate(manifest, ph_root, ["weapons_icons"])
    check(ph == 1 and errors == 5, f"placeholder detected ({ph}) and 5 missing icons reported as errors ({errors})")
    rc = va.main(["--out-root", OUT, "--quiet"])
    check(rc == 0, f"validate_assets CLI exit code {rc}")
    print("\n[atlas]")
    res = ba.build(manifest, OUT)
    check(len(res) == 7 and res[0][1] == 20, f"{len(res)} atlases, hero atlas {res[0][1] if res else 0} frames")
    with open(os.path.join(OUT, "assets/characters/hero/hero_atlas.json")) as f:
        aj = json.load(f)
    with Image.open(os.path.join(OUT, "assets/characters/hero/hero_atlas.png")) as atlas, \
            Image.open(os.path.join(OUT, "assets/characters/hero/kick_1.png")) as k1:
        r = aj["frames"]["kick_1"]
        same = atlas.convert("RGBA").crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"])).tobytes() == k1.convert("RGBA").tobytes()
    check(same, "atlas rect for kick_1 matches the individual PNG")
    print("\n[contact sheet]")
    out = mc.build(manifest, OUT, os.path.join(TEST, "contact_sheet.png"))
    check(out is not None and os.path.exists(out[0]), f"contact sheet -> {out[0] if out else None} ({out[1] if out else 0} tiles)")


def test_generate(manifest):
    """Drive generate_assets.main() with a fake API (no network)."""
    import generate_assets as g
    print("\n[generate_assets, fake API]")
    fake_key = "sk-selftest-ABCDEFGHIJKLMNOP1234567890"
    gcache = os.path.join(TEST, "gen_cache")
    shutil.rmtree(gcache, ignore_errors=True)
    os.makedirs(gcache)
    saved = (g.CACHE_DIR, g.INDEX_PATH, g.LOG_PATH, g.call_api, g.ps.process_ids, os.environ.get("OPENAI_API_KEY"))
    g.CACHE_DIR, g.INDEX_PATH, g.LOG_PATH = gcache, os.path.join(gcache, "index.json"), os.path.join(gcache, "log.jsonl")
    os.environ["OPENAI_API_KEY"] = fake_key
    calls = []

    def fake_ok(client, job, ref_path, tries=3, timeout=300):
        calls.append((job["id"], bool(ref_path)))
        with open(os.path.join(RAW, job["id"] + ".png"), "rb") as f:
            return f.read()

    def fake_fail(client, job, ref_path, tries=3, timeout=300):
        calls.append((job["id"], bool(ref_path)))
        raise RuntimeError(f"HTTP 401: Incorrect API key provided: {fake_key}")

    g.ps.process_ids = lambda ids, *a, **k: saved[4](ids, gcache, os.path.join(TEST, "gen_out"), manifest, ps.Log(quiet=True))
    try:
        def run(argv):
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc = g.main(argv)
            return rc, buf.getvalue()

        g.call_api = fake_ok
        rc, out = run(["--only", "hero_concept,hero_reference,hero_sheet_move,hanoi", "--concurrency", "2"])
        check(rc == 0 and len(calls) == 4, f"4 generated (rc={rc}, calls={len(calls)})")
        check(dict(calls)["hero_reference"] and dict(calls)["hero_sheet_move"] and not dict(calls)["hero_concept"],
              "depends_on assets use images.edit with the reference file")
        order = [c[0] for c in calls]
        check(order.index("hero_concept") < order.index("hero_reference") < order.index("hero_sheet_move"),
              "dependency order respected")
        check(os.path.exists(os.path.join(TEST, "gen_out/assets/characters/hero/idle_0.png")),
              "new raws were processed")
        calls.clear()
        rc, out = run(["--only", "hero_concept,hero_reference,hero_sheet_move,hanoi"])
        check(rc == 0 and not calls and out.count("cached") >= 4, "second run: all cached (resume)")
        rc, out = run(["--only", "hanoi", "--quality", "high"])
        check(len(calls) == 1, "changing quality changes the hash -> regenerates")
        calls.clear()
        rc, out = run(["--only", "haiphong,danang,hoian", "--max-count", "1"])
        check(len(calls) == 1, "--max-count 1 -> 1 call")
        calls.clear()
        rc, out = run(["--only", "saigon,halong", "--budget", "0.10"])
        check(len(calls) == 1 and "budget" in out, "--budget 0.10 -> stops before exceeding")
        calls.clear()
        g.call_api = fake_fail
        rc, out = run(["--only", "hero_concept,hero_reference", "--force"])
        check(rc != 0 and "SKIPPED" in out and len(calls) == 1, f"failed reference -> dependent skipped, exit {rc}")
        with open(g.LOG_PATH, encoding="utf-8") as f:
            log_text = f.read()
        leak = fake_key in out or fake_key in log_text or "ABCDEFGHIJKLMNOP" in out + log_text
        check(not leak, "API key never appears in stdout or generation log")
        rc, out = run(["--dry-run"])
        check(rc == 0 and fake_key not in out and "ABCDEFGH" not in out, "dry-run does not print the key")
    finally:
        g.CACHE_DIR, g.INDEX_PATH, g.LOG_PATH, g.call_api, g.ps.process_ids = saved[:5]
        if saved[5] is None:
            os.environ.pop("OPENAI_API_KEY", None)
        else:
            os.environ["OPENAI_API_KEY"] = saved[5]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=DEFAULT_SRC, help="folder with transparent raw sprite PNGs")
    args = ap.parse_args()
    manifest = ps.load_manifest()
    print(f"fixtures from {args.src} -> {RAW}")
    truths = make_fixtures(args.src, manifest)
    test_slicing(manifest, truths)
    test_processing(manifest)
    test_validate_atlas_contact(manifest)
    test_generate(manifest)
    print(f"\n{'ALL PASSED' if not FAILS else str(len(FAILS)) + ' FAILED'}")
    return 1 if FAILS else 0


if __name__ == "__main__":
    sys.exit(main())
