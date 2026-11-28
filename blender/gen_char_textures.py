"""Procedural textures for the NPC characters: clothing fabrics, hair, skin and painted faces.

Faces are painted for a cylindrical head unwrap (front of the face at u = 0.5, v = 0 at the jaw
ring, v = 1 at the crown), matching charkit.loft(head_uv=...).
Run: python3 blender/gen_char_textures.py  →  blender/build/textures/{surfaces,characters}
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "lib")]
from texlib import *  # noqa

ROOT = os.path.dirname(HERE)
TEX = os.path.join(ROOT, "blender", "build", "textures")
SURF = os.path.join(TEX, "surfaces")
CHAR = os.path.join(TEX, "characters")
S = 512
X = np.linspace(0, 1, S, endpoint=False)[None, :]
Y = np.linspace(0, 1, S, endpoint=False)[:, None]


def srgb(c):
    return np.array(c, dtype=float) / 255.0


# ------------------------------------------------------------------ fabrics
def fabric(name, color, kind, wear=0.25):
    """color: sRGB 0-255. kind: cotton | knit | fleece | denim | puffer | canvas | slacks | nylon."""
    base = srgb(color)
    n = fbm(S, 6, 5)
    h = np.zeros((S, S))
    rough = 0.85
    col = np.broadcast_to(base, (S, S, 3)).copy()
    if kind == "cotton":
        h = 0.5 + 0.25 * np.sin(X * 2 * np.pi * 160) * np.sin(Y * 2 * np.pi * 160) + 0.3 * fbm(S, 32, 3)
        rough = 0.88
    elif kind == "knit":      # ribbed jersey (hoodies, sweaters)
        rib = np.abs(np.sin(X * 2 * np.pi * 56))
        h = rib * 0.7 + 0.3 * fbm(S, 48, 3)
        col = col * (0.86 + 0.18 * rib[..., None] * np.ones((S, 1, 1)))
        rough = 0.92
    elif kind == "fleece":
        h = fbm(S, 64, 4)
        col = col * (0.88 + 0.22 * h[..., None])
        rough = 0.95
    elif kind == "denim":     # diagonal twill, white weft showing through
        tw = (np.sin((X * 3 + Y) * 2 * np.pi * 70) * 0.5 + 0.5)
        fade = fbm(S, 5, 5)
        col = lerp(col, np.array([0.82, 0.84, 0.88]), np.clip(tw * 0.22 + (fade - 0.5) * 0.35, 0, 1))
        h = tw * 0.6 + 0.4 * fbm(S, 40, 3)
        rough = 0.8
    elif kind == "puffer":    # quilted channels (6 per tile) with stitched seams
        ch = np.abs(np.sin(Y * 2 * np.pi * 6)) ** 0.45
        seam = (np.abs(np.sin(Y * 2 * np.pi * 6)) < 0.08).astype(float)
        h = ch * 0.9 + 0.1 * fbm(S, 24, 3)
        col = col * (0.75 + 0.35 * ch[..., None] * np.ones((1, S, 1)))
        col = lerp(col, col * 0.45, seam * np.ones((1, S)))
        rough = 0.42 + 0.1 * (1 - ch) * np.ones((1, S))
    elif kind == "canvas":
        h = 0.5 + 0.25 * (np.sin(X * 2 * np.pi * 90) + np.sin(Y * 2 * np.pi * 90)) * 0.5 + 0.3 * fbm(S, 24, 3)
        rough = 0.86
    elif kind == "slacks":
        h = 0.5 + 0.2 * np.sin((X + Y) * 2 * np.pi * 120) + 0.2 * fbm(S, 32, 3)
        rough = 0.75
    elif kind == "nylon":     # training pants / windbreaker
        h = 0.3 * fbm(S, 16, 4)
        rough = 0.55
    col = col * (0.92 + 0.12 * n[..., None])
    worn = np.clip(fbm(S, 4, 4) - (1 - wear), 0, 1) * 2
    col = lerp(col, col * 1.12 + 0.03, worn * 0.5)
    if np.ndim(rough) == 0:
        rough = rough + 0.05 * n
    save_pbr(SURF, name, np.clip(col, 0, 1), rough, h, 1.6)


def hair(name, color):
    base = srgb(color)
    rng = np.random.default_rng(abs(hash(name)) % 2 ** 32)
    streaks = np.asarray(Image.fromarray((rng.random((8, S)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)) / 255.0
    fine = np.asarray(Image.fromarray((rng.random((24, S)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)) / 255.0
    s = streaks * 0.6 + fine * 0.4
    col = base * (0.7 + 0.6 * s[..., None])
    save_pbr(SURF, name, np.clip(col, 0, 1), 0.48 - 0.12 * s, s, 2.0)


def charred(name, kind):
    """Burnt skin / cloth: black-brown crust, cracks with a faint ember glow in the albedo."""
    n = fbm(S, 10, 6)
    cells = value_noise(S, 40)
    crack = (np.abs(cells - 0.5) < 0.03).astype(float)
    crack = np.asarray(Image.fromarray((crack * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) / 255.0
    base = np.array([0.06, 0.045, 0.04]) if kind == "skin" else np.array([0.035, 0.032, 0.03])
    col = base * (0.6 + 0.9 * n[..., None])
    ash = np.clip(fbm(S, 5, 4) - 0.55, 0, 1) * 2
    col = lerp(col, np.array([0.32, 0.3, 0.28]), ash * 0.6)
    col = lerp(col, np.array([0.45, 0.12, 0.03]), crack * (0.6 if kind == "skin" else 0.25))
    save_pbr(SURF, name, np.clip(col, 0, 1), 0.85 - 0.2 * crack, n - crack * 0.6, 3.0)


def skin(name, color):
    base = srgb(color)
    n = fbm(S, 24, 4)
    blot = fbm(S, 6, 4)
    col = base * (0.95 + 0.08 * n[..., None]) * np.array([1.0, 0.985, 0.98]) ** ((blot - 0.5) * 4)[..., None]
    save_pbr(SURF, name, np.clip(col, 0, 1), 0.55 + 0.1 * n, n * 0.3, 0.8)


# ------------------------------------------------------------------ faces
W, H = 1024, 512


def face(name, skin_rgb, f):
    """f: dict(brow=(rgb, thick), eye=(width, tired), lips=rgb, stubble, wrinkles, blush, mask, hairline)."""
    k = 2   # supersample
    img = Image.new("RGB", (W * k, H * k), tuple(skin_rgb))
    d = ImageDraw.Draw(img, "RGBA")
    n = (fbm(256, 8, 4) * 255).astype(np.uint8)
    tex = Image.fromarray(n).resize((W * k, H * k))
    img = Image.composite(img, Image.new("RGB", img.size, tuple(int(c * 0.93) for c in skin_rgb)), tex)
    d = ImageDraw.Draw(img, "RGBA")

    def U(u):
        return u * W * k

    def V(v):
        return (1 - v) * H * k
    cx = 0.5
    # soft shading: sides of the face darker, under-chin darker
    for i in range(40):
        a = int(2 + i * 0.5)
        d.rectangle([0, 0, U(0.18 + i * 0.002), H * k], fill=(40, 20, 10, 2))
        d.rectangle([U(0.82 - i * 0.002), 0, W * k, H * k], fill=(40, 20, 10, 2))
    d.rectangle([0, V(0.12), W * k, H * k], fill=(60, 30, 20, 40))
    ew, tired = f.get("eye", (0.045, 0.0))
    eye_v = 0.535
    if f.get("hollow") or f.get("charred"):
        # no eyes, only dark sockets (ghosts): skip the normal features
        if f.get("charred"):
            img = Image.new("RGB", (W * k, H * k), (16, 12, 10))
            d = ImageDraw.Draw(img, "RGBA")
            rng = np.random.default_rng(9)
            for i in range(260):
                x, y = rng.uniform(0, W * k), rng.uniform(0, H * k)
                d.line([x, y, x + rng.uniform(-40, 40), y + rng.uniform(-40, 40)], fill=(120, 40, 12, 120), width=2)
        for s in (-1, 1):
            ex = cx + s * 0.062
            d.ellipse([U(ex - ew * 0.9), V(eye_v + 0.05), U(ex + ew * 0.9), V(eye_v - 0.045)], fill=(4, 3, 3, 255))
        d.ellipse([U(cx - 0.03), V(0.27), U(cx + 0.03), V(0.22)], fill=(10, 6, 6, 230))
        img = img.filter(ImageFilter.GaussianBlur(2 * k)).resize((W, H), Image.LANCZOS)
        os.makedirs(CHAR, exist_ok=True)
        img.save(os.path.join(CHAR, f"face_{name}.png"))
        return
    for s in (-1, 1):
        ex = cx + s * 0.062
        # eye socket shadow / eye bags
        d.ellipse([U(ex - ew * 0.95), V(eye_v + 0.055), U(ex + ew * 0.95), V(eye_v - 0.05)], fill=(70, 40, 30, 38 + int(60 * tired)))
        if tired:
            d.arc([U(ex - ew * 0.8), V(eye_v - 0.02), U(ex + ew * 0.8), V(eye_v - 0.075)], 20, 160, fill=(90, 55, 50, 120), width=3 * k)
        # sclera, iris, upper lid line
        d.ellipse([U(ex - ew * 0.55), V(eye_v + 0.022), U(ex + ew * 0.55), V(eye_v - 0.018)], fill=(215, 205, 195, 255))
        d.ellipse([U(ex - ew * 0.2 + s * 0.002), V(eye_v + 0.024), U(ex + ew * 0.2 + s * 0.002), V(eye_v - 0.02)], fill=(38, 26, 20, 255))
        d.ellipse([U(ex - ew * 0.07), V(eye_v + 0.008), U(ex + ew * 0.07), V(eye_v - 0.004)], fill=(10, 8, 8, 255))
        d.line([U(ex - ew * 0.6), V(eye_v + 0.012), U(ex), V(eye_v + 0.03), U(ex + ew * 0.6), V(eye_v + 0.014)], fill=(25, 15, 12, 255), width=4 * k, joint="curve")
        # brow
        bc, bt = f.get("brow", ((40, 30, 25), 1.0))
        d.line([U(ex - s * ew * 0.75), V(eye_v + 0.085), U(ex + s * 0.01), V(eye_v + 0.11), U(ex + s * ew * 0.85), V(eye_v + 0.098)],
               fill=tuple(bc) + (235,), width=int(7 * bt * k), joint="curve")
    # nose: shadow + nostrils (the nose itself is geometry)
    d.polygon([(U(cx - 0.012), V(0.47)), (U(cx + 0.012), V(0.47)), (U(cx + 0.02), V(0.36)), (U(cx - 0.02), V(0.36))], fill=(80, 45, 35, 35))
    for s in (-1, 1):
        d.ellipse([U(cx + s * 0.014 - 0.006), V(0.37), U(cx + s * 0.014 + 0.006), V(0.35)], fill=(60, 30, 25, 140))
    # mouth
    lc = f.get("lips", (170, 95, 85))
    d.ellipse([U(cx - 0.038), V(0.268), U(cx + 0.038), V(0.236)], fill=tuple(lc) + (150,))
    d.line([U(cx - 0.04), V(0.252), U(cx), V(0.249), U(cx + 0.04), V(0.252)], fill=(70, 35, 30, 200), width=3 * k, joint="curve")
    if f.get("stubble"):
        st = Image.fromarray(((np.random.default_rng(3).random((H * k // 4, W * k // 4)) > 0.55) * 255).astype(np.uint8)).resize(img.size)
        mask = Image.new("L", img.size, 0)
        md = ImageDraw.Draw(mask)
        md.ellipse([U(cx - 0.14), V(0.33), U(cx + 0.14), V(-0.05)], fill=int(90 * f["stubble"]))
        md.ellipse([U(cx - 0.05), V(0.24), U(cx + 0.05), V(0.2)], fill=0)
        img = Image.composite(Image.new("RGB", img.size, (55, 45, 40)), img, Image.fromarray((np.asarray(st) / 255.0 * np.asarray(mask)).astype(np.uint8)))
        d = ImageDraw.Draw(img, "RGBA")
    if f.get("wrinkles"):
        for s in (-1, 1):
            d.arc([U(cx + s * 0.05 - 0.03), V(0.36), U(cx + s * 0.05 + 0.03), V(0.22)], 90 + s * 60 - 30, 90 + s * 60 + 30, fill=(90, 55, 45, 110), width=3 * k)
        for i in range(3):
            d.line([U(cx - 0.06), V(0.70 + i * 0.03), U(cx + 0.06), V(0.70 + i * 0.03)], fill=(100, 60, 50, 60), width=2 * k)
    if f.get("blush"):
        for s in (-1, 1):
            d.ellipse([U(cx + s * 0.085 - 0.03), V(0.45), U(cx + s * 0.085 + 0.03), V(0.37)], fill=(220, 110, 110, 40))
    # hairline / scalp shading on the top & back (under the hair shell)
    hc = f.get("scalp", (50, 40, 35))
    d.rectangle([0, 0, W * k, V(0.86)], fill=tuple(hc) + (200,))
    d.rectangle([0, 0, U(0.3), V(0.58)], fill=tuple(hc) + (140,))
    d.rectangle([U(0.7), 0, W * k, V(0.58)], fill=tuple(hc) + (140,))
    img = img.filter(ImageFilter.GaussianBlur(1.2 * k)).resize((W, H), Image.LANCZOS)
    os.makedirs(CHAR, exist_ok=True)
    img.save(os.path.join(CHAR, f"face_{name}.png"))


SKINS = {"light": (226, 190, 165), "medium": (206, 166, 136), "tan": (184, 140, 108), "pale": (234, 205, 186)}
FABRICS = [
    ("cl_hoodie_grey", (128, 128, 130), "knit"), ("cl_hoodie_beige", (196, 178, 150), "knit"),
    ("cl_hoodie_black", (36, 36, 38), "knit"), ("cl_tee_black", (30, 30, 32), "cotton"),
    ("cl_shirt_white", (214, 214, 210), "cotton"), ("cl_shirt_check", (120, 70, 60), "cotton"),
    ("cl_fleece_maroon", (110, 40, 45), "fleece"), ("cl_cardigan_navy", (40, 48, 74), "knit"),
    ("cl_puffer_black", (26, 26, 28), "puffer"), ("cl_vest_navy", (30, 38, 60), "puffer"),
    ("cl_jacket_olive", (82, 86, 58), "canvas"), ("cl_jeans_blue", (58, 76, 110), "denim"),
    ("cl_jeans_black", (34, 34, 38), "denim"), ("cl_slacks_charcoal", (52, 54, 58), "slacks"),
    ("cl_slacks_grey", (96, 94, 90), "slacks"), ("cl_training_black", (24, 24, 26), "nylon"),
    ("cl_leggings_black", (20, 20, 22), "nylon"), ("cl_apron_black", (28, 28, 30), "canvas"),
]
HAIRS = {"hair_black": (22, 20, 20), "hair_darkbrown": (48, 34, 26), "hair_grey": (120, 116, 112), "hair_brown": (86, 58, 40)}


def main():
    for name, c, kind in FABRICS:
        fabric(name, c, kind)
    for name, c in HAIRS.items():
        hair(name, c)
    for t, c in SKINS.items():
        skin("skin_" + t, c)
    charred("skin_charred", "skin")
    charred("cl_charred", "cloth")
    import bpy  # noqa: F401  (mathutils comes with bpy)
    sys.path.insert(0, HERE)
    from characters import CHARACTERS
    for spec in CHARACTERS:
        face(spec["id"], SKINS.get(spec["skin"], (20, 14, 12)), spec["face"])
    print("character textures:", len(FABRICS), "fabrics,", len(HAIRS), "hair,", len(CHARACTERS), "faces")


if __name__ == "__main__":
    main()
