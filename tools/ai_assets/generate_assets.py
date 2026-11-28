#!/usr/bin/env python3
"""Generate Golden Hero art with the OpenAI Images API (official `openai` SDK),
cache raw images, then call process_sprites for every new image.

  python tools/ai_assets/generate_assets.py --dry-run          # prompts + cost, NO API calls
  python tools/ai_assets/generate_assets.py                    # generate everything missing
  python tools/ai_assets/generate_assets.py --only hero_concept,hero_reference
  python tools/ai_assets/generate_assets.py --max-count 2 --budget 1.0
  python tools/ai_assets/generate_assets.py --only hanoi --force --quality high

API key: OPENAI_API_KEY from the environment or from <project>/.env (KEY=VALUE).
Model precedence : --model > asset.model > env OPENAI_IMAGE_MODEL > manifest default (gpt-image-1.5)
Quality precedence: --quality > env OPENAI_IMAGE_QUALITY > asset.quality
gpt-image-2 does not support transparent backgrounds: transparent assets fall back to gpt-image-1.5.
"""
import argparse
import base64
import concurrent.futures as cf
import datetime as dt
import hashlib
import json
import os
import random
import re
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import process_sprites as ps  # noqa: E402

CACHE_DIR = os.path.join(HERE, "cache")
INDEX_PATH = os.path.join(CACHE_DIR, "index.json")
LOG_PATH = os.path.join(HERE, "generation_log.jsonl")
ENV_PATH = os.path.join(ROOT, ".env")

TRANSPARENT_OK = {"gpt-image-1", "gpt-image-1.5", "gpt-image-1-mini"}
FALLBACK_TRANSPARENT_MODEL = "gpt-image-1.5"

# ---------------------------------------------------------------------------
# Conservative price estimates (USD per image, quality=medium). Edit freely.
PRICE_MEDIUM = {
    "gpt-image-1.5": {"1024x1024": 0.05, "1536x1024": 0.075, "1024x1536": 0.075},
    "gpt-image-2": {"1024x1024": 0.06, "1536x1024": 0.09, "1024x1536": 0.09},
    "gpt-image-1": {"1024x1024": 0.05, "1536x1024": 0.075, "1024x1536": 0.075},
}
QUALITY_MULT = {"low": 0.25, "medium": 1.0, "high": 4.0}
EDIT_PER_INPUT_IMAGE = 0.02          # images.edit: extra per reference image
HIGH_FIDELITY_EXTRA = 0.03           # extra when --input-fidelity high
UNKNOWN_PRICE = 0.10                 # unknown model/size -> assume this at medium


def estimate_cost(model, size, quality, n_refs=0, input_fidelity=None):
    base = PRICE_MEDIUM.get(model, {}).get(size, UNKNOWN_PRICE)
    c = base * QUALITY_MULT.get(quality, 4.0) + EDIT_PER_INPUT_IMAGE * n_refs
    if n_refs and input_fidelity == "high":
        c += HIGH_FIDELITY_EXTRA * n_refs
    return round(c, 4)


# --------------------------------------------------------------------------- secrets

def load_dotenv(path=ENV_PATH):
    """Minimal KEY=VALUE parser; does not override variables already set."""
    if not os.path.exists(path):
        return
    with open(path, encoding="utf-8-sig") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            k = k.strip()
            if k.startswith("export "):
                k = k[7:].strip()
            v = v.strip()
            if len(v) >= 2 and v[0] == v[-1] and v[0] in "\"'":
                v = v[1:-1]
            if k and k not in os.environ and v:
                os.environ[k] = v


_KEY_RE = re.compile(r"(sk-[A-Za-z0-9_\-]{4})[A-Za-z0-9_\-]+")


def mask_secrets(text):
    text = str(text)
    key = os.environ.get("OPENAI_API_KEY", "")
    if key and len(key) > 6:
        text = text.replace(key, "***")
    return _KEY_RE.sub(r"\1***", text)


# --------------------------------------------------------------------------- prompts / hashing

def build_prompt(asset, style):
    subject = asset["prompt"].replace("{HERO}", style["hero"])
    kind = asset["kind"]
    suffix_key = {"concept": "single_sprite", "reference": "reference_sheet", "sheet": "sprite_sheet",
                  "icon_sheet": "icon_sheet", "background": "background", "art": "key_art"}[kind]
    n = len(asset.get("frames") or []) or 4
    parts = [subject]
    if asset.get("depends_on"):
        parts.append(style["reference_edit"])
    parts.append(style["suffixes"][suffix_key].replace("{n}", str(n)))
    parts.append(style["global_style"])
    return " ".join(parts)


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def job_hash(job, ref_hash):
    s = "\n".join([job["model"], job["size"], job["quality"], job["background"],
                   job.get("input_fidelity") or "", job["prompt"], ref_hash or ""])
    return hashlib.sha256(s.encode("utf-8")).hexdigest()


def load_index():
    try:
        with open(INDEX_PATH, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_index(idx):
    os.makedirs(CACHE_DIR, exist_ok=True)
    tmp = INDEX_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(idx, f, indent=2)
    os.replace(tmp, INDEX_PATH)


_log_lock = threading.Lock()


def log_event(**kw):
    rec = {"timestamp": dt.datetime.now().isoformat(timespec="seconds")}
    rec.update(kw)
    if rec.get("error"):
        rec["error"] = mask_secrets(rec["error"])[:800]
    with _log_lock, open(LOG_PATH, "a", encoding="utf-8") as f:
        f.write(json.dumps(rec, ensure_ascii=False) + "\n")


# --------------------------------------------------------------------------- jobs

def resolve_job(asset, manifest, style, args):
    d = manifest.get("defaults", {})
    model = args.model or asset.get("model") or os.environ.get("OPENAI_IMAGE_MODEL") or d.get("model", "gpt-image-1.5")
    quality = args.quality or os.environ.get("OPENAI_IMAGE_QUALITY") or asset.get("quality") or d.get("quality", "medium")
    background = asset.get("background", "transparent")
    note = None
    if background == "transparent" and model not in TRANSPARENT_OK:
        note = f"{model} has no transparent background -> using {FALLBACK_TRANSPARENT_MODEL}"
        model = FALLBACK_TRANSPARENT_MODEL
    return {
        "id": asset["id"], "kind": asset["kind"], "model": model, "size": asset.get("size", "1024x1024"),
        "quality": quality, "background": background, "depends_on": asset.get("depends_on"),
        "input_fidelity": args.input_fidelity if asset.get("depends_on") else None,
        "prompt": build_prompt(asset, style), "note": note,
        "est": estimate_cost(model, asset.get("size", "1024x1024"), quality,
                             1 if asset.get("depends_on") else 0,
                             args.input_fidelity if asset.get("depends_on") else None),
    }


class Transient(Exception):
    pass


def call_api(client, job, ref_path, tries=3, timeout=300):
    """One image via images.generate or images.edit (with reference). Returns PNG bytes."""
    import openai
    kwargs = dict(model=job["model"], prompt=job["prompt"], size=job["size"], quality=job["quality"],
                  background=job["background"], output_format="png", n=1, timeout=timeout)
    last = None
    for attempt in range(tries):
        try:
            if ref_path:
                if job.get("input_fidelity"):
                    kwargs["input_fidelity"] = job["input_fidelity"]
                with open(ref_path, "rb") as fh:
                    resp = client.images.edit(image=[fh], **kwargs)
            else:
                resp = client.images.generate(**kwargs)
            b64 = resp.data[0].b64_json
            if not b64:
                raise RuntimeError("response contained no b64_json image")
            return base64.b64decode(b64)
        except (openai.RateLimitError, openai.APITimeoutError, openai.APIConnectionError,
                openai.InternalServerError) as e:
            last = e
        except openai.APIStatusError as e:
            if e.status_code in (408, 409, 429) or e.status_code >= 500:
                last = e
            else:
                raise RuntimeError(f"HTTP {e.status_code}: {mask_secrets(e.message)}") from None
        if attempt < tries - 1:
            wait = 4 * (2 ** attempt) + random.uniform(0, 2)
            print(f"  [{job['id']}] transient error ({type(last).__name__}), retry in {wait:.0f}s")
            time.sleep(wait)
    raise RuntimeError(f"gave up after {tries} tries: {type(last).__name__}: {mask_secrets(last)}")


# --------------------------------------------------------------------------- main

def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dry-run", action="store_true", help="print final prompts + estimated cost, no API calls")
    ap.add_argument("--only", help="comma-separated asset ids")
    ap.add_argument("--max-count", type=int, default=None, help="generate at most N images this run")
    ap.add_argument("--budget", type=float, default=5.0, help="USD cap for this run's estimated spend (default 5.0)")
    ap.add_argument("--concurrency", type=int, default=3)
    ap.add_argument("--force", action="store_true", help="regenerate even if cached with the same hash")
    ap.add_argument("--model", help="override model for every asset")
    ap.add_argument("--quality", choices=["low", "medium", "high"], help="override quality for every asset")
    ap.add_argument("--input-fidelity", choices=["low", "high"], default=None,
                    help="images.edit input_fidelity for depends_on assets (default: not sent)")
    ap.add_argument("--no-process", action="store_true", help="do not run process_sprites afterwards")
    ap.add_argument("--manifest", default=ps.MANIFEST_PATH)
    args = ap.parse_args(argv)

    load_dotenv()
    manifest = ps.load_manifest(args.manifest)
    style = ps.load_json(ps.STYLE_PATH)
    order = [a["id"] for a in manifest["assets"]]
    ids = order
    if args.only:
        ids = [s.strip() for s in args.only.split(",") if s.strip()]
        bad = [i for i in ids if i not in manifest["by_id"]]
        if bad:
            print(f"Unknown asset id(s): {bad}\nValid: {', '.join(order)}")
            return 2
        ids = sorted(set(ids), key=order.index)

    jobs = {i: resolve_job(manifest["by_id"][i], manifest, style, args) for i in ids}
    index = load_index()

    def cached(job):
        """True if the raw exists and its stored hash matches the current request."""
        p = os.path.join(CACHE_DIR, job["id"] + ".png")
        ent = index.get(job["id"])
        if not ent or not os.path.exists(p):
            return False
        ref_hash = ""
        if job["depends_on"]:
            rp = os.path.join(CACHE_DIR, job["depends_on"] + ".png")
            if not os.path.exists(rp):
                return False
            ref_hash = sha256_file(rp)
        return ent.get("hash") == job_hash(job, ref_hash)

    # ---- dry run
    if args.dry_run:
        total = 0.0
        todo = 0
        for i in ids:
            j = jobs[i]
            hit = (not args.force) and cached(j)
            api = "images.edit(ref=" + j["depends_on"] + ")" if j["depends_on"] else "images.generate"
            print(f"=== [{i}] kind={j['kind']} model={j['model']} size={j['size']} quality={j['quality']} "
                  f"background={j['background']} via {api} est=${j['est']:.3f}" + ("  [CACHED - skip]" if hit else ""))
            if j["note"]:
                print(f"    note: {j['note']}")
            print("    " + j["prompt"] + "\n")
            if not hit:
                total += j["est"]
                todo += 1
        print(f"{len(ids)} asset(s), {todo} to generate, estimated cost ${total:.2f} (budget ${args.budget:.2f})")
        if args.max_count is not None:
            print(f"--max-count {args.max_count} would limit this run.")
        return 0

    key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not key:
        print("OPENAI_API_KEY is not set (environment or .env at project root). Nothing generated.")
        return 1
    try:
        from openai import OpenAI
    except ImportError:
        print("The `openai` package is required: pip install openai")
        return 1
    client = OpenAI(api_key=key, max_retries=0, timeout=300)  # we do our own retries
    os.makedirs(CACHE_DIR, exist_ok=True)

    # ---- scheduler with dependency ordering
    status = {}            # id -> cached | ok | failed | skipped
    reason = {}
    spent = 0.0
    reserved = 0.0
    started = 0
    new_ids = []
    lock = threading.Lock()
    pending = list(ids)

    def dep_state(j):
        d = j["depends_on"]
        if not d:
            return "ready"
        if d in status:
            return "ready" if status[d] in ("ok", "cached") else "blocked"
        if d in pending or d in running.values():
            return "wait"
        # dependency not part of this run: needs a raw image already
        return "ready" if os.path.exists(os.path.join(CACHE_DIR, d + ".png")) else "missing"

    def worker(j):
        ref = os.path.join(CACHE_DIR, j["depends_on"] + ".png") if j["depends_on"] else None
        ref_hash = sha256_file(ref) if ref else ""
        h = job_hash(j, ref_hash)
        t0 = time.time()
        data = call_api(client, j, ref)
        out = os.path.join(CACHE_DIR, j["id"] + ".png")
        tmp = out + ".tmp"
        with open(tmp, "wb") as f:
            f.write(data)
        from PIL import Image
        with Image.open(tmp) as im:   # make sure it decodes
            im.load()
            info = {"w": im.width, "h": im.height, "mode": im.mode}
        os.replace(tmp, out)
        with lock:
            index[j["id"]] = {"hash": h, "model": j["model"], "size": j["size"], "quality": j["quality"],
                              "background": j["background"], "depends_on": j["depends_on"], "ref_hash": ref_hash,
                              "created": dt.datetime.now().isoformat(timespec="seconds"), "image": info,
                              "prompt": j["prompt"]}
            save_index(index)
        return time.time() - t0

    running = {}           # future -> id
    with cf.ThreadPoolExecutor(max_workers=max(1, args.concurrency)) as ex:
        while pending or running:
            progressed = False
            for i in list(pending):
                j = jobs[i]
                st = dep_state(j)
                if st == "wait":
                    continue
                if st in ("blocked", "missing"):
                    pending.remove(i)
                    status[i] = "skipped"
                    reason[i] = (f"reference '{j['depends_on']}' failed/skipped" if st == "blocked"
                                 else f"reference '{j['depends_on']}' has no raw image")
                    print(f"[{i}] SKIPPED: {reason[i]}")
                    log_event(id=i, model=j["model"], size=j["size"], quality=j["quality"], est_cost=0,
                              status="skipped", error=reason[i])
                    progressed = True
                    continue
                if not args.force and cached(j):
                    pending.remove(i)
                    status[i] = "cached"
                    print(f"[{i}] cached (hash unchanged), skip")
                    progressed = True
                    continue
                if len(running) >= max(1, args.concurrency):
                    break
                if args.max_count is not None and started >= args.max_count:
                    pending.remove(i)
                    status[i] = "skipped"
                    reason[i] = f"--max-count {args.max_count} reached"
                    print(f"[{i}] SKIPPED: {reason[i]}")
                    progressed = True
                    continue
                if spent + reserved + j["est"] > args.budget + 1e-9:
                    pending.remove(i)
                    status[i] = "skipped"
                    reason[i] = f"budget: ${spent + reserved:.2f} + ${j['est']:.3f} would exceed ${args.budget:.2f}"
                    print(f"[{i}] SKIPPED: {reason[i]}")
                    log_event(id=i, model=j["model"], size=j["size"], quality=j["quality"], est_cost=j["est"],
                              status="skipped_budget")
                    progressed = True
                    continue
                pending.remove(i)
                reserved += j["est"]
                started += 1
                if j["note"]:
                    print(f"[{i}] note: {j['note']}")
                print(f"[{i}] generating ({j['model']}, {j['size']}, {j['quality']}, "
                      f"{'edit' if j['depends_on'] else 'generate'}) est ${j['est']:.3f}")
                running[ex.submit(worker, j)] = i
                progressed = True
            if running and not progressed:
                done, _ = cf.wait(list(running), return_when=cf.FIRST_COMPLETED)
                for fut in done:
                    i = running.pop(fut)
                    j = jobs[i]
                    reserved -= j["est"]
                    try:
                        secs = fut.result()
                        spent += j["est"]
                        status[i] = "ok"
                        new_ids.append(i)
                        print(f"[{i}] OK in {secs:.0f}s")
                        log_event(id=i, model=j["model"], size=j["size"], quality=j["quality"], est_cost=j["est"],
                                  status="ok", error=None)
                    except Exception as e:
                        msg = mask_secrets(f"{type(e).__name__}: {e}")
                        status[i] = "failed"
                        reason[i] = msg
                        # a request that reached the server may still be billed; count it conservatively
                        spent += j["est"] if "HTTP 4" not in msg else 0
                        print(f"[{i}] FAILED: {msg}")
                        log_event(id=i, model=j["model"], size=j["size"], quality=j["quality"], est_cost=j["est"],
                                  status="failed", error=msg)
            elif not running and not progressed and pending:
                # nothing runnable (should not happen); avoid an infinite loop
                for i in pending:
                    status[i] = "skipped"
                    reason[i] = "unresolvable dependency"
                pending.clear()

    # ---- post-process new raws
    if new_ids and not args.no_process:
        print("\nProcessing new images ...")
        try:
            ps.process_ids(new_ids)
        except Exception as e:
            print(f"process_sprites failed: {type(e).__name__}: {e}  (raws are kept in cache/)")

    # ---- summary
    print("\n===== SUMMARY =====")
    for i in ids:
        st = status.get(i, "?")
        extra = f"  ({reason[i]})" if i in reason else ""
        print(f"  {i:<20} {st}{extra}")
    n_ok = sum(1 for s in status.values() if s == "ok")
    n_cached = sum(1 for s in status.values() if s == "cached")
    n_fail = sum(1 for s in status.values() if s == "failed")
    print(f"generated {n_ok}, cached {n_cached}, failed {n_fail}, skipped "
          f"{sum(1 for s in status.values() if s == 'skipped')}; estimated spend this run ${spent:.2f}")
    if n_ok == 0 and n_cached < len(ids):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
