#!/usr/bin/env python3
"""Operation 007: localised deterioration for the ward (third floor).

Writes three small world-space maps that src/environment/decay.gdshader samples by the
surface's world position (x, z) over DECAY_RECT, so damage is concentrated where decades
of leaking roofs, a fire or neglect would actually have left it, and some rooms stay
remarkably intact:

  assets/graphics/template_decay_map.png   R deterioration (peeling, cracks)
                                          G water (damp, leaks, tide marks, moss, puddles)
                                          B scorch (the burn ward and the smoke it vented)
                                          A dust (settled on floors; walked paths cleared)
  assets/graphics/template_paint_hi_map.png  upper wall paint per room (RGB)
  assets/graphics/template_paint_lo_map.png  dado paint per room (RGB)

    python3 tools/gen_decay_map.py

Deterministic (fixed seed). The maps are template_ assets: a user file in custom/ does not
apply here (the shader reads them as material parameters, not through the resolver).
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "graphics")

X0, Z0, SX, SZ = -8.4, -7.0, 16.8, 12.0          # must match decay_rect in the materials
PPM = 40                                        # pixels per metre
W, H = int(SX * PPM), int(SZ * PPM)

ROOMS = {"corridor": (-8, 8, -1.1, 1.1), "ward": (-8, -0.075, -6.6, -1.25), "room_a": (0.075, 4, -6.6, -1.25),
         "room_b": (4.15, 8, -6.6, -1.25), "nurses": (-4, -0.075, 1.25, 4.6), "bathroom": (0.075, 4, 1.25, 4.6),
         "staff": (-8, -4.15, 1.25, 4.6)}

# Per-room character. Room A is the "untouched" room (dust, sound paint); the shared ward
# and the bathroom have suffered decades of water; the burn ward is scorched.
BASE = {  # deterioration, water, scorch, dust
    "corridor": (0.42, 0.22, 0.0, 0.50),
    "ward": (0.72, 0.50, 0.0, 0.42),
    "room_a": (0.06, 0.06, 0.0, 0.72),
    "room_b": (0.50, 0.26, 0.0, 0.34),
    "nurses": (0.28, 0.16, 0.0, 0.55),
    "bathroom": (0.66, 0.85, 0.0, 0.18),
    "staff": (0.16, 0.12, 0.0, 0.60),
}
# Local events: (channel, x, z, radius, strength). Gaussian, broken up by noise.
BLOBS = [
    # the shared ward's north-west corner, where the roof failed first
    (0, -7.0, -6.0, 2.2, 0.35), (1, -6.4, -6.3, 1.9, 0.55), (1, -2.2, -6.4, 1.2, 0.3),
    # corridor: the collapsed ceiling section by the ward doors and the leak under it
    (0, -5.4, 0.1, 1.6, 0.45), (1, -5.3, 0.25, 1.1, 0.75),
    (1, 2.9, -0.35, 0.7, 0.55), (0, 6.9, 0.6, 1.3, 0.2),
    # room B: the window leaked; the fire at the bed scorched floor, wall and ceiling
    (1, 6.1, -6.4, 1.2, 0.3), (2, 7.15, -4.3, 1.55, 1.0), (2, 7.8, -3.0, 1.0, 0.55),
    # smoke that vented through room B's door blackened the corridor ceiling there
    (2, 5.25, -0.85, 0.85, 0.45), (2, 5.6, 0.2, 1.4, 0.18),
    # bathroom: the tub corner and the window
    (1, 3.3, 3.9, 1.1, 0.3), (0, 2.8, 4.4, 1.3, 0.3),
    # nurses' station: the back corner behind the counter
    (0, -3.6, 4.3, 1.1, 0.25), (1, -3.7, 4.4, 0.9, 0.3),
]

PAINT = {  # room: (upper, dado)
    "corridor": ((0.80, 0.77, 0.64), (0.47, 0.57, 0.47)),
    "ward": ((0.77, 0.78, 0.69), (0.40, 0.51, 0.49)),
    "room_a": ((0.75, 0.80, 0.80), (0.45, 0.56, 0.61)),
    "room_b": ((0.80, 0.79, 0.70), (0.52, 0.57, 0.45)),
    "nurses": ((0.82, 0.76, 0.61), (0.55, 0.46, 0.35)),
    "bathroom": ((0.80, 0.80, 0.75), (0.62, 0.66, 0.62)),
    "staff": ((0.71, 0.67, 0.56), (0.50, 0.43, 0.37)),
}


def grid():
    xs = X0 + (np.arange(W) + 0.5) / PPM
    zs = Z0 + (np.arange(H) + 0.5) / PPM
    return np.meshgrid(xs, zs)


def value_noise(rng, cells, octaves=4):
    out = np.zeros((H, W))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        n = max(2, cells * 2 ** o)
        g = rng.random((max(2, int(n * SZ / SX)), n)).astype(np.float32)
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
        out += amp * (np.asarray(img, dtype=np.float32) / 255.0)
        total += amp
        amp *= 0.5
    return out / total


def blur(a, r):
    """Separable box blur, applied twice (close to a Gaussian)."""
    k = np.ones(2 * r + 1) / (2 * r + 1)
    for _ in range(2):
        a = np.apply_along_axis(lambda v: np.convolve(np.pad(v, r, mode="edge"), k, mode="valid"), 1, a)
        a = np.apply_along_axis(lambda v: np.convolve(np.pad(v, r, mode="edge"), k, mode="valid"), 0, a)
    return a


def room_field(values, xx, zz, default):
    out = np.full(xx.shape, default, dtype=np.float32)
    for name, (x0, x1, z0, z1) in ROOMS.items():
        m = (xx >= x0 - 0.1) & (xx <= x1 + 0.1) & (zz >= z0 - 0.1) & (zz <= z1 + 0.1)
        out[m] = values[name]
    return out


def main():
    rng = np.random.default_rng(1961)
    xx, zz = grid()
    chans = []
    for c in range(4):
        base = room_field({k: v[c] for k, v in BASE.items()}, xx, zz, BASE["corridor"][c])
        # soften the room edges a little so wall feet do not show a hard line
        base = blur(base, 6)
        noise = value_noise(rng, 5)
        field = base * (0.55 + 0.9 * noise) if c != 2 else base
        for (ch, bx, bz, r, s) in BLOBS:
            if ch != c:
                continue
            d2 = (xx - bx) ** 2 + (zz - bz) ** 2
            edge = value_noise(rng, 9, 3)
            field = field + s * np.exp(-d2 / (r * r)) * (0.5 + 1.0 * edge)
        if c == 3:
            # a walked path down the corridor and into the rooms keeps less dust
            path = np.exp(-((zz - 0.05 * np.sin(xx * 0.7)) ** 2) / 0.12) * ((xx > -7.0) & (xx < 7.6))
            field = field * (1.0 - 0.55 * path) * (1.0 - 0.6 * chans[1] / 255.0)
        chans.append(np.clip(field, 0.0, 1.0) * 255.0)
    rgba = np.stack(chans, axis=-1).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "template_decay_map.png"))

    # paint maps at a low resolution (5 px/m) with soft room edges
    sw, sh = int(SX * 5), int(SZ * 5)
    for idx, nm in ((0, "hi"), (1, "lo")):
        img = np.zeros((H, W, 3), dtype=np.float32)
        for c in range(3):
            img[..., c] = room_field({k: v[idx][c] for k, v in PAINT.items()}, xx, zz, PAINT["corridor"][idx][c])
        im = Image.fromarray((img * 255).astype(np.uint8), "RGB").resize((sw, sh), Image.BILINEAR)
        im.save(os.path.join(OUT, "template_paint_%s_map.png" % nm))
    print("wrote decay and paint maps", W, H)


if __name__ == "__main__":
    main()
