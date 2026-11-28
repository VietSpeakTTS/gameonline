#!/usr/bin/env python3
"""Convert raw AI images (tools/ai_assets/cache/<id>.png) into game-ready assets.

Usage:
  python tools/ai_assets/process_sprites.py                  # every asset that has a raw image
  python tools/ai_assets/process_sprites.py --only hero_sheet_move,iron_crab
  python tools/ai_assets/process_sprites.py --raw-dir X --out-root Y   (testing)

Output contract (the game depends on it):
  hero frames  assets/characters/hero/<frame>.png   128x128, feet row y=124, leg anchor x=64
  boss frames  assets/bosses/<id>/<idle|attack|hurt|special>.png  256x256, feet y=250, anchor x=128
  icons        assets/weapons|items/<id>.png        32x32
  backgrounds  assets/backgrounds/<id>.png          1920x1080
  art          assets/ui/<id>.png                   1920x1080
  avatars      assets/ui/hero_avatar.png, assets/bosses/<id>/avatar.png   96x96
Needs: Pillow, numpy.
"""
import argparse
import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CACHE_DIR = os.path.join(HERE, "cache")
MANIFEST_PATH = os.path.join(HERE, "asset_manifest.json")
STYLE_PATH = os.path.join(HERE, "style_guide.json")

ALPHA_T = 128


# --------------------------------------------------------------------------- manifest

def load_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def load_manifest(path=MANIFEST_PATH):
    m = load_json(path)
    m["by_id"] = {a["id"]: a for a in m["assets"]}
    return m


class Log:
    """Collects warnings so callers can summarise them."""

    def __init__(self, quiet=False):
        self.warnings = []
        self.quiet = quiet

    def info(self, msg):
        if not self.quiet:
            print(msg)

    def warn(self, msg):
        self.warnings.append(msg)
        print("  WARNING: " + msg)


# --------------------------------------------------------------------------- pixel helpers

def alpha_mask(img, t=ALPHA_T):
    return np.asarray(img.getchannel("A")) >= t


def mask_bbox(m):
    """(x0, y0, x1, y1) inclusive, or None."""
    ys = np.flatnonzero(m.any(axis=1))
    if ys.size == 0:
        return None
    xs = np.flatnonzero(m.any(axis=0))
    return int(xs[0]), int(ys[0]), int(xs[-1]), int(ys[-1])


def leg_centroid_x(m, frac=0.20):
    """Centroid x of opaque pixels in the bottom `frac` rows of the mask's bbox."""
    bb = mask_bbox(m)
    if bb is None:
        return None
    x0, y0, x1, y1 = bb
    rows = max(1, int(round((y1 - y0 + 1) * frac)))
    sub = m[y1 - rows + 1:y1 + 1]
    ys, xs = np.nonzero(sub)
    return float(xs.mean()) if xs.size else (x0 + x1) / 2.0


def bbox_center_x(m):
    bb = mask_bbox(m)
    return None if bb is None else (bb[0] + bb[2]) / 2.0


def quantize_rgba(img, colors, palette_src=None):
    """Reduce to `colors` colors; palette from `palette_src` (full-res) so tiny
    sprites keep their original hues. Alpha is thresholded at 128."""
    alpha = img.getchannel("A").point(lambda v: 255 if v >= ALPHA_T else 0)
    src = palette_src if palette_src is not None else img
    opaque = Image.new("RGB", src.size, (0, 0, 0))
    opaque.paste(src.convert("RGB"), mask=src.getchannel("A").point(lambda v: 255 if v >= ALPHA_T else 0))
    pal = opaque.quantize(colors=colors + 1, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    rgb = img.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def add_outline(img, color=(24, 16, 36)):
    """1px 4-neighbour dark outline around opaque pixels."""
    arr = np.array(img)
    a = arr[..., 3] > 0
    n = np.zeros_like(a)
    n[1:, :] |= a[:-1, :]
    n[:-1, :] |= a[1:, :]
    n[:, 1:] |= a[:, :-1]
    n[:, :-1] |= a[:, 1:]
    edge = n & ~a
    arr[edge] = (color[0], color[1], color[2], 255)
    return Image.fromarray(arr, "RGBA")


def pixelate(frame, scale, colors):
    """BOX-downscale a full-res RGBA crop by `scale`, quantize with a palette
    from the full-res source."""
    w, h = frame.size
    nw, nh = max(1, round(w * scale)), max(1, round(h * scale))
    small = frame.resize((nw, nh), Image.Resampling.BOX)
    return quantize_rgba(small, colors, palette_src=frame)


def remove_small_components(img, min_frac=0.002, cell=4):
    """Remove connected blobs smaller than min_frac of the content bbox area
    (works on a cell grid for speed; always keeps the largest blob)."""
    m = alpha_mask(img, 1)
    bb = mask_bbox(m)
    if bb is None:
        return img, 0
    x0, y0, x1, y1 = bb
    area = (x1 - x0 + 1) * (y1 - y0 + 1)
    h, w = m.shape
    H, W = -(-h // cell), -(-w // cell)
    pad = np.zeros((H * cell, W * cell), bool)
    pad[:h, :w] = m
    counts = pad.reshape(H, cell, W, cell).sum(axis=(1, 3))
    occ = counts > 0
    labels = np.zeros((H, W), np.int32)
    sizes = [0]
    cur = 0
    for sy, sx in zip(*np.nonzero(occ)):
        if labels[sy, sx]:
            continue
        cur += 1
        labels[sy, sx] = cur
        q = deque([(sy, sx)])
        total = 0
        while q:
            y, x = q.popleft()
            total += int(counts[y, x])
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < H and 0 <= nx < W and occ[ny, nx] and not labels[ny, nx]:
                        labels[ny, nx] = cur
                        q.append((ny, nx))
        sizes.append(total)
    if cur <= 1:
        return img, 0
    largest = int(np.argmax(sizes))
    kill = [i for i in range(1, cur + 1) if i != largest and sizes[i] < min_frac * area]
    if not kill:
        return img, 0
    kill_cells = np.isin(labels, kill)
    kill_px = np.repeat(np.repeat(kill_cells, cell, axis=0), cell, axis=1)[:h, :w]
    arr = np.array(img)
    arr[kill_px, 3] = 0
    return Image.fromarray(arr, "RGBA"), len(kill)


# --------------------------------------------------------------------------- sheet slicing

def _runs(occ):
    runs, start = [], None
    for i, v in enumerate(occ):
        if v and start is None:
            start = i
        elif not v and start is not None:
            runs.append([start, i - 1])
            start = None
    if start is not None:
        runs.append([start, len(occ) - 1])
    return runs


def find_columns(img, n, log, name="sheet"):
    """Return n [x0, x1] column ranges, one per pose. Never assumes a grid."""
    m = alpha_mask(img)
    W = m.shape[1]
    col = m.sum(axis=0)
    runs = _runs(col > 0)
    min_w = 0.015 * W
    specks = [r for r in runs if r[1] - r[0] + 1 < min_w]
    runs = [r for r in runs if r[1] - r[0] + 1 >= min_w]
    if specks:
        log.info(f"  [{name}] dropped {len(specks)} speck column-run(s)")
    method = "gaps"
    while len(runs) > n:
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        i = int(np.argmin(gaps))
        runs[i] = [runs[i][0], runs[i + 1][1]]
        del runs[i + 1]
        method = "gaps+merge"
    while 0 < len(runs) < n:
        i = max(range(len(runs)), key=lambda k: runs[k][1] - runs[k][0])
        a, b = runs[i]
        width = b - a + 1
        if width < 2 * min_w:
            break
        lo, hi = a + int(width * 0.15), b - int(width * 0.15)
        c = lo + int(np.argmin(col[lo:hi + 1]))
        runs[i:i + 1] = [[a, c - 1], [c, b]]
        method = "gaps+split"
    expected = W / n
    widths = [r[1] - r[0] + 1 for r in runs]
    if len(runs) != n or min(widths) < 0.25 * float(np.median(widths)):
        log.warn(f"[{name}] could not find {n} poses from transparency gaps (got {len(runs)}); using equal-width split")
        runs = [[int(round(i * expected)), int(round((i + 1) * expected)) - 1] for i in range(n)]
        method = "equal"
    return runs, method


def slice_sheet(img, n, log, name="sheet"):
    """Slice a horizontal sheet into n frames.
    Returns list of dicts: {img (cropped RGBA), box (sheet coords), method}."""
    img = img.convert("RGBA")
    W, H = img.size
    runs, method = find_columns(img, n, log, name)
    frames = []
    for idx, (a, b) in enumerate(runs):
        crop = img.crop((a, 0, b + 1, H))
        crop, removed = remove_small_components(crop)
        if removed:
            log.info(f"  [{name}#{idx}] removed {removed} stray blob(s)")
        m = alpha_mask(crop)
        bb = mask_bbox(m)
        if bb is None:
            log.warn(f"[{name}#{idx}] frame is EMPTY")
            frames.append({"img": None, "box": None, "method": method})
            continue
        x0, y0, x1, y1 = bb
        box = (a + x0, y0, a + x1, y1)
        if box[0] <= 0 or box[2] >= W - 1 or box[1] <= 0 or box[3] >= H - 1:
            log.warn(f"[{name}#{idx}] touches the sheet edge {box} -> may be cropped")
        fw, fh = x1 - x0 + 1, y1 - y0 + 1
        if fh / fw > 6 or fw / fh > 6:
            log.warn(f"[{name}#{idx}] odd aspect {fw}x{fh}")
        frames.append({"img": crop.crop((x0, y0, x1 + 1, y1 + 1)), "box": box, "method": method})
    log.info(f"  [{name}] sliced {n} frames via {method}: " + ", ".join(
        f"{f['box'][0]}-{f['box'][2]}" if f["box"] else "EMPTY" for f in frames))
    return frames


# --------------------------------------------------------------------------- placement

def raw_extents(frame, center_mode):
    """For a full-res crop: (anchor_x, left_extent, right_extent, height)."""
    m = alpha_mask(frame)
    cx = bbox_center_x(m) if center_mode else leg_centroid_x(m)
    w, h = frame.size
    return cx, cx + 0.5, (w - 0.5) - cx, h


def fit_scale(frame, center_mode, canvas, baseline, anchor_x, margin=3):
    _, left, right, h = raw_extents(frame, center_mode)
    return min((anchor_x - margin) / max(left, 1e-6),
               (canvas - anchor_x - margin) / max(right, 1e-6),
               (baseline - margin) / max(h, 1e-6))


def place_on_canvas(small, canvas, baseline, anchor_x, center_mode, outline):
    """Place quantized sprite so its anchor lands on anchor_x and, after outlining,
    the lowest opaque row is exactly `baseline`. Returns (img, fits)."""
    m = alpha_mask(small, 1)
    bb = mask_bbox(m)
    if bb is None:
        return None, False
    bx0, by0, bx1, by1 = bb
    cx = bbox_center_x(m) if center_mode else leg_centroid_x(m)
    ox = int(round(anchor_x - cx))
    oy = (baseline - 1) - by1
    fits = ox + bx0 - 1 >= 1 and ox + bx1 + 1 <= canvas - 2 and oy + by0 - 1 >= 1  # keep 1px clear border
    out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    out.paste(small, (ox, oy))
    out = add_outline(out, outline)
    bb2 = mask_bbox(alpha_mask(out, 1))
    if bb2 and bb2[3] != baseline:  # safety: force exact baseline
        shifted = Image.new("RGBA", out.size, (0, 0, 0, 0))
        shifted.paste(out, (0, baseline - bb2[3]))
        out = shifted
    return out, fits


def render_frame(frame, scale, colors, canvas, baseline, anchor_x, center_mode, outline, log, label):
    s = scale
    for _ in range(8):
        small = pixelate(frame, s, colors)
        out, fits = place_on_canvas(small, canvas, baseline, anchor_x, center_mode, outline)
        if out is None:
            log.warn(f"[{label}] empty after pixelation")
            return None, s
        if fits:
            return out, s
        s *= 0.95
        log.warn(f"[{label}] exceeds {canvas}px canvas, shrinking this frame to scale {s:.4f}")
    return out, s


def save(img, out_root, rel):
    path = os.path.join(out_root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def maybe_flip(frame, asset):
    if frame is not None and asset.get("flip_x"):
        return frame.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return frame


# --------------------------------------------------------------------------- avatars

def make_avatar(frame, out_size, colors, outline, mode):
    """Head/shoulder (mode='head') or upper-part (mode='upper') square crop, pixelated
    to half size then nearest-upscaled 2x for crisp pixels."""
    m = alpha_mask(frame)
    bb = mask_bbox(m)
    x0, y0, x1, y1 = bb
    w, h = x1 - x0 + 1, y1 - y0 + 1
    if mode == "head":
        side = int(max(8, min(w, h * 0.38)))
        top_rows = m[y0:y0 + max(1, int(h * 0.15))]
        cx = float(np.nonzero(top_rows)[1].mean())
    else:
        side = int(max(8, min(w, h) * 0.85))
        top_rows = m[y0:y0 + max(1, int(h * 0.5))]
        cx = float(np.nonzero(top_rows)[1].mean())
    left = int(round(cx - side / 2))
    top = int(y0 - side * 0.04)
    crop = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    crop.paste(frame.crop((left, top, left + side, top + side)), (0, 0))
    half = out_size // 2
    inner = half - 2
    small = crop.resize((inner, inner), Image.Resampling.BOX)
    small = quantize_rgba(small, colors, palette_src=crop)
    canvas = Image.new("RGBA", (half, half), (0, 0, 0, 0))
    canvas.paste(small, (1, 1))
    canvas = add_outline(canvas, outline)
    return canvas.resize((out_size, out_size), Image.Resampling.NEAREST)


def avatar_from_frame_png(frame_png, out_size):
    """Fallback hero avatar from an already processed 128px frame."""
    m = alpha_mask(frame_png, 1)
    x0, y0, x1, y1 = mask_bbox(m)
    side = out_size // 2
    cx = float(np.nonzero(m[y0:y0 + 12])[1].mean())
    left = int(round(cx - side / 2))
    crop = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    crop.paste(frame_png.crop((left, y0 - 1, left + side, y0 - 1 + side)), (0, 0))
    return crop.resize((out_size, out_size), Image.Resampling.NEAREST)


# --------------------------------------------------------------------------- processors

class Processor:
    def __init__(self, manifest, raw_dir=CACHE_DIR, out_root=ROOT, log=None):
        self.m = manifest
        self.cfg = manifest["processing"]
        self.outline = tuple(self.cfg["outline_color"])
        self.raw_dir = raw_dir
        self.out_root = out_root
        self.log = log or Log()
        self._hero_scale = None
        self._slices = {}

    def raw_path(self, aid):
        return os.path.join(self.raw_dir, aid + ".png")

    def has_raw(self, aid):
        return os.path.exists(self.raw_path(aid))

    def load_raw(self, aid):
        with Image.open(self.raw_path(aid)) as im:
            return im.convert("RGBA")

    def frames_of(self, asset):
        aid = asset["id"]
        if aid not in self._slices:
            n = len(asset["frames"])
            fr = slice_sheet(self.load_raw(aid), n, self.log, aid)
            self._slices[aid] = [maybe_flip(f["img"], asset) for f in fr]
        return self._slices[aid]

    # -- hero
    def hero_scale(self):
        if self._hero_scale is not None:
            return self._hero_scale
        hc = self.cfg["hero"]
        sid, fname = hc["scale_sheet"], hc["scale_frame"]
        sheet = self.m["by_id"][sid]
        if self.has_raw(sid):
            ref = self.frames_of(sheet)[sheet["frames"].index(fname)]
            if ref is not None:
                s = (hc["target_height"] - 2) / ref.size[1]  # -2: outline rows
                for _ in range(4):  # correct for rounding/threshold so idle lands on the exact height
                    bb = mask_bbox(alpha_mask(pixelate(ref, s, hc["colors"]), 1))
                    got = bb[3] - bb[1] + 1 + 2
                    if got == hc["target_height"]:
                        break
                    s *= (hc["target_height"] - 2 + 0.5 * (hc["target_height"] - got) / abs(hc["target_height"] - got)) / (got - 2)
                self._hero_scale = s
                self.log.info(f"  hero scale = {self._hero_scale:.5f} (from {sid}:{fname}, raw h={ref.size[1]})")
                return self._hero_scale
        return None

    def process_hero_sheet(self, asset):
        hc = self.cfg["hero"]
        frames = self.frames_of(asset)
        s = self.hero_scale()
        if s is None:
            hs = sorted(f.size[1] for f, n in zip(frames, asset["frames"]) if f is not None and n not in hc["center_frames"])
            if not hs:
                self.log.warn(f"[{asset['id']}] no usable frames")
                return []
            s = (hc["target_height"] - 2) / hs[len(hs) // 2]
            self.log.warn(f"[{asset['id']}] {hc['scale_sheet']} raw missing -> provisional scale from this sheet's median height "
                          f"({s:.5f}); reprocess after the move sheet exists")
        written = []
        for frame, name, out in zip(frames, asset["frames"], asset["outputs"]):
            if frame is None:
                continue
            center = name in hc["center_frames"]
            fs = fit_scale(frame, center, hc["canvas"], hc["baseline_y"], hc["anchor_x"])
            use = s
            if fs < s:
                use = fs
                self.log.warn(f"[{name}] too big for {hc['canvas']}px canvas at common scale -> individual scale {fs:.5f} "
                              f"({fs / s:.0%} of common)")
            img, _ = render_frame(frame, use, hc["colors"], hc["canvas"], hc["baseline_y"], hc["anchor_x"],
                                  center, self.outline, self.log, name)
            if img is not None:
                written.append(save(img, self.out_root, out["path"]))
                if name == hc["scale_frame"]:
                    bb = mask_bbox(alpha_mask(img, 1))
                    self.log.info(f"  {name}: final height {bb[3] - bb[1] + 1}px (target {hc['target_height']})")
        # hero avatar fallback when no concept raw exists
        if asset["id"] == hc["scale_sheet"] and not self.has_raw("hero_concept"):
            av = self.m["by_id"]["hero_concept"]["outputs"][0]
            idle_png = os.path.join(self.out_root, asset["outputs"][0]["path"])
            if os.path.exists(idle_png):
                with Image.open(idle_png) as im:
                    written.append(save(avatar_from_frame_png(im.convert("RGBA"), av["size"][0]), self.out_root, av["path"]))
        return written

    def process_concept(self, asset):
        frames = slice_sheet(self.load_raw(asset["id"]), 1, self.log, asset["id"])
        f = maybe_flip(frames[0]["img"], asset)
        if f is None:
            return []
        out = asset["outputs"][0]
        av = make_avatar(f, out["size"][0], self.cfg["avatar"]["colors"], self.outline, "head")
        return [save(av, self.out_root, out["path"])]

    # -- boss
    def process_boss(self, asset):
        bc = self.cfg["boss"]
        frames = self.frames_of(asset)
        idle = frames[0]
        if idle is None:
            self.log.warn(f"[{asset['id']}] idle frame empty; cannot scale")
            return []
        s_target = (asset["target_height"] - 2) / idle.size[1]
        s = s_target
        for f in frames:
            if f is not None:
                s = min(s, fit_scale(f, False, bc["canvas"], bc["baseline_y"], bc["anchor_x"]))
        if s < s_target:
            self.log.warn(f"[{asset['id']}] common scale clamped to {s / s_target:.0%} of target so all frames fit")
        written = []
        for frame, name, out in zip(frames, asset["frames"], asset["outputs"]):
            if frame is None:
                continue
            img, _ = render_frame(frame, s, bc["colors"], bc["canvas"], bc["baseline_y"], bc["anchor_x"],
                                  False, self.outline, self.log, f"{asset['id']}:{name}")
            if img is not None:
                written.append(save(img, self.out_root, out["path"]))
        av = [o for o in asset["outputs"] if o["role"] == "avatar"]
        if av:
            img = make_avatar(idle, av[0]["size"][0], bc["colors"], self.outline, "upper")
            written.append(save(img, self.out_root, av[0]["path"]))
        return written

    # -- icons
    def process_icons(self, asset):
        ic = self.cfg["icon"]
        size, inner = ic["size"], ic["size"] - 2
        written = []
        for frame, out in zip(self.frames_of(asset), asset["outputs"]):
            if frame is None:
                continue
            w, h = frame.size
            s = inner / max(w, h)
            small = pixelate(frame, s, ic["colors"])
            canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            canvas.paste(small, ((size - small.width) // 2, (size - small.height) // 2))
            written.append(save(add_outline(canvas, self.outline), self.out_root, out["path"]))
        return written

    # -- backgrounds / art
    def process_opaque(self, asset):
        bc = self.cfg["background"]
        tw, th = bc["size"]
        with Image.open(self.raw_path(asset["id"])) as im:
            img = im.convert("RGB")
        s = max(tw / img.width, th / img.height)
        img = img.resize((max(tw, round(img.width * s)), max(th, round(img.height * s))), Image.Resampling.LANCZOS)
        left, top = (img.width - tw) // 2, (img.height - th) // 2
        img = img.crop((left, top, left + tw, top + th))
        img = img.quantize(colors=bc["colors"], method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
        return [save(img, self.out_root, asset["outputs"][0]["path"])]

    def process(self, aid):
        a = self.m["by_id"][aid]
        if not self.has_raw(aid):
            self.log.info(f"[{aid}] no raw image ({self.raw_path(aid)}), skipped")
            return None
        self.log.info(f"[{aid}] processing")
        kind, group = a["kind"], a.get("group")
        if kind == "concept":
            return self.process_concept(a)
        if kind == "reference":
            return []
        if kind == "sheet" and group == "hero":
            return self.process_hero_sheet(a)
        if kind == "sheet" and group == "boss":
            return self.process_boss(a)
        if kind == "icon_sheet":
            return self.process_icons(a)
        if kind in ("background", "art"):
            return self.process_opaque(a)
        self.log.warn(f"[{aid}] unknown kind {kind}")
        return []


def expand_ids(manifest, ids):
    """A new hero move sheet changes the common hero scale -> reprocess all hero sheets."""
    ids = list(ids)
    scale_sheet = manifest["processing"]["hero"]["scale_sheet"]
    if scale_sheet in ids:
        for a in manifest["assets"]:
            if a["kind"] == "sheet" and a.get("group") == "hero" and a["id"] not in ids:
                ids.append(a["id"])
    order = [a["id"] for a in manifest["assets"]]
    return sorted(set(ids), key=order.index)


def process_ids(ids=None, raw_dir=CACHE_DIR, out_root=ROOT, manifest=None, log=None):
    manifest = manifest or load_manifest()
    ids = [a["id"] for a in manifest["assets"]] if not ids else expand_ids(manifest, ids)
    p = Processor(manifest, raw_dir, out_root, log)
    results = {}
    for aid in ids:
        try:
            results[aid] = p.process(aid)
        except Exception as e:  # keep going with the others
            p.log.warn(f"[{aid}] processing FAILED: {type(e).__name__}: {e}")
            results[aid] = None
    return results, p.log


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--only", help="comma-separated asset ids")
    ap.add_argument("--raw-dir", default=CACHE_DIR, help="folder with raw <id>.png (default tools/ai_assets/cache)")
    ap.add_argument("--out-root", default=ROOT, help="root that output paths are relative to (default project root)")
    ap.add_argument("--manifest", default=MANIFEST_PATH)
    args = ap.parse_args(argv)
    manifest = load_manifest(args.manifest)
    ids = [s.strip() for s in args.only.split(",") if s.strip()] if args.only else None
    if ids:
        bad = [i for i in ids if i not in manifest["by_id"]]
        if bad:
            sys.exit(f"Unknown id(s): {bad}")
    results, log = process_ids(ids, args.raw_dir, args.out_root, manifest)
    done = [k for k, v in results.items() if v is not None]
    files = sum(len(v) for v in results.values() if v)
    print(f"\nProcessed {len(done)} asset(s), wrote {files} file(s), {len(log.warnings)} warning(s).")
    failed = [m for m in log.warnings if "FAILED" in m]
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
