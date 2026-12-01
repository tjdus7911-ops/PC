"""Generate every texture used by the PC-bang level.

Run:  python3 blender/gen_textures.py
Output: game/assets/textures/{surfaces,signs,screens,food}/
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "lib"))
from texlib import *  # noqa

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TEX = os.path.join(ROOT, "blender", "build", "textures")
SURF = os.path.join(TEX, "surfaces")
SIGN = os.path.join(TEX, "signs")
SCREEN = os.path.join(TEX, "screens")
FOOD = os.path.join(TEX, "food")
for d in (SURF, SIGN, SCREEN, FOOD):
    os.makedirs(d, exist_ok=True)


# ======================================================== surfaces (PBR)
def wallpaper():
    s = 1024
    base = np.array([0.80, 0.74, 0.60])
    n = fbm(s, 6, 6)
    stripe = (np.sin(np.arange(s) / s * 2 * np.pi * 48) * 0.5 + 0.5)[None, :] * np.ones((s, 1))
    emb = fbm(s, 64, 3) * 0.5 + stripe * 0.5
    col = solid(s, base) * (0.92 + 0.10 * n[..., None]) * (0.97 + 0.03 * stripe[..., None])
    stain = blotches(s, 7, 0.06, 0.18)
    col = lerp(col, col * np.array([0.86, 0.78, 0.60]), stain * 0.35)
    edge = np.clip(np.abs(stain - 0.15) < 0.03, 0, 1).astype(float) * (stain > 0)
    col = lerp(col, col * 0.85, edge * 0.2)
    grime = fbm(s, 3, 5) ** 3
    col *= (1 - grime[..., None] * 0.35)
    rough = 0.82 + 0.08 * n
    save_pbr(SURF, "wallpaper_old", col, rough, emb * 0.6 + stain * 0.1, 1.5)


def floor_vinyl():
    s = 1024  # covers 1.2 m -> 4x4 tiles of 30 cm
    tiles = np.zeros((s, s, 3))
    step = s // 4
    pal = [np.array([0.56, 0.53, 0.47]), np.array([0.48, 0.46, 0.42]), np.array([0.60, 0.57, 0.50])]
    for i in range(4):
        for j in range(4):
            tiles[i*step:(i+1)*step, j*step:(j+1)*step] = pal[RNG.integers(0, 3)] * RNG.uniform(0.93, 1.05)
    speck = (value_noise(s, 256) > 0.82).astype(float)
    n = fbm(s, 8, 6)
    col = tiles * (0.88 + 0.18 * n[..., None]) - tint(speck, [0.08, 0.08, 0.08])
    grout = grid_lines(s, 4, 3)
    col = lerp(col, np.array([0.18, 0.17, 0.15]), grout * 0.9)
    dirt = blotches(s, 10, 0.05, 0.2) * 0.4 + (fbm(s, 4, 5) ** 2) * 0.5
    col = lerp(col, col * np.array([0.55, 0.5, 0.42]), np.clip(dirt, 0, 1) * 0.55)
    sc = scratches(s, 260)
    col = lerp(col, col * 1.25, sc * 0.35)
    rough = np.clip(0.55 + 0.25 * n + grout * 0.3 - sc * 0.15, 0, 1)
    h = 1 - grout * 0.8 + n * 0.05 - sc * 0.1
    save_pbr(SURF, "floor_vinyl", col, rough, h, 3.0)


def concrete():
    s = 1024
    n = fbm(s, 4, 7)
    col = solid(s, [0.50, 0.49, 0.47]) * (0.75 + 0.45 * n[..., None])
    pores = (value_noise(s, 300) > 0.88).astype(float)
    col -= tint(pores, [0.12, 0.12, 0.12])
    stain = blotches(s, 6, 0.08, 0.25)
    col = lerp(col, col * np.array([0.7, 0.66, 0.58]), stain * 0.5)
    save_pbr(SURF, "concrete", col, 0.88 + 0.1 * n, n * 0.6 - pores * 0.4, 2.5)


def brick_painted():
    s = 1024  # 1.0 m wide, 0.5 m tall coverage scaled 1:1 -> 16 rows
    rows, cols = 16, 4
    h = np.ones((s, s))
    rh, cw = s // rows, s // cols
    col = solid(s, [0.74, 0.72, 0.68])
    for r in range(rows):
        off = (cw // 2) * (r % 2)
        y0 = r * rh
        h[y0:y0 + 6, :] = 0.2
        for c in range(cols + 1):
            x = (c * cw + off) % s
            h[y0:y0 + rh, max(0, x - 3):x + 3] = 0.2
    n = fbm(s, 16, 5)
    col *= (0.85 + 0.2 * n[..., None])
    col = lerp(col, np.array([0.45, 0.43, 0.40]), (h < 0.5) * 0.8)
    chip = (fbm(s, 24, 4) > 0.72).astype(float)
    col = lerp(col, np.array([0.55, 0.36, 0.28]), chip * 0.8)
    grime = fbm(s, 3, 4) ** 2
    col *= 1 - grime[..., None] * 0.4
    save_pbr(SURF, "brick_painted", col, 0.85 + 0.1 * n, h * 0.8 + n * 0.2, 3.0)


def ceiling_tile():
    s = 1024  # 1.2 m -> 2x2 tiles 60 cm
    n = fbm(s, 32, 4)
    pin = (value_noise(s, 400) > 0.84).astype(float)
    col = solid(s, [0.82, 0.80, 0.74]) * (0.94 + 0.08 * n[..., None]) - tint(pin, [0.15, 0.15, 0.13])
    bar = grid_lines(s, 2, 10)
    col = lerp(col, np.array([0.70, 0.68, 0.64]), bar)
    stain = blotches(s, 3, 0.08, 0.2)
    col = lerp(col, col * np.array([0.75, 0.62, 0.42]), stain * 0.6)
    save_pbr(SURF, "ceiling_tile", col, 0.9 - bar * 0.4, n * 0.3 - pin * 0.3 + bar * 0.6, 2.0)


def tile_white(name="tile_wall_white", n_tiles=8, color=(0.86, 0.84, 0.78), grout_col=(0.25, 0.23, 0.2)):
    s = 1024  # 1.2 m
    n = fbm(s, 8, 5)
    step = s // n_tiles
    col = np.zeros((s, s, 3))
    for i in range(n_tiles):
        for j in range(n_tiles):
            col[i*step:(i+1)*step, j*step:(j+1)*step] = np.array(color) * RNG.uniform(0.92, 1.04)
    col *= (0.95 + 0.06 * n[..., None])
    grout = grid_lines(s, n_tiles, 5)
    col = lerp(col, np.array(grout_col), grout)
    yellow = fbm(s, 3, 4)
    col = lerp(col, col * np.array([0.9, 0.82, 0.62]), np.clip(yellow - 0.3, 0, 1) * 0.8)
    drip = np.zeros((s, s))
    for _ in range(8):
        x = RNG.integers(0, s)
        L = RNG.integers(s // 6, s // 2)
        y = RNG.integers(0, s)
        idx = (np.arange(y, y + L) % s)
        drip[idx, x % s] = 1
        drip[idx, (x + 1) % s] = 1
    drip = np.asarray(Image.fromarray((drip * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))) / 255.0
    col = lerp(col, col * np.array([0.6, 0.5, 0.35]), np.clip(drip * 3, 0, 1) * 0.6)
    rough = 0.25 + grout * 0.6 + n * 0.1
    save_pbr(SURF, name, col, rough, 1 - grout * 0.7, 3.0)


def corridor_wall():
    """Corridor paint: teal lower 1.2 m, cream upper. Maps 2 m wide x 2.6 m tall (no V repeat)."""
    w, h = 768, 1024
    n = fbm(1024, 6, 6)[:h, :w]
    col = np.zeros((h, w, 3))
    split = int(h * (1 - 1.2 / 2.6))
    col[:split] = np.array([0.80, 0.78, 0.66])
    col[split:] = np.array([0.24, 0.47, 0.43])
    col[split - 6:split] = np.array([0.18, 0.32, 0.30])
    col *= (0.88 + 0.2 * n[..., None])
    chip = (fbm(1024, 64, 4)[:h, :w] > 0.80).astype(float) * (fbm(1024, 6, 3)[:h, :w] > 0.55)
    chip[:split] *= 0.15
    col = lerp(col, np.array([0.62, 0.60, 0.55]), chip * 0.9)
    grime = np.linspace(0, 1, h)[:, None] ** 4 * 0.5 + fbm(1024, 3, 4)[:h, :w] * 0.3
    col *= 1 - grime[..., None] * 0.45
    hgt = n * 0.4 - chip * 0.3
    os.makedirs(SURF, exist_ok=True)
    # rows are flipped so that UV v=0 (floor) lands on the teal band in Blender/glTF
    col, n, chip, hgt = col[::-1], n[::-1], chip[::-1], hgt[::-1]
    to_rgb(col).save(os.path.join(SURF, "corridor_paint_albedo.png"))
    to_rgb(np.dstack([0.75 + 0.15 * n - chip * 0.1] * 3)).convert("L").save(os.path.join(SURF, "corridor_paint_rough.png"))
    to_rgb(normal_from_height(hgt, 2.0)).save(os.path.join(SURF, "corridor_paint_normal.png"))


def leather():
    s = 512
    cells = value_noise(s, 90)
    grain = np.abs(cells - 0.5) * 2
    n = fbm(s, 8, 5)
    col = solid(s, [0.055, 0.05, 0.048]) * (0.8 + 0.5 * grain[..., None])
    wear = fbm(s, 10, 5)
    peel = (wear > 0.77).astype(float)
    peel = np.asarray(Image.fromarray((peel * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) / 255.0
    col = lerp(col, np.array([0.42, 0.36, 0.30]) * (0.8 + 0.3 * n[..., None]), peel)
    shiny = np.clip(wear - 0.4, 0, 1)
    rough = np.clip(0.55 - shiny * 0.3 + grain * 0.15 + peel * 0.35, 0, 1)
    save_pbr(SURF, "leather_black_worn", col, rough, grain * 0.3 - peel * 0.5, 2.5)


def wood_laminate():
    s = 1024
    y = np.linspace(0, 1, s)[:, None]
    warp = fbm(s, 4, 5) * 0.08
    rings = np.sin((y + warp) * 2 * np.pi * 70 + fbm(s, 16, 3) * 4) * 0.5 + 0.5
    col = lerp(np.array([0.62, 0.50, 0.36]), np.array([0.50, 0.38, 0.25]), rings * 0.6)
    col *= (0.92 + 0.1 * fbm(s, 8, 4)[..., None])
    rings_ = (y * 0 + rings)
    stain = blotches(s, 6, 0.04, 0.12)
    col = lerp(col, col * np.array([0.6, 0.55, 0.45]), stain * 0.5)
    burns = blotches(s, 3, 0.008, 0.015, soft=False)
    col = lerp(col, np.array([0.12, 0.09, 0.07]), burns * 0.9)
    sc = scratches(s, 200)
    col = lerp(col, col * 1.2, sc * 0.4)
    save_pbr(SURF, "wood_laminate", col, 0.45 + rings_ * 0.1 + sc * 0.2, rings_ * 0.1 - sc * 0.2, 1.5)


def plastic(name, color, grime_amt=0.35, rough=0.55):
    s = 512
    n = fbm(s, 8, 5)
    col = solid(s, color) * (0.95 + 0.08 * n[..., None])
    g = fbm(s, 4, 5) ** 2
    col = lerp(col, col * np.array([0.7, 0.65, 0.55]), g * grime_amt * 2)
    sc = scratches(s, 80, length=(0.02, 0.1))
    col = lerp(col, col * 1.4 + 0.05, sc * 0.3)
    save_pbr(SURF, name, col, rough + n * 0.1 + sc * 0.1, n * 0.1 + fbm(s, 128, 2) * 0.15, 1.5)


def metal(name, color, brushed=False, rust=0.0, rough=0.35):
    s = 512
    if brushed:
        streak = value_noise(s, 512)
        streak = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).resize((s, s)).filter(
            ImageFilter.BoxBlur(0))) / 255.0
        streak = np.repeat(streak.mean(axis=1, keepdims=True), s, 1) * 0.5 + value_noise(s, 4) * 0.5
        streak = np.repeat(value_noise(s, 256)[:, :1], s, 1) * 0.25 + fbm(s, 4, 3) * 0.2 + 0.45
    else:
        streak = fbm(s, 8, 5)
    col = solid(s, color) * (0.85 + (0.12 if brushed else 0.25) * streak[..., None])
    r = rough + streak * 0.15
    if rust > 0:
        rm = np.clip(blotches(s, 8, 0.03, 0.12) * rust * 2, 0, 1)
        col = lerp(col, np.array([0.35, 0.18, 0.08]) * (0.7 + 0.5 * fbm(s, 32, 3)[..., None]), rm)
        r = r + rm * 0.5
    sc = scratches(s, 120)
    col = lerp(col, col * 1.3, sc * 0.3)
    save_pbr(SURF, name, col, np.clip(r, 0, 1), streak * 0.1 - sc * 0.1, 1.0,
             metal=np.clip(1 - (r - rough) * 1.2, 0, 1) if rust else np.ones((s, s)))


def fabric(name, color):
    s = 512
    x = np.arange(s)
    weave = ((np.sin(x / 2.0)[None, :] + np.sin(x / 2.0)[:, None]) * 0.25 + 0.5)
    n = fbm(s, 8, 5)
    col = solid(s, color) * (0.8 + 0.25 * weave[..., None] + 0.1 * n[..., None])
    save_pbr(SURF, name, col, 0.9 + 0.05 * n, weave * 0.4, 2.0)


def asphalt():
    s = 1024
    n = fbm(s, 8, 7)
    agg = (value_noise(s, 350) > 0.75).astype(float)
    col = solid(s, [0.20, 0.20, 0.21]) * (0.7 + 0.5 * n[..., None]) + tint(agg, [0.08, 0.08, 0.08])
    wet = blotches(s, 5, 0.1, 0.3)
    col *= 1 - wet[..., None] * 0.35
    crack = scratches(s, 30, length=(0.1, 0.4))
    crack = np.asarray(Image.fromarray((crack * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) / 255
    col = lerp(col, np.array([0.05, 0.05, 0.05]), crack * 0.8)
    save_pbr(SURF, "asphalt", col, np.clip(0.9 - wet * 0.6, 0, 1), n * 0.5 + agg * 0.3 - crack, 3.0)


def granite_step():
    s = 512
    n = fbm(s, 16, 5)
    spk = value_noise(s, 220)
    col = solid(s, [0.50, 0.49, 0.48]) * (0.8 + 0.3 * n[..., None])
    col = lerp(col, np.array([0.15, 0.15, 0.15]), (spk > 0.78) * 0.8)
    col = lerp(col, np.array([0.85, 0.83, 0.80]), (spk < 0.15) * 0.6)
    dirt = fbm(s, 3, 4) ** 2
    col *= 1 - dirt[..., None] * 0.4
    save_pbr(SURF, "granite", col, 0.5 + n * 0.2, n * 0.2, 1.0)


def facade_tile():
    s = 1024
    tile_white("facade_tile", 6, (0.62, 0.58, 0.52), (0.30, 0.28, 0.25))


def shutter():
    s = 512
    y = np.arange(s)
    corr = (np.sin(y / s * 2 * np.pi * 24) * 0.5 + 0.5)[:, None] * np.ones((1, s))
    n = fbm(s, 8, 5)
    col = solid(s, [0.55, 0.56, 0.57]) * (0.75 + 0.3 * corr[..., None]) * (0.9 + 0.15 * n[..., None])
    rm = np.clip(blotches(s, 10, 0.02, 0.08), 0, 1)
    col = lerp(col, np.array([0.38, 0.22, 0.12]), rm * 0.7)
    graf = blotches(s, 2, 0.1, 0.2) * (fbm(s, 30, 3) > 0.5)
    col = lerp(col, np.array([0.15, 0.2, 0.35]), graf * 0.5)
    save_pbr(SURF, "shutter", col, 0.5 + rm * 0.4, corr, 4.0, metal=np.clip(0.9 - rm, 0, 1))


def cardboard():
    s = 512
    n = fbm(s, 8, 5)
    fl = (np.sin(np.arange(s) / 3.0) * 0.5 + 0.5)[None, :] * np.ones((s, 1))
    col = solid(s, [0.62, 0.48, 0.32]) * (0.85 + 0.2 * n[..., None])
    tape = np.zeros((s, s)); tape[:, s // 2 - 30:s // 2 + 30] = 1
    col = lerp(col, np.array([0.72, 0.60, 0.42]), tape * 0.6)
    col = lerp(col, col * 0.6, blotches(s, 4, 0.05, 0.15) * 0.6)
    save_pbr(SURF, "cardboard", col, 0.92 - tape * 0.3, fl * 0.2 + n * 0.2, 1.5)


def paper():
    s = 512
    n = fbm(s, 16, 5)
    col = solid(s, [0.86, 0.83, 0.74]) * (0.92 + 0.1 * n[..., None])
    col = lerp(col, col * np.array([0.8, 0.7, 0.5]), blotches(s, 5, 0.05, 0.2) * 0.5)
    save_pbr(SURF, "paper_old", col, 0.9 + 0.05 * n, n * 0.2, 1.0)


def door_paint(name, color):
    s = 512
    n = fbm(s, 8, 6)
    col = solid(s, color) * (0.85 + 0.2 * n[..., None])
    chip = (fbm(s, 64, 4) > 0.80).astype(float) * (fbm(s, 6, 3) > 0.5)
    col = lerp(col, np.array([0.55, 0.52, 0.47]), chip * 0.8)
    grime = fbm(s, 3, 4) ** 2
    col *= 1 - grime[..., None] * 0.5
    save_pbr(SURF, name, col, 0.6 + n * 0.2 + chip * 0.2, n * 0.2 - chip * 0.4, 2.0)


def rubber_mat():
    s = 512
    x = np.arange(s)
    dots = ((np.sin(x / s * 2 * np.pi * 32)[None, :] * np.sin(x / s * 2 * np.pi * 32)[:, None]) > 0.6).astype(float)
    n = fbm(s, 8, 4)
    col = solid(s, [0.12, 0.12, 0.12]) * (0.8 + 0.3 * n[..., None])
    save_pbr(SURF, "rubber", col, 0.85 + 0.1 * n, dots, 2.0)


# ======================================================== signs & printed
def _card(w, h, bg):
    img = Image.new("RGB", (w, h), bg)
    return img, ImageDraw.Draw(img)


def _age(img, amount=0.35, yellow=True):
    a = np.asarray(img).astype(float) / 255.0
    s = max(a.shape[:2])
    n = fbm(1024, 6, 5)[:a.shape[0], :a.shape[1]] if s <= 1024 else 0.5
    a = a * (0.9 + 0.12 * n[..., None])
    if yellow:
        a = lerp(a, a * np.array([0.95, 0.88, 0.70]), np.clip(n, 0, 1) * amount)
    st = blotches(1024, 4, 0.05, 0.15)[:a.shape[0], :a.shape[1]]
    a = lerp(a, a * np.array([0.8, 0.72, 0.55]), st * amount)
    return to_rgb(a)


def center_text(dr, box, text, f, fill):
    x0, y0, x1, y1 = box
    bb = dr.textbbox((0, 0), text, font=f)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    dr.text((x0 + (x1 - x0 - w) / 2 - bb[0], y0 + (y1 - y0 - h) / 2 - bb[1]), text, font=f, fill=fill)


def seat_numbers():
    """Atlas 8 x 5 cells, 128 x 64 each -> 1024 x 320."""
    W, H = 128, 64
    img, dr = _card(W * 8, H * 5, (20, 20, 20))
    f = font(44, True)
    for i in range(40):
        cx, cy = (i % 8) * W, (i // 8) * H
        dr.rectangle([cx + 3, cy + 3, cx + W - 4, cy + H - 4], fill=(232, 226, 205))
        dr.rectangle([cx + 8, cy + 8, cx + W - 9, cy + H - 9], outline=(40, 40, 40), width=2)
        center_text(dr, (cx, cy, cx + W, cy + H), f"{i+1:02d}", f, (25, 25, 30))
    _age(img, 0.4).save(os.path.join(SIGN, "seat_numbers.png"))


POSTERS = [
    ("검은 전장", "BLACK FRONT", ((50, 40, 45), (150, 40, 30))),
    ("레전드 오브 스톤", "시즌 7 업데이트", ((20, 40, 70), (200, 170, 90))),
    ("드래곤 크로니클 II", "지금 PC방 접속 시 경험치 2배", ((60, 20, 20), (230, 140, 40))),
    ("별의 기사단", "신규 서버 오픈", ((15, 25, 45), (120, 180, 220))),
    ("스트리트 킥 2016", "PC방 프리미엄 혜택", ((30, 60, 30), (220, 220, 80))),
    ("철의 군단", "공성전 개막", ((45, 45, 50), (170, 170, 175))),
]


def posters():
    for k, (title, sub, (c1, c2)) in enumerate(POSTERS):
        w, h = 512, 720
        a = np.zeros((h, w, 3))
        t = np.linspace(0, 1, h)[:, None, None]
        a[:] = np.array(c1) / 255 * (1 - t) + np.array(c2) / 255 * t * 0.6
        rng = np.random.default_rng(k)
        img = to_rgb(a)
        dr = ImageDraw.Draw(img)
        # abstract silhouette art: mountains + figure
        pts = [(0, h * 0.75)]
        for x in range(0, w + 40, 40):
            pts.append((x, h * (0.55 + rng.random() * 0.15)))
        pts += [(w, h), (0, h)]
        dr.polygon(pts, fill=tuple(int(c * 0.4) for c in c1))
        cx = w * (0.35 + rng.random() * 0.3)
        dr.ellipse([cx - 30, h * 0.30, cx + 30, h * 0.30 + 60], fill=(15, 12, 12))
        dr.polygon([(cx - 70, h * 0.75), (cx - 40, h * 0.39), (cx + 40, h * 0.39), (cx + 80, h * 0.75)], fill=(15, 12, 12))
        dr.line([(cx + 40, h * 0.42), (cx + 150, h * 0.18)], fill=tuple(c2), width=8)
        center_text(dr, (0, 30, w, 130), title, font(54, True), (240, 235, 220))
        center_text(dr, (0, h - 150, w, h - 90), sub, font(30), (235, 225, 200))
        center_text(dr, (0, h - 80, w, h - 40), "PC방 전용 혜택 · 15세 이용가", font(20), (200, 195, 180))
        img = _age(img, 0.5)
        dr = ImageDraw.Draw(img)
        for _ in range(4):  # tape corners
            pass
        img.save(os.path.join(SIGN, f"poster_{k+1:02d}.png"))


def work_rules_sign():
    """v0.12 근무 수칙 세 개 (GameState.RULES와 같은 문장)."""
    simple_sign("work_rules", 512, 720, (250, 249, 244), [
        ("", 10, False), ("야간 근무 수칙", 40, True),
        ("1. 27번 자리에", 27, True), ("손님을 받지 말 것", 27, True),
        ("2. 새벽 3시 주문은", 27, True), ("무시할 것", 27, True),
        ("3. 창고 선반은", 27, True), ("건드리지 말 것", 27, True),
        ("그 외엔 편하게 해도 돼.", 22, False), ("- 사장 -", 22, False), ("", 10, False)], (30, 30, 30), (70, 70, 70), 0.55)


def simple_sign(name, w, h, bg, lines, fg=(20, 20, 20), border=None, age=0.3):
    img, dr = _card(w, h, bg)
    if border:
        dr.rectangle([6, 6, w - 7, h - 7], outline=border, width=6)
    total = len(lines)
    for i, (txt, size, bold) in enumerate(lines):
        y0 = h * i / total
        center_text(dr, (0, y0, w, y0 + h / total), txt, font(size, bold), fg)
    _age(img, age).save(os.path.join(SIGN, f"{name}.png"))


def signs():
    simple_sign("no_smoking", 256, 256, (240, 236, 228), [("금연", 90, True), ("NO SMOKING", 26, True)], (190, 25, 25), (190, 25, 25))
    simple_sign("smoking_room", 512, 160, (35, 35, 38), [("흡연실", 70, True), ("SMOKING ROOM", 24, False)], (235, 235, 230))
    simple_sign("toilet", 384, 160, (230, 230, 225), [("화장실", 64, True), ("TOILET", 24, False)], (30, 60, 110))
    simple_sign("staff_only", 384, 192, (245, 215, 60), [("관계자 외", 50, True), ("출입금지", 50, True)], (20, 20, 20))
    simple_sign("electric", 384, 256, (245, 245, 240), [("전기실", 56, True), ("고압 위험", 44, True), ("DANGER", 28, False)], (200, 30, 20), (200, 30, 20))
    simple_sign("storage", 384, 160, (230, 228, 220), [("창고", 70, True), ("STORAGE", 24, False)], (40, 40, 40))
    simple_sign("rates", 512, 720, (250, 248, 240), [
        ("이용 요금 안내", 46, True), ("", 10, False), ("일반석  1시간 1,500원", 30, False),
        ("야간 정액 (22~06시) 8,000원", 30, False), ("회원 10시간 13,000원", 30, False), ("", 10, False),
        ("※ 음식 반입 금지", 26, False), ("※ 좌석 이동 시 카운터 문의", 26, False), ("※ 퇴실 시 자리 정리 부탁드립니다", 24, False),
    ], (30, 30, 30), (60, 60, 60), 0.45)
    simple_sign("recruit", 512, 720, (255, 252, 240), [
        ("야간 알바 급구", 58, True), ("", 10, False), ("시급 18,000원", 52, True), ("근무 22:00 ~ 06:00", 32, False),
        ("초보 가능 · 식사 제공", 30, False), ("", 10, False), ("카운터 문의", 30, False)], (180, 30, 30), (180, 30, 30), 0.5)
    simple_sign("exit_sign", 512, 192, (30, 150, 80), [("비상구", 70, True), ("EXIT", 34, True)], (245, 255, 245))
    simple_sign("calendar", 384, 512, (250, 250, 248), [("2026", 50, True), ("11", 150, True), ("NOVEMBER", 28, False), ("세븐 PC방", 24, False)], (40, 40, 40), None, 0.3)
    simple_sign("shop_name", 1024, 256, (240, 238, 230), [("세븐 PC방", 120, True), ("B1 · 24시간 영업", 40, False)], (25, 60, 120), (25, 60, 120), 0.35)
    simple_sign("pc_lightbox", 512, 512, (235, 240, 245), [("PC", 260, True), ("세븐", 60, True)], (30, 80, 160), None, 0.25)
    simple_sign("handwashing", 384, 192, (245, 245, 240), [("물을 아껴 씁시다", 40, True), ("사용 후 꼭 잠가주세요", 28, False)], (30, 90, 140), None, 0.5)
    simple_sign("cleaning_log", 384, 512, (250, 250, 245), [("화장실 점검표", 40, True), ("22:00  ✓", 34, False), ("00:00  ✓", 34, False), ("02:00", 34, False), ("04:00", 34, False)], (30, 30, 30), (90, 90, 90), 0.6)
    work_rules_sign()
    menu_board()
    cooking_manual()
    manuals()
    clock_face()
    notebook_cover()


MENU = [("계란라면", "4,000"), ("짜파게티", "4,500"), ("치즈 불닭볶음면", "5,000"), ("김치볶음밥", "6,000"),
        ("스팸마요덮밥", "6,500"), ("떡볶이", "5,000"), ("감자튀김·너겟", "4,500"), ("핫도그", "3,000"),
        ("아이스 아메리카노", "2,500"), ("복숭아 아이스티", "2,500"), ("탄산음료", "2,000"), ("라면 정식", "5,500")]


def menu_board():
    w, h = 1024, 640
    img, dr = _card(w, h, (28, 30, 30))
    center_text(dr, (0, 10, w, 90), "MENU  메뉴", font(56, True), (240, 225, 170))
    f = font(34)
    for i, (n, p) in enumerate(MENU):
        col, row = i // 6, i % 6
        x0 = 50 + col * 490
        y = 120 + row * 82
        dr.text((x0, y), n, font=f, fill=(235, 235, 230))
        bb = dr.textbbox((0, 0), p, font=f)
        dr.text((x0 + 420 - bb[2], y), p, font=f, fill=(240, 200, 90))
        dr.line([(x0, y + 58), (x0 + 420, y + 58)], fill=(70, 70, 70), width=1)
    _age(img, 0.2, False).save(os.path.join(SIGN, "menu_board.png"))


def cooking_manual():
    w, h = 1024, 720
    img, dr = _card(w, h, (205, 192, 160))
    dr.rectangle([0, 0, w - 1, h - 1], outline=(80, 60, 40), width=12)
    dr.line([(w * 0.58, 30), (w * 0.58, h - 30)], fill=(90, 70, 50), width=3)
    center_text(dr, (20, 20, w * 0.58, 100), "라면 조리법", font(52, True), (40, 30, 20))
    steps = ["1. 냄비에 물을 받는다.", "2. 면과 스프를 넣는다.", "3. 주문에 따라 토핑을 넣는다.",
             "4. 타이머가 울릴 때까지 끓인다.", "5. 그릇에 담는다.", "6. 해당 좌석에 배달한다."]
    for i, s_ in enumerate(steps):
        dr.text((50, 140 + i * 82), s_, font=font(32), fill=(40, 30, 20))
    x0 = w * 0.58
    center_text(dr, (x0, 20, w - 20, 100), "토핑 정량", font(52, True), (40, 30, 20))
    tops = [("계란", "1개"), ("대파", "1스푼"), ("치즈", "1장"), ("만두", "3개"), ("스팸", "4조각")]
    for i, (a, b) in enumerate(tops):
        y = 150 + i * 90
        dr.text((x0 + 40, y), a, font=font(36), fill=(40, 30, 20))
        bb = dr.textbbox((0, 0), b, font=font(36))
        dr.text((w - 50 - bb[2], y), b, font=font(36), fill=(40, 30, 20))
        dr.line([(x0 + 40, y + 62), (w - 50, y + 62)], fill=(150, 130, 100), width=2)
    img = _age(img, 0.6)
    a = np.asarray(img).astype(float) / 255
    oil = blotches(1024, 6, 0.03, 0.09)[:h, :w]
    a = lerp(a, a * np.array([0.85, 0.75, 0.5]), oil * 0.6)
    to_rgb(a).save(os.path.join(SIGN, "cooking_manual.png"))


def manual_sheet(name, title, rows, w=1024, h=1024):
    img, dr = _card(w, h, (214, 204, 176))
    dr.rectangle([0, 0, w - 1, h - 1], outline=(80, 60, 40), width=12)
    center_text(dr, (20, 20, w - 20, 110), title, font(54, True), (40, 30, 20))
    y = 130
    for menu, steps in rows:
        dr.text((46, y), "■ " + menu, font=font(30, True), fill=(120, 30, 20))
        y += 40
        dr.text((70, y), steps, font=font(23), fill=(40, 30, 20))
        y += 40
        dr.line([(46, y), (w - 46, y)], fill=(150, 130, 100), width=1)
        y += 10
    img = _age(img, 0.55)
    a = np.asarray(img).astype(float) / 255
    oil = blotches(1024, 7, 0.02, 0.07)
    oil = oil[:h, :w]
    a = lerp(a, a * np.array([0.85, 0.75, 0.5]), oil * 0.55)
    to_rgb(a).save(os.path.join(SIGN, f"{name}.png"))


def manuals():
    manual_sheet("cooking_manual_all", "메뉴별 조리법", [
        ("계란라면", "냄비 → 물 받기 → 면·스프 → 계란 → 끓이기(15~35초) → 그릇 → 쟁반"),
        ("짜파게티", "냄비 → 물 → 면 → 끓이기 → 싱크대에서 물 버리기 → 짜장소스 → 젓기"),
        ("치즈 불닭볶음면", "냄비 → 물 → 면 → 끓이기 → 물 버리기 → 불꽃소스 → 젓기 → 치즈"),
        ("김치볶음밥", "팬 → 인덕션 → 기름 → 김치·밥 → 3번 이상 볶기 → 계란 → 접시"),
        ("스팸마요덮밥", "즉석밥 전자레인지 → 그릇 / 팬: 스팸·계란 굽기 → 밥 위에 → 마요"),
        ("떡볶이", "냄비 → 물 → 떡·어묵·떡볶이소스 → 끓이기(15~40초) → 접시"),
        ("감자튀김·너겟", "냉동고 → 튀김기에 넣기 → 튀기기(12~30초) → 접시"),
        ("핫도그", "냉동고 → 전자레인지(8~25초) → 접시 → 케첩"),
        ("라면 정식", "계란라면 + 공깃밥(즉석밥 데우기) + 김치 → 한 쟁반"),
    ])
    manual_sheet("drink_manual", "음료", [
        ("아이스 아메리카노", "컵 → 제빙기에서 얼음 → 커피머신 추출"),
        ("복숭아 아이스티", "컵 → 얼음 → 분말 → 싱크대 물 → 젓기"),
        ("탄산음료", "음료 냉장고에서 꺼내 쟁반에"),
        ("※ 배달", "모든 메뉴는 쟁반에 담아 해당 좌석까지 직접"),
    ], 1024, 760)


def clock_face():
    s = 512
    img, dr = _card(s, s, (240, 238, 230))
    dr.ellipse([8, 8, s - 8, s - 8], outline=(30, 30, 30), width=14)
    import math
    for i in range(12):
        a = math.radians(i * 30 - 90)
        r = s * 0.36
        center_text(dr, (s / 2 + math.cos(a) * r - 40, s / 2 + math.sin(a) * r - 40,
                         s / 2 + math.cos(a) * r + 40, s / 2 + math.sin(a) * r + 40),
                    str(12 if i == 0 else i), font(48, True), (25, 25, 25))
    dr.ellipse([s / 2 - 10, s / 2 - 10, s / 2 + 10, s / 2 + 10], fill=(20, 20, 20))
    _age(img, 0.3).save(os.path.join(SIGN, "clock_face.png"))


def notebook_cover():
    w, h = 512, 720
    img, dr = _card(w, h, (90, 70, 50))
    dr.rectangle([40, 120, w - 40, 300], fill=(225, 215, 190))
    center_text(dr, (40, 130, w - 40, 220), "야간 근무", font(56, True), (40, 30, 25))
    center_text(dr, (40, 210, w - 40, 290), "업무수첩", font(48, True), (40, 30, 25))
    center_text(dr, (0, h - 120, w, h - 60), "세븐 PC방", font(32), (220, 205, 170))
    _age(img, 0.5).save(os.path.join(SIGN, "notebook_cover.png"))


# ======================================================== screens (emissive)
def screens():
    rng = np.random.default_rng(7)
    # generic fantasy game screens (original, abstract)
    for k in range(4):
        w, h = 512, 288
        a = np.zeros((h, w, 3))
        sky = np.array([[0.25, 0.35, 0.55], [0.55, 0.30, 0.25], [0.15, 0.25, 0.20], [0.35, 0.32, 0.45]][k])
        t = np.linspace(0, 1, h)[:, None, None]
        a[:] = sky * (1 - t * 0.5)
        hm = fbm(512, 4, 4, rng=rng)[0, :w]
        for x in range(w):
            y0 = int(h * (0.45 + hm[x] * 0.3))
            a[y0:, x] = np.array([0.20, 0.30, 0.15]) * (0.6 + 0.4 * hm[x])
        img = to_rgb(a)
        dr = ImageDraw.Draw(img)
        for _ in range(5):
            x, y = rng.integers(40, w - 40), rng.integers(int(h * 0.5), h - 40)
            dr.rectangle([x, y, x + 6, y + 14], fill=(30, 20, 20))
        dr.rectangle([8, h - 28, 130, h - 18], fill=(170, 30, 30))
        dr.rectangle([8, h - 16, 110, h - 8], fill=(30, 70, 170))
        dr.rectangle([w - 90, 8, w - 8, 80], fill=(15, 15, 15), outline=(120, 120, 120))
        for i in range(6):
            dr.rectangle([w / 2 - 105 + i * 36, h - 34, w / 2 - 75 + i * 36, h - 6], fill=(40, 40, 45), outline=(150, 150, 150))
        img.save(os.path.join(SCREEN, f"game_{k+1}.png"))
    # windows-like desktop (generic)
    w, h = 512, 288
    img, dr = _card(w, h, (30, 70, 120))
    for i in range(6):
        dr.rectangle([12, 12 + i * 40, 40, 40 + i * 40], fill=(220, 220, 220))
    dr.rectangle([0, h - 18, w, h], fill=(25, 25, 30))
    img.save(os.path.join(SCREEN, "desktop.png"))
    # login screen of shop
    img, dr = _card(w, h, (20, 22, 28))
    center_text(dr, (0, 70, w, 130), "세븐 PC방", font(40, True), (220, 225, 235))
    dr.rectangle([156, 150, 356, 176], fill=(45, 50, 60))
    dr.rectangle([156, 186, 356, 212], fill=(45, 50, 60))
    center_text(dr, (0, 230, w, 270), "회원 로그인 / 카운터에 문의하세요", font(16), (150, 155, 165))
    img.save(os.path.join(SCREEN, "login.png"))
    # counter management program
    w, h = 1024, 576
    img, dr = _card(w, h, (27, 32, 42))
    dr.rectangle([0, 0, w, 48], fill=(20, 24, 32))
    dr.text((20, 8), "세븐 PC방 관리 프로그램", font=font(24, True), fill=(225, 230, 240))
    dr.text((w - 200, 10), "DAY 1 · 22:00", font=font(22), fill=(220, 220, 220))
    for i, t in enumerate(["좌석 현황", "주문", "메시지", "요청", "정산"]):
        dr.rectangle([20 + i * 130, 60, 140 + i * 130, 96], fill=(45, 52, 66) if i else (60, 70, 90))
        center_text(dr, (20 + i * 130, 60, 140 + i * 130, 96), t, font(18), (220, 225, 235))
    used = {5, 8, 12, 15, 19, 23, 33}     # same regulars as SeatSystem.DAY1_START
    for i in range(40):
        x, y = 30 + (i % 10) * 98, 120 + (i // 10) * 108
        c = (30, 30, 34) if i + 1 == 27 else ((70, 130, 90) if i + 1 in used else (55, 62, 76))
        dr.rectangle([x, y, x + 86, y + 92], fill=c)
        dr.text((x + 8, y + 6), f"{i+1:02d}", font=font(22, True), fill=(235, 235, 235))
        if i + 1 == 27:
            dr.text((x + 8, y + 56), "점검중", font=font(16), fill=(240, 220, 220))
    img.save(os.path.join(SCREEN, "counter_program.png"))
    # CCTV quad
    a = np.zeros((288, 512, 3))
    for q in range(4):
        n = fbm(512, 8, 4, rng=rng)[:144, :256]
        y0, x0 = (q // 2) * 144, (q % 2) * 256
        a[y0:y0 + 144, x0:x0 + 256] = (0.25 + 0.35 * n)[..., None] * np.array([0.8, 0.9, 0.85])
    a += (rng.random(a.shape[:2]) * 0.12)[..., None]
    img = to_rgb(a)
    dr = ImageDraw.Draw(img)
    dr.line([(256, 0), (256, 288)], fill=(0, 0, 0), width=3)
    dr.line([(0, 144), (512, 144)], fill=(0, 0, 0), width=3)
    for q, lab in enumerate(["CAM1 홀", "CAM2 입구", "CAM3 카운터", "CAM4 복도"]):
        dr.text(((q % 2) * 256 + 6, (q // 2) * 144 + 4), lab, font=font(14), fill=(230, 230, 230))
    img.save(os.path.join(SCREEN, "cctv.png"))
    # black off screen with dust
    a = np.ones((288, 512, 3)) * 0.02 + fbm(512, 16, 4)[:288, :512, None] * 0.03
    to_rgb(a).save(os.path.join(SCREEN, "off.png"))


# ======================================================== food & packaging
def food():
    s = 512
    # ramen block (dry noodles)
    y, x = np.mgrid[0:s, 0:s] / s
    wav = np.sin((x * 40 + np.sin(y * 60) * 0.8) * np.pi) * 0.5 + 0.5
    n = fbm(s, 16, 4)
    col = lerp(np.array([0.86, 0.70, 0.38]), np.array([0.70, 0.52, 0.25]), wav * 0.6 + n * 0.3)
    save_pbr(FOOD, "noodle_dry", col, 0.6 + wav * 0.2, wav, 3.0)
    wav2 = np.sin((x * 30 + np.sin(y * 25 + x * 10) * 1.5) * np.pi) * 0.5 + 0.5
    col = lerp(np.array([0.93, 0.80, 0.48]), np.array([0.80, 0.60, 0.30]), wav2 * 0.5 + n * 0.3)
    save_pbr(FOOD, "noodle_cooked", col, 0.3 + wav2 * 0.2, wav2, 3.0)
    # broth
    col = solid(s, [0.65, 0.20, 0.08]) * (0.8 + 0.3 * n[..., None])
    oil = (value_noise(s, 40) > 0.7).astype(float)
    col = lerp(col, np.array([0.85, 0.45, 0.1]), oil * 0.6)
    save_pbr(FOOD, "broth", col, 0.08 + oil * 0.1, n * 0.1, 0.5)
    jj = solid(s, [0.17, 0.09, 0.04]) * (0.8 + 0.4 * wav2[..., None])
    save_pbr(FOOD, "jjajang_noodle", jj, 0.3 + wav2 * 0.2, wav2, 3.0)
    bul = solid(s, [0.75, 0.22, 0.06]) * (0.8 + 0.4 * wav2[..., None])
    save_pbr(FOOD, "buldak_noodle", bul, 0.3 + wav2 * 0.2, wav2, 3.0)
    # rice
    grain = value_noise(s, 120)
    col = solid(s, [0.93, 0.92, 0.88]) * (0.85 + 0.2 * grain[..., None])
    save_pbr(FOOD, "rice", col, 0.6, grain, 4.0)
    kfr = lerp(solid(s, [0.80, 0.33, 0.12]), solid(s, [0.9, 0.85, 0.7]), (grain > 0.7) * 0.5) * (0.8 + 0.3 * n[..., None])
    save_pbr(FOOD, "kimchi_rice", kfr, 0.5, grain, 4.0)
    kim = lerp(solid(s, [0.78, 0.18, 0.08]), solid(s, [0.92, 0.85, 0.6]), (wav > 0.7) * 0.6) * (0.8 + 0.3 * n[..., None])
    save_pbr(FOOD, "kimchi", kim, 0.35, wav, 2.0)
    # egg shell / cooked egg
    save_pbr(FOOD, "egg_shell", solid(s, [0.93, 0.86, 0.74]) * (0.95 + 0.08 * n[..., None]), 0.6 + n * 0.1, value_noise(s, 200) * 0.3, 1.0)
    yy, xx = np.mgrid[-1:1:complex(0, s), -1:1:complex(0, s)]
    r = np.sqrt(xx ** 2 + yy ** 2)
    eg = lerp(solid(s, [0.97, 0.96, 0.92]), solid(s, [0.98, 0.65, 0.10]), np.clip((0.45 - r) * 10, 0, 1))
    eg = lerp(eg, solid(s, [0.65, 0.45, 0.2]), np.clip((r - 0.88) * 12, 0, 1))
    to_rgb(eg).save(os.path.join(FOOD, "fried_egg_albedo.png"))
    save_pbr(FOOD, "cheese", solid(s, [0.98, 0.72, 0.20]) * (0.95 + 0.05 * n[..., None]), 0.35, n * 0.1, 0.5)
    save_pbr(FOOD, "spam", solid(s, [0.86, 0.50, 0.45]) * (0.85 + 0.25 * n[..., None]), 0.5, n * 0.3, 2.0)
    save_pbr(FOOD, "tteok", lerp(solid(s, [0.95, 0.92, 0.86]), solid(s, [0.80, 0.18, 0.06]), n * 0.2), 0.3, n * 0.1, 1.0)
    save_pbr(FOOD, "tteokbokki_sauce", solid(s, [0.72, 0.12, 0.04]) * (0.8 + 0.3 * n[..., None]), 0.15, n * 0.2, 1.0)
    save_pbr(FOOD, "fishcake", solid(s, [0.86, 0.72, 0.50]) * (0.85 + 0.25 * fbm(s, 30, 3)[..., None]), 0.6, value_noise(s, 100), 2.0)
    fry = solid(s, [0.88, 0.70, 0.32]) * (0.8 + 0.3 * n[..., None])
    save_pbr(FOOD, "fried_golden", fry, 0.55, fbm(s, 40, 3), 3.0)
    save_pbr(FOOD, "frozen_raw", lerp(fry, solid(s, [0.9, 0.92, 0.95]), 0.45), 0.7, fbm(s, 40, 3), 2.0)
    save_pbr(FOOD, "dumpling", solid(s, [0.94, 0.90, 0.80]) * (0.9 + 0.1 * n[..., None]), 0.55, n * 0.2, 1.0)
    save_pbr(FOOD, "green_onion", lerp(solid(s, [0.30, 0.62, 0.20]), solid(s, [0.88, 0.95, 0.80]), (y > 0.6) * 1.0), 0.4, wav * 0.2, 1.0)
    save_pbr(FOOD, "coffee", solid(s, [0.12, 0.06, 0.03]) * (0.8 + 0.4 * n[..., None]), 0.1, n * 0.05, 0.3)
    save_pbr(FOOD, "icetea", solid(s, [0.75, 0.35, 0.10]) * (0.9 + 0.1 * n[..., None]), 0.1, n * 0.05, 0.3)
    save_pbr(FOOD, "sausage", solid(s, [0.62, 0.25, 0.14]) * (0.8 + 0.3 * n[..., None]), 0.35, n * 0.2, 1.0)
    save_pbr(FOOD, "ketchup", solid(s, [0.70, 0.06, 0.04]), 0.2, n * 0.1, 0.5)
    packaging()


def _pack(name, w, h, bg, title, sub, fg, accent):
    img, dr = _card(w, h, bg)
    dr.rectangle([0, int(h * 0.62), w, h], fill=accent)
    center_text(dr, (0, int(h * 0.08), w, int(h * 0.42)), title, font(int(h * 0.2), True), fg)
    center_text(dr, (0, int(h * 0.42), w, int(h * 0.6)), sub, font(int(h * 0.08)), fg)
    _age(img, 0.15, False).save(os.path.join(FOOD, f"{name}.png"))


def packaging():
    _pack("pkg_ramen", 512, 384, (200, 30, 25), "얼큰라면", "매운 소고기맛 · 120g", (255, 245, 220), (240, 200, 60))
    _pack("pkg_jjapa", 512, 384, (30, 30, 30), "짜장왕", "올리브 짜장라면", (250, 220, 120), (180, 30, 30))
    _pack("pkg_buldak", 512, 384, (25, 25, 25), "불꽃볶음면", "치즈 · 매운맛", (255, 120, 40), (240, 180, 40))
    _pack("pkg_soup", 256, 256, (220, 60, 30), "분말스프", "액상스프 별첨", (255, 240, 220), (120, 20, 10))
    _pack("can_cola", 512, 256, (170, 15, 20), "FIZZ", "콜라 355ml", (250, 250, 250), (130, 10, 15))
    _pack("can_cider", 512, 256, (40, 140, 70), "CLEAR", "사이다 355ml", (250, 250, 250), (20, 100, 50))
    _pack("can_spam", 512, 256, (20, 50, 120), "런천미트", "CLASSIC 200g", (250, 230, 60), (230, 210, 60))
    _pack("bag_fries", 384, 512, (200, 40, 30), "감자튀김", "냉동 · 1kg", (255, 230, 120), (240, 190, 40))
    _pack("bag_nugget", 384, 512, (240, 170, 40), "치킨너겟", "냉동 · 1kg", (110, 40, 20), (170, 60, 20))
    _pack("box_hotdog", 512, 256, (240, 220, 200), "모짜 핫도그", "냉동 5입", (170, 40, 30), (200, 70, 40))
    _pack("box_dumpling", 512, 256, (245, 245, 240), "고기만두", "냉동 1.2kg", (40, 80, 150), (60, 110, 180))
    _pack("box_icetea", 384, 512, (240, 160, 60), "복숭아 아이스티", "분말 · 50스틱", (120, 40, 20), (220, 90, 60))
    _pack("bag_coffee", 384, 512, (60, 40, 30), "원두커피", "블렌드 1kg", (235, 215, 180), (120, 80, 50))
    _pack("bottle_sauce", 256, 256, (250, 245, 235), "마요", "소스", (40, 60, 140), (230, 200, 60))
    _pack("box_fishcake", 512, 256, (240, 235, 220), "사각어묵", "부산식 · 1kg", (40, 90, 160), (80, 120, 190))
    _pack("box_tteok", 512, 256, (250, 248, 240), "떡볶이떡", "쌀떡 1kg", (190, 40, 30), (230, 120, 110))
    _pack("tub_kimchi", 512, 256, (230, 230, 220), "포기김치", "국내산 · 3kg", (180, 30, 20), (60, 130, 60))
    _pack("pkg_jjapa_sauce", 256, 256, (40, 30, 25), "짜장소스", "분말 · 올리브유", (250, 220, 120), (150, 30, 30))
    _pack("pkg_buldak_sauce", 256, 256, (30, 25, 25), "불꽃소스", "액상 · 매운맛", (255, 110, 40), (230, 170, 40))
    _pack("pkg_tteok_sauce", 256, 256, (200, 40, 30), "떡볶이소스", "고추장 · 1인분", (255, 240, 220), (150, 20, 15))
    _pack("bottle_ketchup", 256, 256, (200, 30, 25), "케첩", "토마토", (255, 245, 230), (240, 240, 235))
    _pack("cup_noodle", 512, 256, (230, 60, 30), "얼큰컵", "컵라면 · 65g", (255, 245, 225), (250, 210, 70))
    _pack("bag_snack", 384, 512, (250, 190, 40), "꿀감자칩", "오리지널 60g", (120, 40, 20), (200, 60, 30))
    _pack("label_broken", 512, 256, (235, 232, 222), "고장 장비", "수거함 · 함부로 버리지 마세요", (170, 30, 25), (60, 60, 60))
    _pack("cheese_pack", 256, 256, (250, 210, 60), "슬라이스", "치즈 20매", (140, 40, 20), (230, 120, 40))


if __name__ == "__main__":
    wallpaper(); floor_vinyl(); concrete(); brick_painted(); ceiling_tile()
    tile_white(); tile_white("tile_floor_grey", 6, (0.55, 0.55, 0.53), (0.2, 0.2, 0.19))
    tile_white("tile_kitchen", 10, (0.88, 0.88, 0.86), (0.35, 0.33, 0.30))
    corridor_wall(); leather(); wood_laminate()
    plastic("plastic_black", [0.035, 0.035, 0.038], 0.3, 0.45)
    plastic("plastic_beige", [0.70, 0.66, 0.56], 0.3, 0.55)
    plastic("plastic_white", [0.82, 0.81, 0.78], 0.18, 0.45)
    plastic("plastic_grey", [0.30, 0.31, 0.32], 0.3, 0.5)
    plastic("formica_white", [0.80, 0.79, 0.75], 0.6, 0.35)
    plastic("ceramic_white", [0.88, 0.87, 0.83], 0.6, 0.12)
    metal("stainless", [0.62, 0.62, 0.62], brushed=True, rough=0.28)
    metal("metal_painted_grey", [0.45, 0.46, 0.45], rust=0.3, rough=0.5)
    metal("metal_dark", [0.15, 0.15, 0.16], rough=0.4)
    metal("aluminium", [0.75, 0.76, 0.77], brushed=True, rough=0.32)
    metal("metal_rusty", [0.40, 0.38, 0.35], rust=0.8, rough=0.6)
    fabric("fabric_dark", [0.08, 0.08, 0.09]); fabric("fabric_blue", [0.12, 0.16, 0.28])
    asphalt(); granite_step(); facade_tile(); shutter(); cardboard(); paper(); rubber_mat()
    door_paint("door_green", [0.25, 0.42, 0.38]); door_paint("door_grey", [0.55, 0.55, 0.52])
    door_paint("door_wood", [0.45, 0.32, 0.22])
    seat_numbers(); posters(); signs(); screens(); food()
    print("textures done")
