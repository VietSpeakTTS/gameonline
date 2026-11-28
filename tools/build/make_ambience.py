#!/usr/bin/env python3
"""Loopable ambience beds (stdlib only): rain, wind, city, waves -> assets/audio/ambience/*.wav"""
import array, math, os, random, wave
SR = 32000
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "audio", "ambience")
rng = random.Random(5)

def lp_noise(n, a):
    out, y = [], 0.0
    for _ in range(n):
        y += a * (rng.uniform(-1, 1) - y); out.append(y)
    return out

def loopify(x, fade=SR // 2):
    n = len(x) - fade
    return [x[i] * (i / fade) + x[n + i] * (1 - i / fade) if i < fade else x[i] for i in range(n)]

def save(name, x):
    peak = max(abs(v) for v in x) or 1.0
    data = array.array("h", (int(v / peak * 0.5 * 32767) for v in x))
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())
    print("wrote", name)

N = SR * 8 + SR // 2
rain = [a * 0.7 + (rng.uniform(-1, 1) * 0.6 if rng.random() < 0.002 else 0) for a in lp_noise(N, 0.5)]
save("rain", loopify(rain))
wind = lp_noise(N, 0.02)
save("wind", loopify([w * (0.6 + 0.4 * math.sin(i / SR * 0.8)) for i, w in enumerate(wind)]))
city = lp_noise(N, 0.05)
city = [c + 0.15 * math.sin(2 * math.pi * 60 * i / SR) * (0.5 + 0.5 * math.sin(i / SR * 0.3)) for i, c in enumerate(city)]
for k in range(5):  # distant horns
    st = rng.randrange(0, N - SR); f = rng.choice([420, 480, 520])
    for i in range(int(SR * 0.25)):
        city[st + i] += 0.25 * (1 if math.sin(2 * math.pi * f * i / SR) > 0 else -1) * (1 - i / (SR * 0.25))
save("city", loopify(city))
waves = lp_noise(N, 0.08)
save("waves", loopify([w * (0.35 + 0.65 * max(0.0, math.sin(i / SR * 2 * math.pi / 4.25)) ** 2) for i, w in enumerate(waves)]))
