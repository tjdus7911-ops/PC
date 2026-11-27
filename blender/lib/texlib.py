"""Procedural, tileable texture helpers (numpy + Pillow).

All textures in this project are generated from code so that every pixel is
original work with no third-party licence attached.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

RNG = np.random.default_rng(1998)
FONT_PATH = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
FONT_BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
KR_INDEX = 1  # face index of "Noto Sans CJK KR" inside the .ttc collection


def font(size, bold=False):
    path = FONT_BOLD if bold and os.path.exists(FONT_BOLD) else FONT_PATH
    try:
        return ImageFont.truetype(path, size, index=KR_INDEX)
    except Exception:
        return ImageFont.truetype(path, size)


# ---------------------------------------------------------------- noise
def value_noise(size, cells, rng=RNG):
    """Tileable bilinear value noise in [0,1]."""
    g = rng.random((cells, cells))
    x = np.linspace(0, cells, size, endpoint=False)
    xi = np.floor(x).astype(int)
    xf = x - xi
    xf = xf * xf * (3 - 2 * xf)
    x0, x1 = xi % cells, (xi + 1) % cells
    a = g[np.ix_(x0, x0)]
    b = g[np.ix_(x0, x1)]
    c = g[np.ix_(x1, x0)]
    d = g[np.ix_(x1, x1)]
    fy = xf[:, None]
    fx = xf[None, :]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(size, base=4, octaves=5, persistence=0.5, rng=RNG):
    out = np.zeros((size, size))
    amp, tot, cells = 1.0, 0.0, base
    for _ in range(octaves):
        if cells > size:
            break
        out += value_noise(size, cells, rng) * amp
        tot += amp
        amp *= persistence
        cells *= 2
    return out / tot


def blotches(size, count, rmin, rmax, rng=RNG, soft=True):
    """Tileable soft stain blobs, returns [0,1] mask."""
    yy, xx = np.mgrid[0:size, 0:size]
    m = np.zeros((size, size))
    n = fbm(size, 8, 4, rng=rng)
    for _ in range(count):
        cx, cy = rng.random(2) * size
        r = rng.uniform(rmin, rmax) * size
        dx = np.minimum(np.abs(xx - cx), size - np.abs(xx - cx))
        dy = np.minimum(np.abs(yy - cy), size - np.abs(yy - cy))
        d = np.sqrt(dx * dx + dy * dy) / r + (n - 0.5) * 0.6
        v = np.clip(1 - d, 0, 1)
        m = np.maximum(m, v if soft else (v > 0.05).astype(float))
    return m


def scratches(size, count, rng=RNG, length=(0.05, 0.25)):
    img = Image.new("L", (size, size), 0)
    dr = ImageDraw.Draw(img)
    for _ in range(count):
        x, y = rng.random(2) * size
        ang = rng.uniform(0, np.pi)
        ln = rng.uniform(*length) * size
        x2, y2 = x + np.cos(ang) * ln, y + np.sin(ang) * ln
        dr.line([(x, y), (x2, y2)], fill=int(rng.uniform(80, 255)), width=1)
    return np.asarray(img).astype(float) / 255.0


def grid_lines(size, n, width_px, offset=0):
    """1 on grout lines of an n x n grid."""
    c = np.arange(size)
    step = size / n
    m = ((c + offset) % step) < width_px
    return np.maximum(m[None, :], m[:, None]).astype(float)


# ---------------------------------------------------------------- output
def to_rgb(arr):
    return Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8))


def normal_from_height(h, strength=2.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def save_pbr(outdir, name, albedo, rough, height=None, nstrength=2.0, metal=None):
    os.makedirs(outdir, exist_ok=True)
    rough = np.broadcast_to(np.asarray(rough, dtype=float), albedo.shape[:2]).copy()
    if height is not None:
        height = np.broadcast_to(np.asarray(height, dtype=float), albedo.shape[:2]).copy()
    to_rgb(albedo).save(os.path.join(outdir, f"{name}_albedo.png"))
    to_rgb(np.dstack([rough] * 3) if rough.ndim == 2 else rough).convert("L").save(
        os.path.join(outdir, f"{name}_rough.png"))
    if height is not None:
        to_rgb(normal_from_height(height, nstrength)).save(os.path.join(outdir, f"{name}_normal.png"))
    if metal is not None:
        to_rgb(np.dstack([metal] * 3)).convert("L").save(os.path.join(outdir, f"{name}_metal.png"))


def tint(mask, color):
    return mask[..., None] * np.array(color)[None, None, :]


def lerp(a, b, t):
    if np.ndim(t) == 2:
        t = t[..., None]
    return a * (1 - t) + b * t


def solid(size, color):
    return np.ones((size, size, 3)) * np.array(color)
