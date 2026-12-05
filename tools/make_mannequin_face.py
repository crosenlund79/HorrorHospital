"""Paints the mannequin's faded 1950s face: assets/graphics/template_mannequin_face.png.

RGBA: rgb = paint colour, alpha = paint coverage over the fibreglass skin.
UV mapping matches tools/blender/build_mannequin.py face_uv():
u = 0.5 + x / 0.2, v = (y + 0.02) / 0.24 in head-local metres (head centre y = 0.095),
image row = (1 - v) * size.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "graphics", "template_mannequin_face.png")
CY = 0.095


def px(x, y):
    u = 0.5 + x / 0.2
    v = (y + 0.02) / 0.24
    return (u * SIZE, (1.0 - v) * SIZE)


def layer():
    return Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))


def poly(draw, pts, fill):
    draw.polygon([px(*p) for p in pts], fill=fill)


def eye_arcs(cx, cy, w, h, tilt=0.0, n=24):
    """Upper and lower lid arcs (left to right) of an almond eye; tilt lifts the outer corner."""
    up, lo = [], []
    for i in range(n + 1):
        t = -1.0 + 2.0 * i / n
        x = cx + t * w / 2
        k = max(0.0, 1.0 - t * t)
        dy = tilt * t
        up.append((x, cy + dy + h / 2 * k ** 0.75))
        lo.append((x, cy + dy - h * 0.36 * k ** 0.9))
    return up, lo


def main():
    img = layer()
    # soft blush, very faded
    blush = layer()
    d = ImageDraw.Draw(blush)
    for s in (-1, 1):
        x0, y0 = px(s * 0.042 - 0.012, CY - 0.012)
        x1, y1 = px(s * 0.042 + 0.012, CY - 0.034)
        d.ellipse([min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)], fill=(170, 92, 84, 60))
    img = Image.alpha_composite(img, blush.filter(ImageFilter.GaussianBlur(28)))

    paint = layer()
    d = ImageDraw.Draw(paint)
    for s in (-1, 1):
        ex, ey = s * 0.031, CY + 0.011
        # sclera (barely whiter than the skin), iris, pupil, painted highlight
        up, lo = eye_arcs(ex, ey, 0.026, 0.0095, tilt=s * 0.0012)
        poly(d, up + list(reversed(lo)), (222, 214, 198, 200))
        ix, iy = px(ex + s * 0.001, ey + 0.0005)
        r = 0.0056 * SIZE / 0.2
        d.ellipse([ix - r, iy - r * 1.15, ix + r, iy + r * 1.15], fill=(74, 62, 54, 255))
        r2 = r * 0.45
        d.ellipse([ix - r2, iy - r2 * 1.15, ix + r2, iy + r2 * 1.15], fill=(24, 20, 18, 255))
        hx, hy = ix - s * r * 0.3, iy - r * 0.45
        d.ellipse([hx - 4, hy - 4, hx + 4, hy + 4], fill=(235, 230, 220, 230))
        # upper lid line and a few painted lashes toward the outer corner
        d.line([px(*p) for p in up], fill=(46, 34, 28, 255), width=7)
        for k in range(5):
            x, y = up[12 + s * (2 + 2 * k)] if 0 <= 12 + s * (2 + 2 * k) <= 24 else up[12]
            d.line([px(x, y), px(x + s * 0.0012 * (1 + k * 0.4), y + 0.0026)], fill=(46, 34, 28, 230), width=3)
        # thin arched brow
        brow = [(ex - s * 0.015 + s * 0.03 * i / 16,
                 CY + 0.027 + 0.0045 * math.sin(math.pi * min(1.0, i / 12.0))) for i in range(17)]
        d.line([px(*p) for p in brow], fill=(70, 52, 40, 235), width=6)
    # lips: cupid's bow upper lip and fuller lower lip, faded red
    ly = CY - 0.047
    upper = [(-0.018, ly), (-0.009, ly + 0.0045), (-0.003, ly + 0.0055), (0.0, ly + 0.0042), (0.003, ly + 0.0055),
             (0.009, ly + 0.0045), (0.018, ly), (0.0, ly - 0.0012)]
    poly(d, upper, (150, 62, 58, 235))
    lower = [(-0.017, ly - 0.0003), (-0.008, ly - 0.0055), (0.0, ly - 0.0068), (0.008, ly - 0.0055),
             (0.017, ly - 0.0003), (0.0, ly - 0.0015)]
    poly(d, lower, (162, 70, 64, 235))
    d.line([px(-0.0175, ly - 0.0002), px(0.0, ly - 0.0013), px(0.0175, ly - 0.0002)], fill=(92, 36, 34, 255), width=3)
    paint = paint.filter(ImageFilter.GaussianBlur(1.6))
    img = Image.alpha_composite(img, paint)

    # age: worn, flaked paint and scratches
    a = np.asarray(img).astype(np.float32)
    rng = np.random.default_rng(11)
    wear = rng.random((SIZE // 16, SIZE // 16)).astype(np.float32)
    wear = np.asarray(Image.fromarray((wear * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.BICUBIC),
                      np.float32) / 255.0
    fine = rng.random((SIZE, SIZE)).astype(np.float32)
    keep = np.clip(0.55 + 0.6 * wear, 0.0, 1.0) * np.where(fine < 0.06, 0.4, 1.0)
    a[..., 3] *= keep
    a[..., :3] = a[..., :3] * (0.82 + 0.18 * wear[..., None])
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(OUT, optimize=True)
    print("wrote", OUT)


main()
