"""v0.13.9 placeholder: a quiet, breathy giggle ('히히히…') for DAY 5 — replace with a recording later."""
import numpy as np
import gen_placeholder_sounds as g

def giggle(f0, n, gap, sec_each=0.11, breath=0.5):
    parts = []
    for k in range(n):
        f = f0 * (1.0 - 0.035 * k)
        v = g.voice_like(sec_each, f, lambda u: 1.0 + 0.25 * np.sin(u * np.pi), breath=breath)
        v = v + 0.5 * g.bp(g.noise(sec_each), 2500, 7000) * np.sin(np.pi * g.t(sec_each) / sec_each) ** 2
        parts.append(v)
        parts.append(np.zeros(int(g.SR * gap)))
    x = np.concatenate(parts)
    tail = g.bp(g.noise(0.6), 900, 4000) * np.exp(-g.t(0.6) * 6) * 0.4      # breath out
    return np.concatenate([x, tail])

g.save("giggle_1", giggle(300, 6, 0.06))
g.save("giggle_2", giggle(240, 5, 0.08, 0.13))
g.save("giggle_3", giggle(360, 7, 0.05, 0.09, 0.7))
print("ok")
