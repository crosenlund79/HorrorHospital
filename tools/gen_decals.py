#!/usr/bin/env python3
"""Operation 007: decal textures for localised wear (projected by Decal nodes that
tools/gen_ward.py places room by room).

    python3 tools/gen_decals.py [<polyhaven_texture_dir>]

Writes assets/graphics/template_decal_*.png (RGBA: colour + coverage). Everything is
procedural (fixed seeds) except the exposed brickwork, which is cut from the CC0 Poly Haven
`red_brick_03` set when its 2k maps are given (<dir>/red_brick_03/{Diffuse,nor_gl}.jpg);
without it the existing brick decal is kept.
"""
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "graphics")


def fbm(rng, size, base, octaves, wrap=False):
    acc = np.zeros((size, size), np.float32)
    amp = tot = 0.0
    amp = 1.0
    for o in range(octaves):
        n = base * 2 ** o
        g = rng.random((n + 1, n + 1)).astype(np.float32)
        if wrap:
            g[-1, :] = g[0, :]
            g[:, -1] = g[:, 0]
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
        acc += np.asarray(im, np.float32) / 255.0 * amp
        tot += amp
        amp *= 0.5
    acc /= tot
    lo, hi = np.percentile(acc, 1), np.percentile(acc, 99)
    return np.clip((acc - lo) / (hi - lo), 0, 1)


def coords(size):
    v = (np.arange(size, dtype=np.float32) + 0.5) / size * 2.0 - 1.0
    x, y = np.meshgrid(v, v)
    return x, y


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, rgb, a):
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.clip(a, 0, 1)[..., None]], -1)
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "template_decal_%s.png" % name))
    print("wrote decal", name)


def edge_fade(x, y, inner=0.6):
    r = np.maximum(np.abs(x), np.abs(y))
    return 1.0 - smooth(inner, 0.98, r)


def water_stain(seed, size=512, tint=(0.50, 0.43, 0.33), rings=3):
    """A dried water blotch: a pale centre, darker tide lines where the water stopped."""
    rng = np.random.default_rng(seed)
    x, y = coords(size)
    n = fbm(rng, size, 3, 5)
    n2 = fbm(rng, size, 8, 4)
    r = np.sqrt(x * x + y * y) + (n - 0.5) * 0.55
    body = 1.0 - smooth(0.45, 0.78, r)
    a = body * (0.25 + 0.35 * n2)
    for k in range(rings):
        rr = 0.78 - k * 0.16 + (rng.random() - 0.5) * 0.05
        a += np.exp(-((r - rr) / (0.014 + 0.01 * k)) ** 2) * (0.55 - 0.12 * k) * (0.6 + 0.6 * n2)
    a *= edge_fade(x, y)
    col = np.ones((size, size, 3), np.float32) * np.array(tint, np.float32)
    col *= (0.75 + 0.4 * n2)[..., None]
    return col, a


def mould(seed, size=512):
    rng = np.random.default_rng(seed)
    x, y = coords(size)
    n = fbm(rng, size, 4, 6)
    speck = fbm(rng, size, 64, 2)
    r = np.sqrt(x * x + y * y) + (n - 0.5) * 0.7
    cover = (1.0 - smooth(0.2, 0.85, r)) * (0.45 + 0.55 * smooth(0.3, 0.75, speck * 0.5 + n * 0.6))
    a = np.clip(cover * 1.1, 0, 1) * edge_fade(x, y)
    col = np.stack([0.10 + 0.08 * n, 0.12 + 0.10 * n, 0.08 + 0.05 * n], -1)
    return col, a


def soot(seed, size=512):
    """Smoke staining rising up a wall from a fire: dense at the bottom, feathering up."""
    rng = np.random.default_rng(seed)
    x, y = coords(size)          # y: -1 top .. 1 bottom (image rows)
    n = fbm(rng, size, 3, 6)
    up = (1.0 - y) * 0.5         # 0 bottom .. 1 top
    width = 0.35 + up * 0.55 + (n - 0.5) * 0.4
    plume = 1.0 - smooth(width * 0.6, width, np.abs(x + (n - 0.5) * 0.3))
    a = plume * (1.0 - smooth(0.55, 1.0, up + (n - 0.5) * 0.3)) * (0.55 + 0.6 * n)
    a *= smooth(0.97, 0.85, np.abs(x)) * smooth(1.0, 0.9, y)
    col = np.stack([0.04 + 0.03 * n, 0.035 + 0.025 * n, 0.03 + 0.02 * n], -1)
    return col, np.clip(a, 0, 1)


def streaks(seed, size=512, tint=(0.36, 0.31, 0.25)):
    """Rust/water runs down a wall from a sill or a pipe."""
    rng = np.random.default_rng(seed)
    x, y = coords(size)
    cols = rng.random(size).astype(np.float32)
    lines = np.asarray(Image.fromarray((cols[None, :].repeat(4, 0) * 255).astype(np.uint8)).resize(
        (size, 4), Image.BILINEAR), np.float32)[0] / 255.0
    lines = smooth(0.72, 0.95, lines)[None, :].repeat(size, 0)
    n = fbm(rng, size, 6, 4)
    length = 0.2 + 0.8 * fbm(rng, size, 10, 2)[0:1, :].repeat(size, 0)
    down = (y + 1.0) * 0.5     # 0 top .. 1 bottom
    a = lines * (1.0 - smooth(length * 0.7, length, down)) * (0.45 + 0.6 * n)
    a += (1.0 - smooth(0.0, 0.08, down)) * 0.5 * n        # the source along the top edge
    a *= smooth(0.98, 0.85, np.abs(x))
    col = np.ones((size, size, 3), np.float32) * np.array(tint, np.float32) * (0.7 + 0.5 * n)[..., None]
    return col, np.clip(a, 0, 1)


def footprints(seed, size=512):
    """A walked trail of shoe prints through dust (prints are darker: dust displaced)."""
    rng = np.random.default_rng(seed)
    a = np.zeros((size, size), np.float32)
    x, y = coords(size)
    n = fbm(rng, size, 24, 2)
    for i in range(6):
        side = -1 if i % 2 == 0 else 1
        cy = -0.85 + i * 0.34 + (rng.random() - 0.5) * 0.04
        cx = side * 0.16 + (rng.random() - 0.5) * 0.04
        ang = (rng.random() - 0.5) * 0.25
        u = (x - cx) * np.cos(ang) - (y - cy) * np.sin(ang)
        v = (x - cx) * np.sin(ang) + (y - cy) * np.cos(ang)
        sole = ((u / 0.075) ** 2 + ((v + 0.04) / 0.12) ** 2) < 1.0
        heel = ((u / 0.065) ** 2 + ((v - 0.13) / 0.05) ** 2) < 1.0
        a = np.maximum(a, (sole | heel).astype(np.float32) * (0.55 + 0.35 * rng.random()))
    from_scuff = a * (0.6 + 0.5 * n)
    col = np.ones((size, size, 3), np.float32) * np.array([0.12, 0.11, 0.10], np.float32)
    return col, np.clip(from_scuff, 0, 1) * 0.8


def drag_marks(seed, size=512):
    """Parallel scrapes where a bed or cabinet was dragged across the floor."""
    rng = np.random.default_rng(seed)
    x, y = coords(size)
    n = fbm(rng, size, 6, 4)
    a = np.zeros((size, size), np.float32)
    for cx in (-0.55, 0.55):
        for k in range(4):
            off = cx + (k - 1.5) * 0.035 + (rng.random() - 0.5) * 0.02
            w = 0.006 + 0.008 * rng.random()
            a += np.exp(-((x - off - y * 0.04) / w) ** 2) * (0.35 + 0.4 * rng.random())
    a *= (0.5 + 0.7 * n) * smooth(1.0, 0.8, np.abs(y))
    col = np.ones((size, size, 3), np.float32) * np.array([0.10, 0.09, 0.08], np.float32)
    return col, np.clip(a, 0, 1) * 0.75


def dust(seed, size=512):
    rng = np.random.default_rng(seed)
    x, y = coords(size)
    n = fbm(rng, size, 4, 6)
    r = np.sqrt(x * x + y * y) + (n - 0.5) * 0.6
    a = (1.0 - smooth(0.3, 0.95, r)) * (0.35 + 0.5 * n)
    col = np.ones((size, size, 3), np.float32) * np.array([0.47, 0.45, 0.41], np.float32) * (0.9 + 0.2 * n)[..., None]
    return col, a


def floor_stain(seed, size=512):
    """An old dark spill soaked into the floor (oil, medicine, disinfectant)."""
    rng = np.random.default_rng(seed)
    x, y = coords(size)
    n = fbm(rng, size, 3, 6)
    r = np.sqrt((x * 1.2) ** 2 + y * y) + (n - 0.5) * 0.65
    body = 1.0 - smooth(0.35, 0.7, r)
    rim = np.exp(-((r - 0.62) / 0.03) ** 2) * 0.35
    a = np.clip(body * (0.45 + 0.4 * n) + rim, 0, 1) * edge_fade(x, y)
    col = np.ones((size, size, 3), np.float32) * np.array([0.16, 0.12, 0.08], np.float32) * (0.8 + 0.4 * n)[..., None]
    return col, a


def brick(src, size=1024):
    """Plaster fallen off a wall: brickwork showing, a ragged plaster edge and mortar dust."""
    rng = np.random.default_rng(73)
    alb = np.asarray(Image.open(os.path.join(src, "red_brick_03", "Diffuse.jpg")).convert("RGB").resize(
        (size, size), Image.LANCZOS), np.float32) / 255.0
    nrm = Image.open(os.path.join(src, "red_brick_03", "nor_gl.jpg")).convert("RGB").resize((size, size), Image.LANCZOS)
    x, y = coords(size)
    n = fbm(rng, size, 3, 6)
    r = np.sqrt((x * 0.9) ** 2 + (y * 1.15) ** 2) + (n - 0.5) * 0.5
    hole = 1.0 - smooth(0.55, 0.6, r)
    rim = np.exp(-((r - 0.6) / 0.035) ** 2) * (1.0 - hole)
    # old lime and soot dull the brick; the broken plaster edge is pale
    col = alb * np.array([0.78, 0.72, 0.68], np.float32) * (0.8 + 0.3 * n)[..., None]
    col = col * hole[..., None] + np.array([0.62, 0.6, 0.55], np.float32) * rim[..., None] * (1 - hole[..., None])
    a = np.clip(hole + rim * 0.9, 0, 1)
    save("brick", col, a)
    nrm.save(os.path.join(OUT, "template_decal_brick_normal.png"))
    print("wrote decal brick_normal")


def main():
    save("water_stain", *water_stain(11))
    save("ceiling_leak", *water_stain(12, tint=(0.44, 0.38, 0.28), rings=4))
    save("mould", *mould(13))
    save("soot", *soot(14))
    save("streaks", *streaks(15))
    save("footprints", *footprints(16))
    save("drag_marks", *drag_marks(17))
    save("dust", *dust(18))
    save("floor_stain", *floor_stain(19))
    if len(sys.argv) > 1:
        brick(sys.argv[1])


if __name__ == "__main__":
    main()
