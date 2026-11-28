"""Procedural PLACEHOLDER sounds so the audio system can be built and tested now.

They are synthesized from noise/oscillators (original, licence-free) and are meant to be
replaced by recorded/licensed audio later (see docs/SOUND_DESIGN.md). File names = sound ids
used by AudioDirector; numbered suffixes (_1, _2 ...) are random variants.

Run: python3 tools/gen_placeholder_sounds.py   -> game/assets/audio/placeholder/*.wav
"""
import os, wave
import numpy as np
from scipy.signal import butter, lfilter

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "audio", "placeholder")
rng = np.random.default_rng(7)


def save(name, x, sr=SR):
    os.makedirs(OUT, exist_ok=True)
    x = np.asarray(x, dtype=float)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.85
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def t(sec):
    return np.arange(int(SR * sec)) / SR


def noise(sec):
    return rng.standard_normal(int(SR * sec))


def bp(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def lp(x, f, order=2):
    b, a = butter(order, f / (SR / 2), btype="low")
    return lfilter(b, a, x)


def hp(x, f, order=2):
    b, a = butter(order, f / (SR / 2), btype="high")
    return lfilter(b, a, x)


def env(n, attack=0.002, decay=0.08):
    tt = np.arange(n) / SR
    e = np.minimum(tt / attack, 1.0) * np.exp(-tt / decay)
    return e


def loopable(x, fade=0.25):
    """Crossfade tail into head so the buffer loops without a click."""
    n = int(SR * fade)
    head, tail = x[:n].copy(), x[-n:].copy()
    w = np.linspace(0, 1, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1 - w)
    return x


# ------------------------------------------------------------------ footsteps
def footsteps():
    specs = {  # surface: (band lo, hi, decay, body freq, body amount)
        "vinyl": (300, 2500, 0.05, 110, 0.35),
        "tile": (900, 6000, 0.035, 180, 0.15),
        "concrete": (200, 3500, 0.06, 90, 0.5),
        "stairs": (150, 2200, 0.09, 75, 0.7),
    }
    for surf, (lo, hi, dec, f0, body) in specs.items():
        for v in range(1, 5):
            n = int(SR * 0.28)
            heel = bp(noise(0.28), lo * rng.uniform(0.85, 1.15), hi * rng.uniform(0.85, 1.15)) * env(n, 0.002, dec)
            thump = np.sin(2 * np.pi * f0 * rng.uniform(0.9, 1.1) * t(0.28)) * env(n, 0.003, dec * 1.4) * body
            toe = np.zeros(n)
            off = int(SR * rng.uniform(0.06, 0.09))
            toe[off:] = bp(noise(0.28)[: n - off], lo, hi) * env(n - off, 0.002, dec * 0.6) * 0.5
            save(f"step_{surf}_{v}", heel + thump + toe)


# ------------------------------------------------------------------ ambience loops
def ambience():
    tt = t(6)
    hum = sum(np.sin(2 * np.pi * f * tt) / (i + 1) for i, f in enumerate([50, 100, 150, 220]))
    comp = lp(noise(6), 300) * 0.6
    cycle = 0.85 + 0.15 * np.sin(2 * np.pi * 0.3 * tt)
    save("amb_fridge_hum", loopable((hum * 0.4 + comp) * cycle))
    tt = t(3)
    buzz = sum(np.sin(2 * np.pi * 120 * k * tt) / k ** 1.3 for k in range(1, 9))
    save("amb_fluorescent_buzz", loopable(buzz + hp(noise(3), 4000) * 0.05))
    save("amb_aircon", loopable(lp(noise(6), 900) + bp(noise(6), 900, 3000) * 0.25 + np.sin(2 * np.pi * 60 * t(6)) * 0.2))
    tt = t(4)
    blades = 0.6 + 0.4 * np.sin(2 * np.pi * 23 * tt)
    save("amb_exhaust_fan", loopable(bp(noise(4), 120, 1600) * blades + np.sin(2 * np.pi * 46 * tt) * 0.3))
    save("amb_hood_fan", loopable(bp(noise(4), 80, 1200) * (0.8 + 0.2 * np.sin(2 * np.pi * 17 * tt))))
    tt = t(4)
    save("amb_electric_hum", loopable(np.sin(2 * np.pi * 60 * tt) + 0.5 * np.sin(2 * np.pi * 120 * tt) + 0.2 * np.sign(np.sin(2 * np.pi * 180 * tt)) * 0.3))
    # rain: many tiny droplets over a soft hiss
    rain = lp(noise(8), 5000) * 0.25
    for _ in range(1800):
        p = rng.integers(0, len(rain) - 400)
        rain[p:p + 400] += bp(noise(400 / SR), 2000, 8000) * env(400, 0.0005, 0.004) * rng.uniform(0.2, 1)
    save("amb_rain", loopable(rain))
    save("amb_rain_muffled", loopable(lp(rain, 700)))
    tr = lp(noise(10), 250) * (0.5 + 0.5 * np.clip(np.sin(2 * np.pi * 0.08 * t(10)), 0, 1) ** 2)
    save("amb_traffic", loopable(tr))
    # crowd murmur: formant-filtered noise bursts (unintelligible)
    mur = np.zeros(int(SR * 10))
    for _ in range(140):
        d = rng.uniform(0.2, 0.7); n = int(SR * d); p = rng.integers(0, len(mur) - n)
        f = rng.uniform(250, 700)
        g = bp(noise(d), f, f * 2.6) * np.hanning(n) * rng.uniform(0.3, 1)
        mur[p:p + n] += g
    save("amb_crowd_murmur", loopable(lp(mur, 2500)))
    # keyboard typing bed (many players)
    ty = np.zeros(int(SR * 8))
    for _ in range(420):
        p = rng.integers(0, len(ty) - 600)
        ty[p:p + 600] += bp(noise(600 / SR), 1500, 7000) * env(600, 0.0003, 0.006) * rng.uniform(0.2, 1)
    save("amb_typing_bed", loopable(ty))
    tt = t(6)
    save("amb_game_leak", loopable(bp(noise(6), 800, 3500) * (0.3 + 0.7 * (np.sin(2 * np.pi * 3 * tt) > 0.6)) * 0.6
                                     + np.sin(2 * np.pi * 330 * tt) * (np.sin(2 * np.pi * 0.7 * tt) > 0.3) * 0.15))


# ------------------------------------------------------------------ one-shots
def oneshots():
    for v in range(1, 3):
        n = int(SR * 0.05)
        save(f"clock_tick_{v}", bp(noise(0.05), 2500 + v * 400, 7000) * env(n, 0.0003, 0.006))
    for v in range(1, 4):
        n = int(SR * 0.4)
        f = rng.uniform(900, 1400)
        sweep = np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.6, n)) / SR)
        save(f"water_drip_{v}", sweep * env(n, 0.001, 0.04))
    # doors
    for v in range(1, 3):
        d = 1.1; n = int(SR * d)
        f = 300 + 120 * np.sin(np.linspace(0, 3, n)) + rng.uniform(-40, 40)
        creak = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * bp(noise(d), 200, 2000) * np.hanning(n)
        save(f"door_wood_{v}", lp(creak, 3000) + np.concatenate([np.zeros(n - 2000), bp(noise(2000 / SR), 80, 600) * env(2000, 0.001, 0.03)]))
        clank = sum(np.sin(2 * np.pi * f0 * t(0.9)) * np.exp(-t(0.9) / dk) for f0, dk in [(180, 0.3), (420, 0.15), (1130, 0.06)])
        save(f"door_metal_{v}", clank + bp(noise(0.9), 100, 800) * env(int(SR * 0.9), 0.001, 0.05))
        save(f"door_glass_{v}", bp(noise(0.5), 1000, 5000) * env(int(SR * 0.5), 0.001, 0.03) + np.sin(2 * np.pi * 2400 * t(0.5)) * np.exp(-t(0.5) / 0.08) * 0.3)
    # entrance bell (two-tone chime)
    tt = t(1.6)
    bell = np.sin(2 * np.pi * 1318 * tt) * np.exp(-tt / 0.5) + np.sin(2 * np.pi * 1046 * tt) * np.exp(-np.maximum(tt - 0.35, 0) / 0.6) * (tt > 0.35)
    save("door_bell", bell)
    # order alert vs chat alert: clearly different
    tt = t(0.9)
    order = sum(np.sin(2 * np.pi * f * tt) * ((tt > s) & (tt < s + 0.18)) * np.exp(-(tt - s) / 0.12) for f, s in [(880, 0.0), (1175, 0.2), (1568, 0.4)])
    save("ui_order_alert", order)
    tt = t(0.4)
    chat = np.sin(2 * np.pi * 620 * tt) * np.exp(-tt / 0.05) + np.sin(2 * np.pi * 930 * tt) * np.exp(-np.maximum(tt - 0.09, 0) / 0.05) * (tt > 0.09)
    save("ui_chat_alert", chat)
    tt = t(1.2)
    order_bad = order[: len(tt)] if len(order) >= len(tt) else np.pad(order, (0, len(tt) - len(order)))
    warp = np.sin(2 * np.pi * np.cumsum(np.linspace(880, 420, len(tt))) / SR) * np.exp(-tt / 0.5)
    save("ui_order_alert_distorted", np.tanh(3 * (order_bad * 0.6 + warp * 0.6)))
    # phone ring (Korean office phone: double ring)
    tt = t(2.4)
    ring = (np.sin(2 * np.pi * 440 * tt) + np.sin(2 * np.pi * 480 * tt)) * (np.sin(2 * np.pi * 20 * tt) > 0) * (((tt % 1.2) < 0.4) | (((tt % 1.2) > 0.55) & ((tt % 1.2) < 0.95)))
    save("phone_ring", ring)
    # handling
    for v in range(1, 4):
        n = int(SR * 0.15)
        save(f"pickup_{v}", bp(noise(0.15), 400, 4000) * env(n, 0.002, 0.03) + np.sin(2 * np.pi * rng.uniform(300, 700) * t(0.15)) * env(n, 0.001, 0.02) * 0.3)
        n = int(SR * 0.25)
        save(f"putdown_{v}", bp(noise(0.25), 150, 2500) * env(n, 0.001, 0.04) + np.sin(2 * np.pi * rng.uniform(120, 260) * t(0.25)) * env(n, 0.001, 0.05) * 0.6)
        n = int(SR * 0.3)
        save(f"pickup_metal_{v}", sum(np.sin(2 * np.pi * f0 * t(0.3)) * np.exp(-t(0.3) / 0.12) for f0 in rng.uniform(600, 2600, 3)) * 0.5 + bp(noise(0.3), 1000, 6000) * env(n, 0.001, 0.02))
    for v in range(1, 3):
        n = int(SR * 0.4)
        save(f"paper_flip_{v}", hp(noise(0.4), 1500) * np.hanning(n) * (0.5 + 0.5 * np.abs(np.sin(np.linspace(0, 9, n)))))
    for v in range(1, 4):
        n = int(SR * 0.35)
        save(f"plastic_bag_{v}", hp(noise(0.35), 2500) * (rng.random(n) > 0.6) * np.hanning(n))
    n = int(SR * 0.08)
    save("flashlight_click", bp(noise(0.08), 2000, 8000) * env(n, 0.0005, 0.008))
    # horror placeholders used by the silence/scare test hooks
    tt = t(4)
    save("hor_drone", loopable(np.sin(2 * np.pi * 41 * tt) + 0.6 * np.sin(2 * np.pi * 43.5 * tt) + lp(noise(4), 120) * 0.5))
    n = int(SR * 0.9)
    save("hor_stinger", np.tanh(4 * (sum(np.sin(2 * np.pi * f * t(0.9)) for f in (311, 330, 466, 622)) * env(n, 0.002, 0.35) + bp(noise(0.9), 500, 6000) * env(n, 0.001, 0.2))))
    n = int(SR * 0.6)
    save("plate_break", bp(noise(0.6), 1500, 9000) * env(n, 0.0005, 0.12) + sum(np.sin(2 * np.pi * f * t(0.6)) * np.exp(-t(0.6) / 0.08) for f in (2100, 3300, 4700)) * 0.4)
    for v in range(1, 3):
        n = int(SR * 0.6)
        save(f"knock_{v}", sum(np.concatenate([np.zeros(int(SR * s)), bp(noise(0.12), 80, 900) * env(int(SR * 0.12), 0.001, 0.03), np.zeros(n - int(SR * s) - int(SR * 0.12))]) for s in (0.0, 0.22, 0.44)))


def cooking():
    # boiling: many bubble pops over a low rumble (volume/pitch are driven by heat in game)
    x = lp(noise(5), 400) * 0.4
    for _ in range(900):
        d = rng.uniform(0.01, 0.04); n = int(SR * d); p = rng.integers(0, len(x) - n)
        f = rng.uniform(300, 1400)
        x[p:p + n] += np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.8, n)) / SR) * env(n, 0.001, d / 3) * rng.uniform(0.2, 1)
    save("cook_boil", loopable(x))
    # sizzle: dense crackle
    z = hp(noise(5), 3000) * 0.3
    for _ in range(2500):
        p = rng.integers(0, len(z) - 300)
        z[p:p + 300] += bp(noise(300 / SR), 2500, 9000) * env(300, 0.0003, 0.002) * rng.uniform(0.3, 1.5)
    save("cook_sizzle", loopable(z))
    fr = bp(noise(5), 1500, 8000) * 0.5
    for _ in range(1500):
        p = rng.integers(0, len(fr) - 400)
        fr[p:p + 400] += bp(noise(400 / SR), 1000, 6000) * env(400, 0.0005, 0.004) * rng.uniform(0.3, 1.2)
    save("cook_fryer", loopable(fr + np.sin(2 * np.pi * 60 * t(5)) * 0.05))
    tt = t(4)
    save("microwave_hum", loopable(np.sin(2 * np.pi * 120 * tt) * 0.6 + np.sin(2 * np.pi * 240 * tt) * 0.2 + lp(noise(4), 600) * 0.3))
    tt = t(1.5)
    ding = sum(np.sin(2 * np.pi * 1760 * tt) * np.exp(-np.maximum(tt - s0, 0) / 0.25) * (tt > s0) for s0 in (0.0, 0.45, 0.9))
    save("microwave_ding", ding)
    tt = t(3.5)
    grind = bp(noise(3.5), 300, 3000) * (tt < 1.2) * 0.8
    pour = bp(noise(3.5), 600, 4000) * (tt > 1.4) * np.clip((3.5 - tt), 0, 1) * 0.5
    save("coffee_brew", grind + pour + np.sin(2 * np.pi * 50 * tt) * (tt < 1.2) * 0.2)
    for v in range(1, 4):
        x = np.zeros(int(SR * 0.6))
        for k in range(6):
            p = int(SR * (0.02 + k * 0.07 + rng.uniform(0, 0.03)))
            n = int(SR * 0.08)
            x[p:p + n] += sum(np.sin(2 * np.pi * f * t(0.08)) for f in rng.uniform(2500, 6000, 3)) * env(n, 0.0005, 0.015)
        save(f"ice_cup_{v}", x)
    for v in range(1, 3):
        n = int(SR * 0.35)
        crack = bp(noise(0.35), 1200, 7000) * env(n, 0.0005, 0.01)
        drip = np.concatenate([np.zeros(int(SR * 0.12)), bp(noise(0.23), 200, 1200) * env(int(SR * 0.23), 0.005, 0.05)])
        save(f"egg_crack_{v}", crack + drip * 0.6)
    for v in range(1, 4):
        n = int(SR * 0.3)
        save(f"stir_{v}", sum(np.sin(2 * np.pi * f * t(0.3)) * np.exp(-t(0.3) / 0.06) for f in rng.uniform(1800, 4200, 2)) * 0.4 + bp(noise(0.3), 300, 2000) * np.hanning(n) * 0.5)
    for v in range(1, 3):
        n = int(SR * 1.2)
        save(f"pour_liquid_{v}", bp(noise(1.2), 400, 3000) * np.hanning(n) * (0.7 + 0.3 * np.sin(np.linspace(0, 40, n))))
    tt = t(2.0)
    save("water_fill", bp(noise(2.0), 700, 5000) * np.clip(tt * 4, 0, 1) * np.clip((2.0 - tt) * 4, 0, 1) * (1 - tt / 4))
    for v in range(1, 3):
        n = int(SR * 0.3)
        save(f"tray_set_{v}", bp(noise(0.3), 200, 3000) * env(n, 0.001, 0.05) + np.sin(2 * np.pi * rng.uniform(500, 900) * t(0.3)) * env(n, 0.001, 0.08) * 0.4)
    n = int(SR * 0.6)
    save("trash_dump", bp(noise(0.6), 200, 4000) * env(n, 0.002, 0.15))



def counter():
    """Counter program / hall service sounds (Phase 5)."""
    for v in range(1, 3):    # soft mouse click on the old program
        n = int(SR * 0.06)
        save(f"ui_click_{v}", hp(noise(0.06), 2500) * env(n, 0.0005, 0.008) + np.sin(2 * np.pi * (1800 + 300 * v) * t(0.06)) * env(n, 0.0005, 0.01) * 0.3)
    for v in range(1, 4):
        n = int(SR * 0.09)
        save(f"keyboard_counter_{v}", bp(noise(0.09), 900, 6000) * env(n, 0.0008, 0.015))
    n = int(SR * 0.5)       # power button click + fans spinning down
    tt = t(0.5)
    save("pc_power", hp(noise(0.5), 3000) * env(n, 0.0005, 0.01) + bp(noise(0.5), 80, 600) * np.exp(-tt * 5) * 0.5)
    n = int(SR * 1.4)       # POST beep + fan spin-up
    tt = t(1.4)
    beep = np.sin(2 * np.pi * 1000 * tt) * ((tt > 0.55) & (tt < 0.72)) * 0.35
    save("pc_boot", bp(noise(1.4), 90, 900) * np.clip(tt * 1.5, 0, 1) * 0.6 + beep)
    for v in range(1, 3):   # cloth wiping a desk: two strokes
        n = int(SR * 0.9)
        tt = t(0.9)
        strokes = np.abs(np.sin(np.pi * tt / 0.45)) ** 1.5
        save(f"rag_wipe_{v}", bp(noise(0.9), 600 + 200 * v, 5000) * strokes)



def voice_like(sec, f0, contour, breath=0.15):
    """Closed-mouth non-verbal vocal sound ('음', '흠'): buzz through two formants, no words."""
    tt = t(sec)
    f = f0 * contour(tt / sec)
    ph = 2 * np.pi * np.cumsum(f) / SR
    src = sum(np.sin(ph * h) / h for h in range(1, 9))
    x = bp(src, 180, 900) + 0.4 * bp(src, 1800, 2600)
    x = x + breath * bp(noise(sec), 500, 3000)
    return x * np.sin(np.pi * np.clip(tt / sec, 0, 1)) ** 0.8


def npc():
    """Customers' non-verbal sounds (Phase 6): hums, coughs, sighs, chair creaks, mouse clicks."""
    save("npc_hmm_1", voice_like(0.45, 120, lambda u: 1.0 + 0.12 * u))          # 음?
    save("npc_hmm_2", voice_like(0.35, 135, lambda u: 1.05 - 0.1 * u))
    save("npc_hmm_3", voice_like(0.5, 210, lambda u: 1.0 + 0.15 * np.sin(u * 3)))  # higher voice
    for v in range(1, 4):
        n = int(SR * 0.5)
        tt = t(0.5)
        burst = bp(noise(0.5), 300 + 80 * v, 2500) * (np.exp(-tt * 14) + 0.6 * np.exp(-np.maximum(tt - 0.18, 0) * 18) * (tt > 0.18))
        save(f"npc_cough_{v}", burst)
    for v in range(1, 3):
        tt = t(1.1)
        save(f"npc_sigh_{v}", bp(noise(1.1), 350, 1800 + 300 * v) * np.sin(np.pi * tt / 1.1) ** 1.5 * np.exp(-tt * 1.2))
    for v in range(1, 4):
        tt = t(0.45)
        f = 180 + 120 * v + 80 * np.sin(tt * 30)
        ph = 2 * np.pi * np.cumsum(f) / SR
        save(f"chair_creak_{v}", (np.sign(np.sin(ph)) * 0.3 + bp(noise(0.45), 800, 4000) * 0.3) * np.sin(np.pi * tt / 0.45) ** 2)
    for v in range(1, 3):
        n = int(SR * 0.25)
        x = np.zeros(n)
        for k in range(v + 1):
            s0 = int(SR * 0.07 * k)
            m = int(SR * 0.02)
            x[s0:s0 + m] += hp(noise(0.02), 3000) * env(m, 0.0003, 0.004)
        save(f"mouse_click_{v}", x)



def horror():
    """DAY 2~5 horror set (Phase 8). Placeholders only — replace with recorded/licensed audio."""
    for v in range(1, 4):      # fingertip/knuckle on glass
        tt = t(0.25)
        f = 1900 + 300 * v
        save(f"glass_tap_{v}", (np.sin(2 * np.pi * f * tt) * 0.5 + bp(noise(0.25), 1500, 6000)) * np.exp(-tt * 38))
    for v in range(1, 4):      # whisper: breathy noise shaped by fake syllables (no words)
        sec = 1.6
        tt = t(sec)
        syl = np.clip(np.sin(2 * np.pi * (2.6 + 0.4 * v) * tt) ** 2, 0, 1) * np.sin(np.pi * tt / sec)
        save(f"whisper_{v}", (bp(noise(sec), 1800, 6500) * 0.7 + bp(noise(sec), 400, 1200) * 0.3) * syl)
    tt = t(3.0)
    breath = np.abs(np.sin(np.pi * tt / 1.5)) ** 2
    save("breath_close", bp(noise(3.0), 300, 2200) * breath, )
    tt = t(1.8)
    f = 520 + 180 * np.sin(tt * 2.3) - tt * 120
    ph = 2 * np.pi * np.cumsum(f) / SR
    scream = bp(np.sign(np.sin(ph)) * 0.3 + np.sin(ph * 2) * 0.4 + noise(1.8) * 0.3, 300, 3500) * np.sin(np.pi * tt / 1.8)
    save("scream_distant", lp(scream, 1800) * 0.6)
    crack = np.zeros(int(SR * 6))
    for i in range(140):
        s0 = rng.integers(0, len(crack) - 600)
        crack[s0:s0 + 600] += hp(noise(600 / SR), 1200) * env(600, 0.0003, 0.006) * rng.uniform(0.2, 1)
    save("fire_crackle", loopable(crack + lp(noise(6.0), 300) * 0.4))
    tt = t(2.0)
    alarm = np.sign(np.sin(2 * np.pi * 900 * tt)) * (np.floor(tt * 4) % 2 == 0) * 0.5
    save("fire_alarm", bp(alarm, 500, 3000))
    for v in range(1, 4):
        tt = t(0.9)
        save(f"metal_door_bang_{v}", (bp(noise(0.9), 60, 500) * np.exp(-tt * 6) + np.sin(2 * np.pi * (95 + 10 * v) * tt) * np.exp(-tt * 4) * 0.8))
    tt = t(1.0)
    beat = np.exp(-((tt - 0.05) / 0.03) ** 2) + 0.7 * np.exp(-((tt - 0.28) / 0.03) ** 2)
    save("heartbeat", lp(noise(1.0) * 0.1 + np.sin(2 * np.pi * 48 * tt) * beat, 150))
    tt = t(1.6)
    save("power_down", np.sin(2 * np.pi * np.cumsum(120 * np.exp(-tt * 1.6)) / SR) * np.exp(-tt * 1.4) + bp(noise(1.6), 100, 900) * np.exp(-tt * 3) * 0.5)
    tt = t(1.4)
    save("power_up", (hp(noise(1.4), 3000) * env(len(tt), 0.0005, 0.02) + np.sin(2 * np.pi * np.cumsum(60 + 80 * tt) / SR) * np.clip(tt, 0, 1) * 0.4))
    save("cctv_static", loopable(bp(noise(4.0), 1500, 8000) * (0.8 + 0.2 * np.sin(np.linspace(0, 90, int(SR * 4))))))
    tt = t(3.0)
    save("headset_breath", hp(noise(3.0), 2500) * 0.15 + bp(noise(3.0), 400, 1800) * np.abs(np.sin(np.pi * tt / 1.5)) ** 2)
    n = int(SR * 4)
    typing = np.zeros(n)
    for i in range(36):
        s0 = int(rng.uniform(0, 3.9) * SR)
        m = int(SR * 0.05)
        typing[s0:s0 + m] += bp(noise(0.05), 900, 6000) * env(m, 0.0008, 0.012)
    save("typing_ghost", loopable(typing, 0.05))
    tt = t(2.0)
    save("panting", bp(noise(2.0), 300, 1800) * np.abs(np.sin(np.pi * tt / 0.5)) ** 1.5)
    for v in range(1, 3):
        tt = t(0.45)
        save(f"chase_step_{v}", bp(noise(0.45), 50, 400) * np.exp(-tt * 14) + bp(noise(0.45), 300, 1500) * np.exp(-tt * 30) * 0.3)
    tt = t(1.2)
    rat = np.zeros(len(tt))
    for k in range(5):
        s0 = int(SR * 0.22 * k)
        m = int(SR * 0.12)
        rat[s0:s0 + m] += bp(noise(0.12), 700, 4000) * env(m, 0.001, 0.04)
    save("door_handle", rat)
    tt = t(1.8)
    save("shelf_fall", bp(noise(1.8), 60, 3000) * np.exp(-((tt - 0.6) / 0.25) ** 2) + bp(noise(1.8), 1500, 7000) * np.exp(-np.maximum(tt - 0.6, 0) * 4) * (tt > 0.6) * 0.6)
    save("phone_static", loopable(bp(noise(3.0), 300, 3400) * 0.5 + np.sin(2 * np.pi * 50 * t(3.0)) * 0.2))


if __name__ == "__main__":
    footsteps(); ambience(); oneshots(); cooking(); counter(); npc(); horror()
    files = sorted(os.listdir(OUT))
    print(len(files), "placeholder sounds ->", os.path.abspath(OUT))
