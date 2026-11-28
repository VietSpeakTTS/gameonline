#!/usr/bin/env python3
"""Golden Hero - Monster War: procedural retro audio generator (stdlib only).

Synthesizes every SFX and music loop used by the game as mono 16-bit 32 kHz WAV.
All melodies are generated procedurally from fixed seeds (original material).

Run:  python tools/build/make_audio.py      (cwd does not matter)
"""
import array
import math
import os
import random
import struct  # noqa: F401  (kept for parity with older tooling)
import time
import wave

SR = 32000
TAU = 2.0 * math.pi
PEAK = 0.7  # ~ -3 dBFS
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUS_DIR = os.path.join(ROOT, "assets", "music")
RNG = random.Random(20261128)


def mtof(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


# ============================================================ basic DSP
def zeros(dur):
    return [0.0] * int(round(dur * SR))


def white(n, hold=1, rng=RNG):
    out = [0.0] * n
    v = 0.0
    for i in range(n):
        if i % hold == 0:
            v = rng.uniform(-1.0, 1.0)
        out[i] = v
    return out


def lowpass(sig, fc0, fc1=None):
    out = [0.0] * len(sig)
    y = 0.0
    n = len(sig)
    if fc1 is None or fc1 == fc0:
        a = 1.0 - math.exp(-TAU * fc0 / SR)
        for i, x in enumerate(sig):
            y += a * (x - y)
            out[i] = y
    else:
        r = fc1 / fc0
        for i, x in enumerate(sig):
            a = 1.0 - math.exp(-TAU * fc0 * r ** (i / n) / SR)
            y += a * (x - y)
            out[i] = y
    return out


def highpass(sig, fc):
    lp = lowpass(sig, fc)
    return [x - y for x, y in zip(sig, lp)]


def peak_of(sig):
    return max((abs(s) for s in sig), default=0.0)


def norm(sig, peak=1.0):
    p = peak_of(sig)
    if p <= 1e-12:
        return sig
    g = peak / p
    return [s * g for s in sig]


def env_curve(n, attack, decay, env):
    """Envelope list: custom env(t) or linear attack + (1-t)^decay."""
    a = max(1, int(attack * SR))
    out = [0.0] * n
    for i in range(n):
        t = i / n
        if env is not None:
            e = env(t)
        else:
            e = (1.0 - t) ** decay if decay else 1.0
        if i < a:
            e *= i / a
        out[i] = e
    return out


def osc(f0, f1=None, dur=0.1, shape="pulse", vol=0.5, duty=0.5, duty1=None, curve="exp",
        vib=0.0, vib_rate=6.0, jitter=0.0, attack=0.002, decay=1.0, env=None, fenv=None):
    """Swept oscillator. shape: pulse/tri/tri4/saw/sine. fenv(t) multiplies frequency."""
    n = int(dur * SR)
    f1 = f0 if f1 is None else f1
    duty1 = duty if duty1 is None else duty1
    e = env_curve(n, attack, decay, env)
    out = [0.0] * n
    ph = 0.0
    jv = 0.0
    ratio = f1 / f0
    for i in range(n):
        t = i / n
        f = f0 * ratio ** t if curve == "exp" else f0 + (f1 - f0) * t
        if fenv is not None:
            f *= fenv(t)
        if vib:
            f *= 1.0 + vib * math.sin(TAU * vib_rate * i / SR)
        if jitter:
            if i % 48 == 0:
                jv = RNG.uniform(-jitter, jitter)
            f *= 1.0 + jv
        ph += f / SR
        ph -= int(ph)
        if shape == "pulse":
            d = duty + (duty1 - duty) * t
            s = (1.0 if ph < d else -1.0) - (2.0 * d - 1.0)
        elif shape == "tri":
            s = 4.0 * abs(ph - 0.5) - 1.0
        elif shape == "tri4":
            s = (int((4.0 * abs(ph - 0.5)) * 7.999) - 7.5) / 7.5
        elif shape == "saw":
            s = 2.0 * ph - 1.0
        else:
            s = math.sin(TAU * ph)
        out[i] = s * vol * e[i]
    return out


def noise(dur, vol=0.5, hold=1, decay=1.0, lp=None, lp1=None, hp=None, attack=0.001, env=None):
    n = int(dur * SR)
    s = white(n, hold)
    if lp:
        s = lowpass(s, lp, lp1)
    if hp:
        s = highpass(s, hp)
    s = norm(s, 1.0)
    e = env_curve(n, attack, decay, env)
    return [x * vol * g for x, g in zip(s, e)]


def crackle(dur, density=0.004, vol=0.6, decay=1.0):
    n = int(dur * SR)
    out = [0.0] * n
    i = 0
    while i < n:
        t = i / n
        if RNG.random() < density * (1.0 - t) ** decay:
            amp = RNG.uniform(0.3, 1.0) * vol * RNG.choice((-1, 1))
            ln = RNG.randint(20, 90)
            for k in range(ln):
                if i + k < n:
                    out[i + k] += amp * (1.0 - k / ln) ** 2 * (1 if k % 2 == 0 else -0.6)
            i += ln
        i += 1
    return out


def am(sig, rate, depth, rate1=None):
    n = len(sig)
    rate1 = rate if rate1 is None else rate1
    out = [0.0] * n
    ph = 0.0
    for i, x in enumerate(sig):
        ph += (rate + (rate1 - rate) * i / n) / SR
        out[i] = x * (1.0 - depth * 0.5 * (1.0 + math.sin(TAU * ph)))
    return out


def random_swell(sig, seg=0.08, lo=0.3):
    n = len(sig)
    step = max(1, int(seg * SR))
    pts = [RNG.uniform(lo, 1.0) for _ in range(n // step + 2)]
    out = [0.0] * n
    for i, x in enumerate(sig):
        k, f = divmod(i, step)
        out[i] = x * (pts[k] + (pts[k + 1] - pts[k]) * f / step)
    return out


def mixl(dur, *items):
    """items: (signal, start_seconds, gain)"""
    out = zeros(dur)
    L = len(out)
    for sig, at, g in items:
        o = int(at * SR)
        if o >= L:
            continue
        m = min(len(sig), L - o)
        out[o:o + m] = [a + b * g for a, b in zip(out[o:o + m], sig[:m])]
    return out


def cat(*sigs):
    out = []
    for s in sigs:
        out.extend(s)
    return out


def fade(sig, fin=0.003, fout=0.004):
    n = len(sig)
    a = max(1, int(fin * SR))
    b = max(1, int(fout * SR))
    out = list(sig)
    for i in range(min(a, n)):
        out[i] *= i / a
    for i in range(min(b, n)):
        out[n - 1 - i] *= i / b
    return out


def write_wav(path, sig):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = array.array("h", (int(round(max(-1.0, min(1.0, s)) * 32767)) for s in sig))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def save_sfx(name, sig, fades=True):
    if fades:
        sig = fade(sig, 0.003, 0.004)
    write_wav(os.path.join(SFX_DIR, name + ".wav"), norm(sig, PEAK))


# ============================================================ SFX building blocks
def sub(f0, f1, dur, vol=1.0, decay=1.3, env=None):
    return osc(f0, f1, dur, "sine", vol, decay=decay, env=env)


def explosion(dur=0.7, bright=5000, low=220, subvol=0.9):
    return mixl(dur,
                (noise(dur, 1.0, hold=3, lp=bright, lp1=low, decay=1.6), 0, 0.9),
                (noise(0.08, 0.8, hp=1000, decay=2.0), 0, 0.6),
                (sub(100, 36, dur, subvol, decay=1.4), 0, 1.0),
                (crackle(dur * 0.7, 0.006, 0.5), 0.05, 1.0))


def explosion_big_sig():
    d = 1.5
    return mixl(d,
                (explosion(1.0, 6500, 200, 0.6), 0, 1.0),
                (explosion(0.9, 3500, 150, 0.4), 0.22, 0.8),
                (sub(72, 28, 1.5, 1.15, decay=1.1), 0, 1.0),
                (noise(1.5, 0.6, hold=2, lp=320, decay=1.3, attack=0.02), 0, 1.0),
                (crackle(1.2, 0.008, 0.45), 0.1, 1.0))


def bell(t):
    return math.sin(math.pi * t) ** 0.7


def note_seq(events, step, total, shape="pulse", vol=0.5, duty=0.5, decay=0.6, vib=0.0,
             vib_rate=6.0, gate=0.95):
    """events: (step_index, length_steps, midi)"""
    items = []
    for s, ln, m in events:
        dur = ln * step * gate
        items.append((osc(mtof(m), None, dur, shape, vol, duty=duty, decay=decay, vib=vib,
                          vib_rate=vib_rate, attack=0.004), s * step, 1.0))
    return mixl(total, *items)


def make_skate():
    n = int(0.5 * SR)
    xf = int(0.08 * SR)
    rumble = norm(lowpass(white(n + xf, 2), 160), 1.0)
    grit = norm(highpass(lowpass(white(n + xf), 5000), 1500), 1.0)
    raw = [r * 0.8 + g * 0.12 for r, g in zip(rumble, grit)]
    out = [0.0] * n
    for i in range(n):
        out[i] = raw[i]
    for i in range(xf):  # crossfade the extra tail into the head -> seamless loop
        w = i / xf
        out[i] = raw[i] * w + raw[n + i] * (1.0 - w)
    # periodic wheel seams (8 per loop) + AM at 4 Hz (2 full cycles per loop)
    period = n // 8
    click = osc(150, 90, 0.018, "sine", 0.5, decay=2.0)
    for k in range(8):
        o = k * period
        for j, c in enumerate(click):
            out[(o + j) % n] += c
    for i in range(n):
        out[i] *= 0.75 + 0.25 * math.sin(TAU * 4.0 * i / SR)
    return out


def build_sfx():
    S = {}
    S["ui_move"] = osc(1320, None, 0.045, "pulse", 0.6, duty=0.25, decay=1.0)
    S["ui_confirm"] = mixl(0.2,
                           (osc(988, None, 0.06, "pulse", 0.6, duty=0.5, decay=0.3), 0, 1),
                           (osc(1480, None, 0.13, "pulse", 0.6, duty=0.25, decay=1.3), 0.06, 1),
                           (osc(740, None, 0.13, "tri", 0.4, decay=1.3), 0.06, 1))
    S["ui_back"] = mixl(0.17,
                        (osc(880, None, 0.05, "pulse", 0.6, duty=0.5, decay=0.3), 0, 1),
                        (osc(587, None, 0.11, "pulse", 0.6, duty=0.25, decay=1.5), 0.055, 1))
    S["skate"] = make_skate()
    S["skate_brake"] = mixl(0.45,
                            (osc(2700, 2150, 0.45, "pulse", 0.4, duty=0.25, vib=0.03, vib_rate=37, decay=0.8), 0, 1),
                            (noise(0.45, 0.6, hp=2500, decay=0.9), 0, 1),
                            (noise(0.4, 0.5, hold=2, lp=450, decay=1.0), 0, 1))
    S["jump"] = mixl(0.2,
                     (osc(260, 900, 0.2, "pulse", 0.5, duty=0.25, decay=0.6), 0, 1),
                     (osc(130, 450, 0.2, "tri", 0.4, decay=0.6), 0, 1))
    S["land"] = mixl(0.2, (sub(150, 45, 0.16, 1.0, 1.5), 0, 1),
                     (noise(0.08, 0.5, lp=1200, decay=2), 0, 1))
    S["punch"] = mixl(0.17, (noise(0.05, 0.8, lp=4000, decay=2), 0, 1),
                      (sub(200, 60, 0.15, 1.0, 1.6), 0.004, 1),
                      (osc(400, 150, 0.06, "pulse", 0.3), 0, 1))
    S["kick"] = mixl(0.27, (noise(0.09, 0.45, lp=800, lp1=4500, decay=0, attack=0.06), 0, 1),
                     (sub(190, 50, 0.17, 1.0, 1.5), 0.08, 1),
                     (noise(0.06, 0.7, lp=3000, decay=2), 0.08, 1))
    S["hit_light"] = mixl(0.09, (noise(0.06, 0.8, hp=1500, decay=2.5), 0, 1),
                          (osc(700, 250, 0.07, "pulse", 0.4, decay=1.5), 0, 1))
    S["hit_heavy"] = mixl(0.32, (noise(0.28, 0.8, hold=2, lp=6000, lp1=500, decay=1.8), 0, 1),
                          (sub(160, 40, 0.3, 1.0, 1.4), 0, 1),
                          (osc(320, 70, 0.15, "pulse", 0.35), 0, 1))
    S["crit"] = mixl(0.65, (noise(0.03, 1.0, hp=2000, decay=1), 0, 1),
                     (sub(220, 70, 0.1, 0.7, 1.5), 0, 1),
                     (osc(2093, None, 0.6, "sine", 0.5, decay=2.0, vib=0.004, vib_rate=7), 0.01, 1),
                     (osc(3136, None, 0.5, "sine", 0.35, decay=2.5), 0.01, 1),
                     (osc(4186, None, 0.35, "pulse", 0.12, duty=0.125, decay=3.0), 0.01, 1))
    S["block"] = mixl(0.32, (noise(0.012, 0.8, hp=3000, decay=1), 0, 1),
                      *[(osc(f, None, 0.3, "sine", v, decay=k), 0, 1)
                        for f, v, k in ((1720, 0.5, 3.0), (2655, 0.4, 4.0), (3910, 0.3, 5.0), (5235, 0.2, 6.0))])
    S["blaster"] = mixl(0.17, (osc(1500, 280, 0.16, "pulse", 0.6, duty=0.5, decay=1.0), 0, 1),
                        (osc(750, 140, 0.16, "pulse", 0.3, duty=0.25), 0, 1),
                        (noise(0.03, 0.4, hp=3000, decay=2), 0, 1))
    S["laser_gun"] = mixl(0.26, (osc(2800, 500, 0.25, "pulse", 0.5, duty=0.125, vib=0.08, vib_rate=60, decay=1.2), 0, 1),
                          (osc(1400, 250, 0.25, "sine", 0.5, decay=1.2), 0, 1))
    S["electric_gun"] = mixl(0.42, (osc(110, 90, 0.4, "saw", 0.5, jitter=0.4, decay=0.8), 0, 1),
                             (osc(220, 180, 0.4, "pulse", 0.3, duty=0.3, jitter=0.5, decay=0.8), 0, 1),
                             (crackle(0.4, 0.02, 0.8), 0, 1),
                             (am(noise(0.4, 0.35, hp=4000, decay=1.0), 30, 0.8), 0, 1))
    ice = [(osc(f, None, 0.14, "sine", 0.35, decay=2.5), k * 0.033, 1)
           for k, f in enumerate(RNG.uniform(2200, 5200) for _ in range(9))]
    S["ice_gun"] = mixl(0.45, (noise(0.4, 0.45, hp=5000, decay=1.5), 0, 1),
                        (osc(1800, 3600, 0.2, "tri", 0.3, decay=1.0), 0, 1), *ice)
    S["plasma_cannon"] = mixl(0.6, (osc(90, 300, 0.55, "saw", 0.6, vib=0.2, vib_rate=25, decay=1.0), 0, 1),
                              (osc(600, 120, 0.4, "pulse", 0.4, duty=0.25), 0, 1),
                              (noise(0.55, 0.6, lp=3000, lp1=300, decay=1.5), 0, 1),
                              (sub(110, 45, 0.45, 0.8), 0, 1))
    arp = [(osc(mtof(m), None, 0.05, "pulse", 0.35, duty=0.25, decay=0.5), k * 0.028, 1)
           for k, m in enumerate((74, 79, 83, 86, 91))]
    S["golden_cannon"] = mixl(0.75, (osc(1250, 200, 0.5, "pulse", 0.5, duty=0.125, duty1=0.5), 0.04, 1),
                              (sub(120, 40, 0.6, 1.0, 1.5), 0.04, 1),
                              (noise(0.55, 0.7, lp=8000, lp1=400, decay=1.6), 0.04, 1), *arp)
    S["energy_ball"] = mixl(0.47, (osc(300, 520, 0.45, "pulse", 0.5, duty=0.25, vib=0.12, vib_rate=18, decay=0.8), 0, 1),
                            (osc(150, 260, 0.45, "sine", 0.6, vib=0.12, vib_rate=18, decay=0.8), 0, 1),
                            (noise(0.45, 0.2, lp=2000, decay=1), 0, 1),
                            (sub(85, 60, 0.3, 0.5), 0, 1))
    rise = lambda t: 0.25 + 0.75 * t  # noqa: E731
    S["charge"] = mixl(1.2, (am(osc(180, 1500, 1.2, "pulse", 0.45, duty=0.25, duty1=0.125, vib=0.03, vib_rate=12, env=rise), 6, 0.5, 24), 0, 1),
                       (osc(90, 750, 1.2, "tri", 0.35, env=rise), 0, 1),
                       (noise(1.2, 0.3, lp=300, lp1=6000, env=rise), 0, 1))
    swell = lambda t: min(1.0, t / 0.05) * (1.0 if t < 0.8 else (1.0 - t) / 0.2)  # noqa: E731
    S["beam"] = mixl(1.0, (noise(1.0, 0.8, lp=1800, env=swell), 0, 1),
                     (osc(55, None, 1.0, "saw", 0.35, vib=0.02, vib_rate=7, env=swell), 0, 1),
                     (osc(55.8, None, 1.0, "saw", 0.35, env=swell), 0, 1),
                     (osc(110, None, 1.0, "pulse", 0.2, duty=0.3, env=swell), 0, 1),
                     (sub(80, 45, 1.0, 1.0, env=swell), 0, 1),
                     (am(osc(880, 940, 1.0, "pulse", 0.12, duty=0.125, env=swell), 22, 0.7), 0, 1))
    S["fire_dragon"] = mixl(0.95, (noise(0.9, 0.8, lp=400, lp1=3500, env=bell), 0, 1),
                            (crackle(0.9, 0.012, 0.7, decay=0.5), 0.05, 1),
                            (osc(70, 50, 0.9, "saw", 0.4, vib=0.05, vib_rate=9, env=bell), 0, 1),
                            (sub(90, 50, 0.7, 0.6), 0.05, 1))
    S["thunder"] = mixl(1.5, (noise(0.06, 1.0, hp=1500, decay=2), 0, 1),
                        (random_swell(noise(1.5, 0.9, lp=250, decay=1.0, attack=0.02)), 0, 1),
                        (noise(0.8, 0.5, lp=900, decay=2.0), 0.01, 1),
                        (sub(60, 35, 1.2, 0.8), 0, 1))
    S["lightning_strike"] = mixl(0.55, (noise(0.015, 1.0, decay=0.5), 0, 1),
                                 (noise(0.5, 0.8, hp=2000, decay=3), 0, 1),
                                 (osc(1800, 300, 0.12, "pulse", 0.5, jitter=0.5, decay=1), 0, 1),
                                 (sub(100, 40, 0.3, 0.7), 0, 1))
    S["shockwave"] = mixl(1.2, (sub(85, 32, 1.2, 1.0, 1.2), 0, 1),
                          (osc(170, 64, 0.6, "tri", 0.5, decay=1.5), 0, 1),
                          (noise(1.2, 0.8, hold=2, lp=2000, lp1=150, decay=1.5), 0, 1),
                          (osc(900, 120, 0.5, "pulse", 0.25, decay=1.5), 0, 1))
    S["explosion"] = explosion(0.7)
    S["explosion_big"] = explosion_big_sig()
    S["solar_bomb"] = mixl(2.3, (osc(200, 2400, 0.8, "pulse", 0.4, duty=0.125, vib=0.04, vib_rate=20, env=rise), 0, 1),
                           (noise(0.8, 0.4, lp=500, lp1=8000, env=rise), 0, 1),
                           (explosion_big_sig(), 0.8, 1.2))
    tr_notes = [(osc(mtof(m), None, 0.16, "pulse", 0.3, duty=0.25, decay=1.2), k * 0.09, 1)
                for k, m in enumerate((60, 64, 67, 72, 76, 79, 84, 88, 91, 96))]
    S["transform"] = mixl(1.5, (sub(110, 45, 0.3, 0.8), 0, 1),
                          (osc(150, 1800, 1.5, "sine", 0.45, env=bell), 0, 1),
                          (am(noise(1.5, 0.3, hp=6000, env=bell), 8, 0.8, 24), 0, 1),
                          *tr_notes,
                          *[(osc(mtof(m), None, 0.5, "tri", 0.3, decay=1.5), 0.95, 1) for m in (84, 88, 91)])
    roar = lambda t: min(1.0, t / 0.25) * (1.0 - 0.6 * t)  # noqa: E731
    S["ultimate"] = mixl(2.0, (sub(75, 30, 2.0, 1.2, 0.9), 0, 1),
                         (noise(2.0, 0.8, lp=400, lp1=3000, env=roar), 0, 1),
                         (osc(150, 2000, 1.6, "saw", 0.3, vib=0.02, vib_rate=10, env=rise), 0, 1),
                         (osc(300, 3000, 1.6, "pulse", 0.2, duty=0.25, duty1=0.125, env=rise), 0, 1),
                         (explosion(0.5, 7000, 300, 0.5), 1.5, 1),
                         (sub(60, 30, 0.5, 0.9), 1.5, 1))
    renv = lambda t: min(1.0, t / 0.15) * (1.0 if t < 0.7 else (1.0 - t) / 0.3)  # noqa: E731
    bend = lambda t: 1.0 + 0.3 * math.sin(math.pi * t) - 0.25 * t  # noqa: E731
    S["boss_roar"] = mixl(1.2, *[(osc(f, None, 1.2, sh, v, duty=0.3, fenv=bend, vib=0.05, vib_rate=7, env=renv), 0, 1)
                                 for f, sh, v in ((68, "saw", 0.4), (69.6, "saw", 0.4), (102, "pulse", 0.25), (51, "pulse", 0.3))],
                          (am(noise(1.2, 0.7, lp=900, env=bell), 30, 0.6), 0, 1),
                          (sub(60, 40, 1.2, 1.0, env=renv), 0, 1))
    S["boss_hurt"] = mixl(0.5, (osc(220, 90, 0.5, "saw", 0.5, vib=0.08, vib_rate=14, decay=1), 0, 1),
                          (osc(330, 120, 0.4, "pulse", 0.3, decay=1.2), 0, 1),
                          (noise(0.2, 0.5, lp=2000, decay=2), 0, 1),
                          (sub(120, 60, 0.3, 0.6), 0, 1))
    S["boss_defeat"] = mixl(2.1, (osc(420, 40, 2.0, "saw", 0.45, vib=0.06, vib_rate=8, decay=0.7), 0, 1),
                            (osc(630, 60, 2.0, "pulse", 0.25, duty=0.25, decay=0.8), 0, 1),
                            *[(explosion(0.6), t, 0.8) for t in (0.0, 0.45, 0.85)],
                            (explosion(0.75, 6000, 160, 0.4), 1.3, 1.0),
                            (sub(70, 28, 0.8, 1.0), 1.3, 1))
    S["warning"] = mixl(0.6, *[(osc(f, None, 0.14, "pulse", 0.5, decay=0.2), k * 0.15, 1)
                               for k, f in enumerate((880, 660, 880, 660))],
                        *[(osc(f / 2, None, 0.14, "tri", 0.35, decay=0.2), k * 0.15, 1)
                          for k, f in enumerate((880, 660, 880, 660))])
    S["pickup"] = mixl(0.28, *[(osc(mtof(m), None, 0.05 if k < 3 else 0.13, "pulse", 0.4, duty=0.25, decay=0.6), k * 0.045, 1)
                               for k, m in enumerate((76, 81, 85, 88))])
    S["powerup"] = mixl(0.8, (osc(200, 1600, 0.6, "tri", 0.3, decay=0.3), 0, 1),
                        *[(osc(mtof(m), None, 0.07, "pulse", 0.35, duty=0.5, duty1=0.125, decay=0.5), k * 0.06, 1)
                          for k, m in enumerate((60, 64, 67, 72, 76, 79, 84))],
                        *[(osc(mtof(84 + 4 * (k % 2)), None, 0.04, "pulse", 0.3, duty=0.125, decay=0.4), 0.45 + k * 0.04, 1)
                          for k in range(8)])
    S["shield"] = mixl(0.6, *[(am(osc(f, None, 0.6, "sine", 0.3, env=bell), 18, 0.6), 0, 1) for f in (880, 1320, 1760)],
                       (osc(400, 1200, 0.5, "sine", 0.3, env=bell), 0, 1),
                       (noise(0.6, 0.2, hp=6000, env=bell), 0, 1))
    st = 0.09
    S["victory"] = mixl(2.6,
                        (note_seq([(0, 1, 67), (1, 1, 72), (2, 1, 76), (3, 3, 79), (6, 1, 76), (7, 3, 79),
                                   (10, 2, 81), (12, 2, 83), (14, 13, 84)], st, 2.6, "pulse", 0.4, 0.5, 0.4,
                                  vib=0.012, vib_rate=6), 0, 1),
                        (note_seq([(3, 3, 76), (7, 3, 76), (10, 2, 77), (12, 2, 79), (14, 13, 79)], st, 2.6,
                                  "pulse", 0.2, 0.25, 0.5), 0, 1),
                        (note_seq([(0, 6, 48), (6, 4, 53), (10, 4, 55), (14, 13, 48)], st, 2.6, "tri4", 0.5,
                                  decay=0.4), 0, 1),
                        (noise(1.0, 0.18, hp=4000, decay=2), 14 * st, 1))
    st = 0.14
    S["game_over"] = mixl(2.6,
                          (note_seq([(0, 2, 74), (2, 2, 72), (4, 2, 70), (6, 2, 69), (8, 2, 65), (10, 2, 67),
                                     (12, 6, 62)], st, 2.6, "pulse", 0.4, 0.5, 0.5, vib=0.015, vib_rate=5), 0, 1),
                          (note_seq([(0, 2, 70), (2, 2, 69), (4, 2, 65), (6, 2, 64), (8, 2, 62), (10, 2, 61),
                                     (12, 6, 57)], st, 2.6, "pulse", 0.18, 0.25, 0.5), 0, 1),
                          (note_seq([(0, 4, 50), (4, 4, 46), (8, 4, 45), (12, 6, 38)], st, 2.6, "tri4", 0.5,
                                    decay=0.5), 0, 1))
    S["combo"] = cat(osc(1568, None, 0.04, "pulse", 0.5, duty=0.25, decay=0.2),
                     osc(2349, None, 0.07, "pulse", 0.5, duty=0.125, decay=1.5))
    S["web"] = mixl(0.32, (osc(1800, 500, 0.07, "pulse", 0.4, duty=0.25), 0, 1),
                    (noise(0.25, 0.7, hold=3, lp=1500, lp1=300, decay=1.5), 0.05, 1),
                    (osc(380, 160, 0.2, "sine", 0.6, vib=0.15, vib_rate=25), 0.05, 1))
    S["slam"] = mixl(0.6, (sub(100, 32, 0.6, 1.2, 1.3), 0, 1),
                     (osc(200, 60, 0.2, "tri", 0.5), 0, 1),
                     (noise(0.4, 0.8, hold=2, lp=1500, lp1=120, decay=2), 0, 1),
                     (noise(0.02, 0.6, hp=800), 0, 1))
    S["dash"] = mixl(0.3, (noise(0.3, 0.8, lp=600, lp1=5000, env=bell), 0, 1),
                     (osc(400, 1200, 0.2, "tri", 0.15, decay=1), 0, 1))
    bub = [(osc(f, f * 1.6, 0.05, "sine", 0.5, decay=1.5), RNG.uniform(0.05, 0.35), 1)
           for f in (RNG.uniform(250, 700) for _ in range(5))]
    S["ink"] = mixl(0.45, (noise(0.4, 0.6, hold=4, lp=900, decay=1.5), 0, 1),
                    (osc(260, 110, 0.25, "sine", 0.6, vib=0.1, vib_rate=20), 0, 1), *bub)
    S["minion_die"] = mixl(0.13, (osc(900, 180, 0.09, "pulse", 0.5), 0, 1),
                           (noise(0.08, 0.6, hp=1000, decay=2), 0, 1),
                           (osc(400, 100, 0.12, "sine", 0.5), 0, 1))
    S["step_heavy"] = mixl(0.42, (sub(75, 35, 0.4, 1.2, 1.4), 0, 1),
                           (noise(0.3, 0.6, hold=2, lp=600, lp1=100, decay=2), 0, 1),
                           (noise(0.015, 0.4, lp=3000), 0, 1))
    return S


SFX_NAMES = ("ui_move ui_confirm ui_back skate skate_brake jump land punch kick hit_light hit_heavy crit block "
             "blaster laser_gun electric_gun ice_gun plasma_cannon golden_cannon energy_ball charge beam fire_dragon "
             "thunder lightning_strike shockwave solar_bomb transform ultimate explosion explosion_big boss_roar "
             "boss_hurt boss_defeat warning pickup powerup shield victory game_over combo web slam dash ink "
             "minion_die step_heavy").split()

# ============================================================ music engine
MAJOR = [0, 2, 4, 5, 7, 9, 11]
NAT_MINOR = [0, 2, 3, 5, 7, 8, 10]
HARM_MINOR = [0, 2, 3, 5, 7, 8, 11]
PENT_MAJ = [0, 2, 4, 7, 9]
PENT_MIN = [0, 3, 5, 7, 10]
PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUAL = {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11],
        "sus4": [0, 5, 7], "sus2": [0, 2, 7], "dim": [0, 3, 6], "add9": [0, 4, 7, 14]}

NOTE_CACHE = {}


def parse_chord(name):
    r = PC[name[0]]
    q = name[1:]
    if q[:1] == "#":
        r += 1
        q = q[1:]
    elif q[:1] == "b":
        r -= 1
        q = q[1:]
    return r % 12, QUAL[q]


def note_wave(shape, freq, n, vol=1.0, duty=0.5, duty1=None, vib=0.0, vib_rate=5.5, vib_delay=0.1,
              attack=0.003, decay=0.25, sustain=0.6, release=0.012, bend=0.0, bend_time=0.04):
    key = (shape, round(freq, 2), n, vol, duty, duty1, vib, vib_rate, vib_delay, attack, decay, sustain,
           release, bend, bend_time)
    c = NOTE_CACHE.get(key)
    if c is not None:
        return c
    a = max(1, int(attack * SR))
    r = max(1, min(int(release * SR), n // 2))
    dk = max(1.0, decay * SR)
    vd = int(vib_delay * SR)
    vr = 0.15 * SR
    bt = max(1, int(bend_time * SR))
    d1 = duty if duty1 is None else duty1
    out = [0.0] * n
    ph = 0.0
    inc = freq / SR
    for i in range(n):
        f = inc
        if bend and i < bt:
            f *= 2.0 ** (bend * (1.0 - i / bt) / 12.0)
        if vib and i > vd:
            f *= 1.0 + vib * min(1.0, (i - vd) / vr) * math.sin(TAU * vib_rate * (i - vd) / SR)
        ph += f
        ph -= int(ph)
        if shape == "pulse":
            d = duty + (d1 - duty) * i / n
            s = (1.0 if ph < d else -1.0) - (2.0 * d - 1.0)
        elif shape == "tri":
            s = (int(4.0 * abs(ph - 0.5) * 7.999) - 7.5) / 7.5
        elif shape == "sine":
            s = math.sin(TAU * ph)
        else:
            s = 2.0 * ph - 1.0
        e = i / a if i < a else sustain + (1.0 - sustain) * math.exp(-(i - a) / dk)
        if i > n - r:
            e *= (n - i) / r
        out[i] = s * e * vol
    NOTE_CACHE[key] = out
    return out


def drum_kit(seed):
    rng = random.Random(seed)
    k = []
    n = int(0.24 * SR)
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 46.0 + 120.0 * math.exp(-t / 0.022)
        ph += f / SR
        e = math.exp(-t / 0.09)
        if i > n - 160:
            e *= (n - i) / 160
        k.append(math.sin(TAU * ph) * e)
    for i in range(60):
        k[i] += rng.uniform(-0.3, 0.3) * (1 - i / 60)

    def nz(dur, tau, hp=None, lp=None, hold=1):
        m = int(dur * SR)
        s = [rng.uniform(-1, 1) for _ in range(m)]
        if hold > 1:
            s = [s[i - i % hold] for i in range(m)]
        if lp:
            s = lowpass(s, lp)
        if hp:
            s = highpass(s, hp)
        s = norm(s, 1.0)
        return [x * math.exp(-i / SR / tau) * min(1.0, (m - i) / 64) for i, x in enumerate(s)]

    sn_n = nz(0.17, 0.05, lp=7000, hp=400)
    sn_b = osc(200, 140, 0.17, "tri", 1.0, decay=4.0)
    snare = [a * 0.75 + b * 0.5 for a, b in zip(sn_n, sn_b)]
    hat = nz(0.05, 0.010, hp=6500)
    ohat = nz(0.2, 0.05, hp=5500)
    crash = nz(1.0, 0.3, hp=3200)
    toms = {f: osc(f, f * 0.6, 0.2, "sine", 1.0, decay=2.5) for f in (260, 210, 170, 135)}
    tick = [a + b for a, b in zip(osc(1550, None, 0.05, "sine", 0.8, decay=6), osc(3800, None, 0.05, "sine", 0.3, decay=9))]
    return dict(k=k, s=snare, h=hat, o=ohat, c=crash, toms=toms, t=tick)


DRUMS = {
    "rock": dict(k="x.....x.x.......", s="....x.......x...", h="x.x.x.x.x.x.x.x."),
    "skip": dict(k="x.....x...x.....", s="....x.......x...", h="x.xxx.xxx.xxx.xx", t="...x.....x....x."),
    "drive": dict(k="x...x...x...x...", s="....x.......x..x", h="x...x...x...x...", o="..x...x...x...x."),
    "storm": dict(k="x.x...x.xx....x.", s="....x.......x...", h="xxxxxxxxxxxxxxxx"),
    "lantern": dict(k="x.........x.....", s="........x.......", h="..x...x...x...x.", t="x..x..x...x..x.."),
    "neon": dict(k="x..x..x...x..x..", s="....x.......x...", h="xxx.xxx.xxx.xxx.", o="...x...x...x...x"),
    "epic": dict(k="x.xx..x.x.xx..x.", s="....x.......x...", h="x.x.x.x.x.x.x.x."),
    "march": dict(k="x.......x.......", s="....x.......x...", h="x.x.x.x.x.x.x.x."),
}

ONE_SPARSE = [[4], [2, 2], [3, 1], [-2, 2], [2, -2], [4]]
ONE_DENSE = [[1, 1, 2], [2, 1, 1], [1, 1, 1, 1], [2, 2], [1, -1, 2], [3, 1], [2, 1, 1]]
TWO_SYNC = [[3, 3, 2], [1, 2, 1, 2, 2], [-1, 3, 4], [2, 3, 3], [3, 1, 2, 2], [6, 2], [-2, 3, 3]]
ENDINGS = [[8], [4, 4], [2, 2, 4], [6, -2], [4, -4], [3, 3, 2], [2, -2, 4]]


def fill_rhythm(rng, start, end, density, sync):
    ev = []
    pos = start
    while pos < end:
        if pos % 4:
            ln = min(4 - pos % 4, end - pos)
            ev.append((pos, ln))
            pos += ln
            continue
        if pos % 8 == 0 and pos + 8 <= end and rng.random() < sync:
            cell = rng.choice(TWO_SYNC)
        elif pos + 4 <= end:
            cell = rng.choice(ONE_DENSE if rng.random() < density else ONE_SPARSE)
        else:
            cell = [end - pos]
        for v in cell:
            if v > 0:
                ev.append((pos, v))
            pos += abs(v)
    return ev


def walk(rng, d, n, lo=-3, hi=7):
    out = []
    for _ in range(n):
        out.append(d)
        s = rng.choice((-1, -1, 1, 1, -2, 2, 0, 1, -1, 3, -3, 2))
        if d >= 5 and s > 0 and rng.random() < 0.6:
            s = -s
        if d <= 0 and s < 0 and rng.random() < 0.6:
            s = -s
        d = max(lo, min(hi, d + s))
    return out


def gen_motif(rng, density, sync):
    """2-bar motif: 32 sixteenths. Bar 2 often sequences the first half of bar 1."""
    r1 = fill_rhythm(rng, 0, 16, density, sync)
    c1 = walk(rng, rng.choice((0, 2, 4)), len(r1))
    if rng.random() < 0.65:
        head = [(p, ln) for p, ln in r1 if p + ln <= 8]
        hc = c1[:len(head)]
        shift = rng.choice((-1, 1, 2, -2))
        end = head[-1][0] + head[-1][1] if head else 0
        r2 = [(p + 16, ln) for p, ln in head] + fill_rhythm(rng, 16 + end, 24, density, sync)
        c2 = [c + shift for c in hc]
        c2 += walk(rng, c2[-1] if c2 else 2, len(r2) - len(c2))
    else:
        r2 = fill_rhythm(rng, 16, 24, density, sync)
        c2 = walk(rng, c1[-1], len(r2))
    tail = []
    p = 24
    for v in rng.choice(ENDINGS):
        if v > 0:
            tail.append((p, v))
        p += abs(v)
    rhythm = r1 + r2 + tail
    cont = c1 + c2 + walk(rng, (c2[-1] if c2 else 2), len(tail))
    alt = list(cont)
    k = max(1, min(3, len(alt) // 3))
    alt[-k:] = walk(rng, alt[-k - 1] + rng.choice((-2, 2)), k)
    return dict(rhythm=rhythm, cont=cont, alt=alt)


def add_wrap(buf, sig, start, g=1.0):
    L = len(buf)
    start %= L
    while sig:
        m = min(len(sig), L - start)
        buf[start:start + m] = [a + b * g for a, b in zip(buf[start:start + m], sig[:m])]
        sig = sig[m:]
        start = 0


def nearest_chord_tone(m, pcs, below=False):
    best = None
    for dd in range(0, 7):
        for c in ((m - dd,) if below else (m - dd, m + dd)):
            if c % 12 in pcs:
                best = c
                break
        if best is not None:
            return best
    return m


def chord_tones(rpc, tones, lo, span=19):
    pcs = {(rpc + t) % 12 for t in tones}
    return [m for m in range(lo, lo + span) if m % 12 in pcs]


def bass_pattern(style, rpc, nxt):
    if style == "oct8":
        return [(k * 2, 2, 0 if k % 2 == 0 else 12) for k in range(8)]
    if style == "drive8":
        return [(k * 2, 2, iv) for k, iv in enumerate((0, 0, 12, 0, 0, 12, 7, 12))]
    if style == "pump16":
        return [(k, 1, 12 if k % 4 == 2 else 0) for k in range(16)]
    if style == "gallop":
        ev = []
        for b in range(4):
            ev += [(b * 4, 2, 0), (b * 4 + 2, 1, 0), (b * 4 + 3, 1, 12 if b % 2 else 7)]
        return ev
    if style == "sync":
        return [(0, 3, 0), (3, 3, 0), (6, 2, 12), (8, 3, 0), (11, 3, 7), (14, 2, 12)]
    if style == "pedal":
        return [(0, 8, 0), (8, 6, 7), (14, 2, 12)]
    if style == "walk":
        tgt = (nxt - rpc) % 12
        tgt = tgt if tgt <= 6 else tgt - 12
        app = tgt - 1 if tgt > 0 else (tgt + 1 if tgt < 0 else 7)
        return [(0, 4, 0), (4, 4, 7), (8, 4, 12), (12, 4, app + 12 if app < 0 else app)]
    raise ValueError(style)


def render_track(sp):
    rng = random.Random(sp["seed"])
    step = round(SR * 60.0 / sp["bpm"] / 4.0)
    chords = [parse_chord(c) for c in sp["chords"].split()]
    bars = len(chords)
    assert len(sp["form"]) * 2 == bars, sp["name"]
    L = bars * 16 * step
    mix = [0.0] * L
    lead = [0.0] * L
    kit = drum_kit(sp["seed"] + 7)
    tonic = sp["tonic"]
    scale = sp["scale"]
    sl = len(scale)
    scale_pcs = {(tonic + s) % 12 for s in scale}

    # ---- bass (triangle, 4-bit)
    blo = sp.get("bass_lo", 36)
    for b, (rpc, tones) in enumerate(chords):
        root = blo + (rpc - blo) % 12
        for pos, ln, iv in bass_pattern(sp["bass"], rpc, chords[(b + 1) % bars][0]):
            w = note_wave("tri", mtof(root + iv), int(ln * step * 0.92), 1.0, attack=0.002, decay=0.25,
                          sustain=0.75, release=0.01)
            add_wrap(mix, w, (b * 16 + pos) * step, sp.get("bass_vol", 0.42))

    # ---- arpeggio / harmony beds
    for style in sp["arp"]:
        alo = sp.get("arp_lo", 64)
        av = sp.get("arp_vol", 0.11)
        ad = sp.get("arp_duty", 0.125)
        for b, (rpc, tones) in enumerate(chords):
            pit = chord_tones(rpc, tones, alo)
            base = b * 16 * step
            if style in ("up16", "updown16"):
                seq = [0, 1, 2, 3] if style == "up16" else [0, 1, 2, 3, 2, 1]
                for k in range(16):
                    m = pit[seq[k % len(seq)] % len(pit)]
                    w = note_wave("pulse", mtof(m), int(step * 0.8), 1.0, duty=ad, decay=0.06, sustain=0.3,
                                  release=0.006)
                    add_wrap(mix, w, base + k * step, av * (1.0 if k % 4 == 0 else 0.75))
            elif style == "broken8":
                seq = [0, 2, 1, 3, 2, 1, 3, 2]
                for k in range(8):
                    m = pit[seq[k] % len(pit)]
                    w = note_wave("pulse", mtof(m), int(step * 1.7), 1.0, duty=ad, decay=0.09, sustain=0.25,
                                  release=0.01)
                    add_wrap(mix, w, base + k * 2 * step, av)
            elif style == "pluck8":
                pool = [m for m in range(alo, alo + 15) if m % 12 in scale_pcs]
                for k in range(8):
                    if k in (3, 7) and rng.random() < 0.5:
                        continue
                    m = rng.choice(pit) if k % 2 == 0 else rng.choice(pool)
                    w = note_wave("pulse", mtof(m), int(step * 1.9), 1.0, duty=ad, decay=0.07, sustain=0.0,
                                  release=0.01)
                    add_wrap(mix, w, base + k * 2 * step, av)
            elif style == "pad":
                for m in pit[:3]:
                    w = note_wave("pulse", mtof(m), int(step * 15.5), 1.0, duty=0.25, duty1=0.4, attack=0.05,
                                  decay=0.6, sustain=0.6, release=0.08, vib=0.004, vib_rate=4.0, vib_delay=0.2)
                    add_wrap(mix, w, base, av * 0.45)
            elif style == "stab":
                for pos in (0, 3, 6, 10, 12):
                    for m in pit[:3]:
                        w = note_wave("pulse", mtof(m), int(step * 1.3), 1.0, duty=0.25, decay=0.05, sustain=0.2,
                                      release=0.006)
                        add_wrap(mix, w, base + pos * step, av * 0.5)

    # ---- drums
    pat = DRUMS[sp["drums"]]
    dv = sp.get("drum_vol", 1.0)
    use_toms = sp.get("toms", False)
    for b in range(bars):
        base = b * 16 * step
        p = {k: list(v) for k, v in pat.items()}
        section_end = (b % 8 == 7) or (b == bars - 1)
        tom_hits = []
        if section_end:
            p["s"] = list(p["s"][:8]) + list("..........")[:8]
            if use_toms:
                tom_hits = [(8, 260), (10, 210), (12, 170), (14, 135)]
                p["s"][13] = "x"
                p["s"][15] = "x"
            else:
                for q in (8, 10, 12, 13, 14, 15):
                    p["s"][q] = "x"
            p["k"][8:] = list("x.......")
        elif b % 4 == 3:
            p["s"][12:] = list("x.xx")
        for q in range(16):
            at = base + q * step
            if p["k"][q] == "x":
                add_wrap(mix, kit["k"], at, 0.62 * dv)
            if p["s"][q] == "x":
                vel = 0.4 if (section_end and q >= 8) else 0.36
                if section_end and q >= 8:
                    vel *= 0.6 + 0.4 * (q - 8) / 7
                add_wrap(mix, kit["s"], at, vel * dv)
            if "h" in p and p["h"][q] == "x":
                add_wrap(mix, kit["h"], at, (0.11 if q % 4 == 0 else 0.07) * dv)
            if "o" in p and p["o"][q] == "x":
                add_wrap(mix, kit["o"], at, 0.08 * dv)
            if "t" in p and p["t"][q] == "x":
                add_wrap(mix, kit["t"], at, 0.12 * dv)
        for q, f in tom_hits:
            add_wrap(mix, kit["toms"][f], base + q * step, 0.42 * dv)
        if b % 8 == 0:
            add_wrap(mix, kit["c"], base, 0.14 * dv)

    # ---- melody
    motifs = {}
    duty_map = sp.get("duty", {})
    anchor0 = sp.get("anchor", sl)
    harm = sp.get("harm", "")
    gate = sp.get("gate", 0.9)
    lv = sp.get("lead_vol", 0.3)
    for ti, tok in enumerate(sp["form"]):
        letter, var = tok[0], tok[1:]
        if "r" in var:
            continue
        if letter not in motifs:
            mrng = random.Random(sp["seed"] * 31 + ord(letter))
            motifs[letter] = gen_motif(mrng, sp.get("density", 0.5), sp.get("sync", 0.2))
            motifs[letter]["off"] = 2 if letter in sp.get("high", "") else 0
        mot = motifs[letter]
        cont = mot["alt"] if "1" in var else mot["cont"]
        anchor = anchor0 + mot["off"] + (2 if "h" in var else 0)
        events = [[p, ln, c] for (p, ln), c in zip(mot["rhythm"], cont)]
        if "c" in var and events:
            last = events[-1]
            d = anchor + last[2]
            last[2] = round(d / sl) * sl - anchor
            last[1] = 32 - last[0]
        duty = duty_map.get(letter, 0.5)
        for p, ln, c in events:
            a16 = ti * 32 + p
            rpc, tones = chords[a16 // 16]
            pcs = {(rpc + t) % 12 for t in tones}
            d = anchor + c
            m = tonic + 12 * (d // sl) + scale[d % sl]
            if p % 4 == 0 or ln >= 4:
                m = nearest_chord_tone(m, pcs)
            elif m % 12 not in pcs:
                for adj in (1, -1):
                    if (m + adj) % 12 in pcs and (m + adj) % 12 not in scale_pcs:
                        m += adj
                        break
            n = int(ln * step * (gate if ln > 1 else gate * 0.85))
            d1 = None
            if ln >= 6:
                d1 = 0.25 if duty >= 0.5 else (0.5 if duty <= 0.125 else 0.125)
            bend = -2.0 if (sp.get("bend") and ln >= 3 and rng.random() < 0.45) else 0.0
            w = note_wave("pulse", mtof(m), n, 1.0, duty=duty, duty1=d1, vib=sp.get("vib", 0.010),
                          vib_rate=5.5, vib_delay=0.12, attack=0.004, decay=0.35, sustain=0.7, release=0.015,
                          bend=bend, bend_time=0.05)
            add_wrap(lead, w, a16 * step, lv)
            if letter in harm:
                hm = nearest_chord_tone(m - 3, pcs, below=True)
                w = note_wave("pulse", mtof(hm), n, 1.0, duty=0.25, decay=0.35, sustain=0.6, release=0.015)
                add_wrap(mix, w, a16 * step, lv * 0.42)

    # ---- echo on lead (wraps around the loop) and final mix
    eg = sp.get("echo", 0.28)
    dl = sp.get("echo_steps", 3) * step
    echo = lead[-dl:] + lead[:-dl]
    out = [a + b + c * eg for a, b, c in zip(mix, lead, echo)]
    return norm(out, PEAK), bars, step


TRACKS = [
    dict(name="music_menu", bpm=128, tonic=62, scale=MAJOR, seed=101,
         chords="D A Bm G D A G A G A F#m Bm Em G Asus4 A",
         form=["A", "A1", "B", "Ac", "C", "C1", "D", "Cc"], harm="CD", high="C",
         duty={"A": 0.5, "B": 0.25, "C": 0.25, "D": 0.125}, bass="drive8", arp=["up16"], arp_duty=0.125,
         drums="rock", density=0.5, sync=0.2),
    dict(name="music_hanoi", bpm=140, tonic=67, scale=PENT_MAJ, seed=202,
         chords="G C G D Em C D G C G Am Em C D G G",
         form=["A", "A1", "B", "Ac", "C", "C1", "B1", "Cc"], harm="C", bend=True,
         duty={"A": 0.25, "B": 0.5, "C": 0.125}, bass="oct8", arp=["broken8"], arp_duty=0.25,
         drums="skip", density=0.5, sync=0.25, arp_lo=60),
    dict(name="music_haiphong", bpm=150, tonic=64, scale=HARM_MINOR, seed=303,
         chords="Em C D B Em C Am B C D Em Em Am C B B",
         form=["A", "A1", "B", "Ac", "C", "Ch", "D", "Cc"], harm="CD", toms=True,
         duty={"A": 0.5, "B": 0.25, "C": 0.25, "D": 0.125}, bass="gallop", arp=["up16"], arp_duty=0.25,
         drums="drive", density=0.7, sync=0.3, echo=0.2, bass_lo=33),
    dict(name="music_danang", bpm=165, tonic=60, scale=NAT_MINOR, seed=404,
         chords="Cm Ab Bb G Cm Ab Fm G Ab Bb Gm Cm Ab Bb G G Cm Eb Ab G",
         form=["A", "A1", "B", "Ac", "C", "C1", "D", "Cc", "Ah", "Ac"], harm="CD", toms=True, high="C",
         duty={"A": 0.25, "B": 0.5, "C": 0.125, "D": 0.25}, bass="pump16", arp=["updown16"], arp_duty=0.125,
         drums="storm", density=0.75, sync=0.15, bass_lo=31),
    dict(name="music_hoian", bpm=122, tonic=57, scale=PENT_MIN, seed=505,
         chords="Am Am G Am F G Am Em Dm Am G Am F Em Am Am",
         form=["A", "A1", "B", "Ac", "C", "C1", "Ah", "Cc"], bend=True, vib=0.016,
         duty={"A": 0.125, "B": 0.25, "C": 0.125}, bass="pedal", arp=["pluck8"], arp_duty=0.125,
         drums="lantern", density=0.3, sync=0.1, echo=0.4, echo_steps=6, arp_lo=69, arp_vol=0.12,
         drum_vol=0.8),
    dict(name="music_saigon", bpm=156, tonic=66, scale=NAT_MINOR, seed=606,
         chords="F#m D A E F#m D B E Bm D E F#m Bm D E E F#m B D E",
         form=["A", "A1", "B", "Ac", "C", "C1", "D", "Cc", "A", "Ac"], harm="CD",
         duty={"A": 0.25, "B": 0.125, "C": 0.5, "D": 0.25}, bass="sync", arp=["stab", "up16"], arp_duty=0.125,
         drums="neon", density=0.6, sync=0.6, arp_vol=0.08, gate=0.8),
    dict(name="music_halong", bpm=168, tonic=62, scale=HARM_MINOR, seed=707,
         chords="Dm Bb C A Dm Bb Gm A Gm A Dm Bb Gm Bb A A Dm F Bb A",
         form=["A", "A1", "B", "Ac", "C", "C1", "D", "Cc", "Ah", "Ac"], harm="ACD", toms=True, high="D",
         duty={"A": 0.5, "B": 0.25, "C": 0.25, "D": 0.125}, bass="gallop", arp=["updown16"], arp_duty=0.125,
         drums="epic", density=0.7, sync=0.2, bass_lo=33),
    dict(name="music_ending", bpm=105, tonic=65, scale=MAJOR, seed=808,
         chords="F C Dm Bb F Am Bb C Dm Bb F C Bb C",
         form=["A", "A1", "B", "Ac", "C", "C1", "Cc"], harm="C", vib=0.014,
         duty={"A": 0.5, "B": 0.25, "C": 0.25}, bass="walk", arp=["pad", "broken8"], arp_duty=0.25,
         drums="march", density=0.4, sync=0.15, arp_vol=0.1, drum_vol=0.8, echo=0.3),
]


def render_victory_fanfare():
    """Non-looping ~4 s fanfare in Bb major (original)."""
    step = 0.1
    dur = 4.0
    lead_ev = [(0, 1, 65), (1, 1, 70), (2, 1, 74), (3, 3, 77), (6, 1, 74), (7, 2, 75), (9, 2, 77), (11, 2, 79),
               (13, 2, 81), (15, 17, 82)]
    harm_ev = [(3, 3, 74), (6, 1, 70), (7, 2, 72), (9, 2, 74), (11, 2, 75), (13, 2, 77), (15, 17, 77)]
    bass_ev = [(0, 3, 46), (3, 4, 46), (7, 4, 51), (11, 4, 53), (15, 17, 46)]
    items = []
    for s, ln, m in lead_ev:
        n = int(ln * step * 0.95 * SR)
        items.append((note_wave("pulse", mtof(m), n, 0.4, duty=0.5, duty1=0.25 if ln > 4 else None, vib=0.014,
                                vib_delay=0.15, decay=0.5, sustain=0.65, release=0.25 if ln > 4 else 0.02), s * step, 1))
    for s, ln, m in harm_ev:
        n = int(ln * step * 0.95 * SR)
        items.append((note_wave("pulse", mtof(m), n, 0.2, duty=0.25, decay=0.5, sustain=0.6,
                                release=0.25 if ln > 4 else 0.02), s * step, 1))
    for s, ln, m in bass_ev:
        n = int(ln * step * 0.95 * SR)
        items.append((note_wave("tri", mtof(m), n, 0.55, decay=0.5, sustain=0.7,
                                release=0.25 if ln > 4 else 0.02), s * step, 1))
    for k in range(12):  # rising arp sparkle under the held chord
        m = (70, 74, 77, 82)[k % 4] + 12
        items.append((note_wave("pulse", mtof(m), int(0.09 * SR), 0.1, duty=0.125, decay=0.05, sustain=0.2),
                      1.5 + k * 0.1, 1))
    kit = drum_kit(999)
    for s in (0, 1, 2):
        items.append((kit["s"], s * step, 0.25 + 0.08 * s))
    for s in (3, 7, 11, 13):
        items.append((kit["k"], s * step, 0.6))
    for s in (6, 9, 11, 12, 13, 14):
        items.append((kit["s"], s * step, 0.3))
    items.append((kit["k"], 15 * step, 0.7))
    items.append((kit["c"], 15 * step, 0.25))
    sig = mixl(dur, *items)
    return norm(fade(sig, 0.003, 0.3), PEAK)


# ============================================================ main / verification
def read_stats(path):
    with wave.open(path, "rb") as w:
        n = w.getnframes()
        sr = w.getframerate()
        data = array.array("h")
        data.frombytes(w.readframes(n))
    pk = max((abs(x) for x in data), default=0) / 32767.0
    return n, n / sr, pk


def main():
    t0 = time.time()
    print("Synthesizing SFX ...")
    sfx = build_sfx()
    missing = [n for n in SFX_NAMES if n not in sfx]
    assert not missing, missing
    for name in SFX_NAMES:
        save_sfx(name, sfx[name], fades=(name != "skate"))
    print("  %d SFX in %.1fs" % (len(SFX_NAMES), time.time() - t0))

    loop_info = {}
    for sp in TRACKS:
        t1 = time.time()
        sig, bars, step = render_track(sp)
        write_wav(os.path.join(MUS_DIR, sp["name"] + ".wav"), sig)
        loop_info[sp["name"]] = (bars, step)
        print("  %-16s %2d bars @ %.1f BPM  (%.1fs)" % (sp["name"], bars, SR * 60.0 / (step * 4), time.time() - t1))
    write_wav(os.path.join(MUS_DIR, "music_victory.wav"), render_victory_fanfare())

    print("\n%-22s %9s %8s %s" % ("file", "duration", "peak", "loop check"))
    ok = True
    total_music = 0
    total_sfx = 0
    for d, names in ((SFX_DIR, SFX_NAMES), (MUS_DIR, [t["name"] for t in TRACKS] + ["music_victory"])):
        for name in names:
            path = os.path.join(d, name + ".wav")
            if not os.path.exists(path):
                print("MISSING", path)
                ok = False
                continue
            n, dur, pk = read_stats(path)
            size = os.path.getsize(path)
            if d == MUS_DIR:
                total_music += size
            else:
                total_sfx += size
            chk = ""
            if name in loop_info:
                bars, step = loop_info[name]
                good = n == bars * 16 * step
                chk = "%d bars x %d smp = %s" % (bars, 16 * step, "OK" if good else "MISMATCH")
                ok &= good
            if pk > 0.75:
                ok = False
                chk += " PEAK TOO HIGH"
            print("%-22s %8.3fs %8.3f %s" % (name, dur, pk, chk))
    print("\nSFX total:   %.2f MB" % (total_sfx / 1e6))
    print("Music total: %.2f MB" % (total_music / 1e6))
    print("Elapsed: %.1fs   %s" % (time.time() - t0, "ALL CHECKS PASSED" if ok else "CHECKS FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
