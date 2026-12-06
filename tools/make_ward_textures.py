"""Builds the ward's template_ textures from CC0 Poly Haven sources.

Usage: python3 tools/make_ward_textures.py <polyhaven_texture_dir> [set,set,...]

<polyhaven_texture_dir>/<asset>/{Diffuse,nor_gl,arm}.jpg are the 2k JPG maps
downloaded from https://polyhaven.com (CC0). Output goes to assets/graphics/.
The decay shader (src/environment/decay.gdshader) combines these layers:
paint detail + paint mask (peeling), plaster under the paint, base surfaces
(terrazzo, tiles), dirt, moss and a tileable noise atlas for damp patches.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "graphics")


def load(asset, m, size=None, mode="RGB"):
    im = Image.open(os.path.join(SRC, asset, m + ".jpg")).convert(mode)
    if size:
        im = im.resize((size, size), Image.LANCZOS)
    return im


def save(im, name, q=90, data=False):
    """data=True: channels carry independent data, so no chroma subsampling."""
    p = os.path.join(OUT, "template_%s.jpg" % name)
    im.save(p, quality=95 if data else q, optimize=True, subsampling=0 if data else 2)
    print("wrote", os.path.basename(p))


def copy_set(asset, name, size=2048, rotate=False, maps=("Diffuse", "nor_gl", "arm")):
    keys = {"Diffuse": "albedo", "nor_gl": "normal", "arm": "orm"}
    for m in maps:
        im = load(asset, m, size)
        if rotate:
            im = im.transpose(Image.ROTATE_90)
            if m == "nor_gl":
                # Rotating a tangent-space normal map by 90 degrees CCW: (x, y) -> (-y, x).
                a = np.asarray(im).astype(np.float32)
                r, g = a[..., 0].copy(), a[..., 1].copy()
                a[..., 0] = 255.0 - g
                a[..., 1] = r
                im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
        save(im, "%s_%s" % (name, keys[m]))


def peel():
    """Peeling paint: grey paint detail (tinted in the shader) + paint mask (1 = paint)."""
    a = np.asarray(load("peeling_painted_wall", "Diffuse")).astype(np.float32) / 255.0
    rg = a[..., 0] - a[..., 1]
    mask = np.clip((rg - 0.085) / (0.135 - 0.085), 0.0, 1.0)
    mask = mask * mask * (3.0 - 2.0 * mask)
    lum = a @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    paint_mean = float((lum * mask).sum() / max(mask.sum(), 1.0))
    detail = np.clip(lum / paint_mean * 0.5, 0.0, 1.0)  # 0.5 == average paint brightness
    # B: "flake height" = multi-scale blur of the paint mask (tile-safe): low near bare
    # patches and dense cracks, so the shader widens peeling organically along the crack
    # network as its peel level rises (paint survives where B > level).
    from scipy.ndimage import gaussian_filter
    height = 0.6 * gaussian_filter(mask, 8, mode="wrap") + 0.4 * gaussian_filter(mask, 28, mode="wrap")
    lo, hi = np.percentile(height, 1), height.max()
    height = np.clip((height - lo) / (hi - lo), 0.0, 1.0) ** 4
    rgb = np.stack([detail, mask, height], -1)  # R: paint detail, G: paint mask, B: flake height
    save(Image.fromarray((rgb * 255).astype(np.uint8)), "peel_detail_mask", data=True)
    save(load("peeling_painted_wall", "nor_gl"), "peel_normal")
    save(load("peeling_painted_wall", "arm"), "peel_orm")


def noise_atlas(size=1024, seed=7):
    """Tileable value-noise fBm in R/G/B at three scales (damp, stains, variation)."""
    rng = np.random.default_rng(seed)

    def fbm(base, octaves):
        acc = np.zeros((size, size), np.float32)
        amp, tot = 1.0, 0.0
        for o in range(octaves):
            n = base * (2 ** o)
            g = rng.random((n, n)).astype(np.float32)
            # wrap-safe: tile then crop the centre so edges match
            t = np.tile(g, (3, 3))
            im = Image.fromarray((t * 255).astype(np.uint8)).resize((size * 3, size * 3), Image.BICUBIC)
            acc += np.asarray(im, np.float32)[size:2 * size, size:2 * size] / 255.0 * amp
            tot += amp
            amp *= 0.5
        acc /= tot
        lo, hi = np.percentile(acc, 1), np.percentile(acc, 99)
        return np.clip((acc - lo) / (hi - lo), 0, 1)

    rgb = np.stack([fbm(4, 5), fbm(8, 5), fbm(3, 6)], -1)
    save(Image.fromarray((rgb * 255).astype(np.uint8)), "decay_noise", data=True)


def moss():
    """Moss albedo + mask from a mossy plaster scan (mask = green excess)."""
    a = np.asarray(load("white_plaster_rough_02", "Diffuse", 1024)).astype(np.float32) / 255.0
    green = a[..., 1] - 0.5 * (a[..., 0] + a[..., 2])
    m = np.clip((green - 0.045) / 0.07, 0, 1)
    img = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    alb = (a * 255).astype(np.uint8)
    save(Image.fromarray(alb), "moss_albedo")
    save(img.convert("RGB"), "moss_mask")


def ticking(size=1024, seed=3):
    """Old mattress ticking: woven blue-grey stripes, yellowed, with water/body stains."""
    rng = np.random.default_rng(seed)
    x = np.arange(size, dtype=np.float32)
    # 1 texture == 0.4 m; stripe pattern of narrow/wide bands
    period = size / 8.0
    ph = (x % period) / period
    stripe = ((ph < 0.10) | ((ph > 0.18) & (ph < 0.22)) | ((ph > 0.5) & (ph < 0.53))).astype(np.float32)
    weave = rng.normal(0, 1, (size, size)).astype(np.float32)
    weave = np.asarray(Image.fromarray(((weave * 0.15 + 0.5).clip(0, 1) * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(0.6)), np.float32) / 255.0 - 0.5
    base = np.array([0.74, 0.71, 0.62], np.float32)
    blue = np.array([0.30, 0.36, 0.44], np.float32)
    col = base[None, None, :] * (1 - stripe[None, :, None]) + blue[None, None, :] * stripe[None, :, None]
    col = col * (1.0 + weave[..., None] * 0.25)
    noise = np.asarray(Image.open(os.path.join(OUT, "template_decay_noise.jpg")).convert("RGB").resize((size, size)),
                       np.float32) / 255.0
    stain = np.clip((noise[..., 2] - 0.62) / 0.2, 0, 1)
    ring = np.clip(1.0 - abs(noise[..., 2] - 0.64) / 0.02, 0, 1)
    tint = np.array([0.62, 0.50, 0.30], np.float32)
    col = col * (1 - 0.18 * stain[..., None]) * (1 - (1 - tint) * 0.35 * stain[..., None])
    col = col * (1 - 0.30 * ring[..., None] * (1 - tint))
    save(Image.fromarray((col.clip(0, 1) * 255).astype(np.uint8)), "ticking_albedo")


# Operation 007: the bathroom tiles, mosaic floor, ceiling plaster and painted iron are
# prominent close up, so they are now built from the 2k sources too.
SETS = {
    "plaster": ("painted_plaster_wall", 2048, False),
    "terrazzo": ("terrazzo_tiles", 2048, False),
    "ward_tiles": ("grey_tiles", 2048, False),
    "mosaic": ("square_tiles_03", 2048, False),
    "wall_tiles": ("long_white_tiles", 2048, True),
    "debris": ("concrete_debris", 1024, False),
    "ceiling_plaster": ("grey_plaster", 2048, False),
    "rusty_paint": ("rusty_metal_02", 2048, False),
}

os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[2].split(",") if len(sys.argv) > 2 else None  # e.g. "mosaic,wall_tiles"
if ONLY is None:
    peel()
    noise_atlas()
    moss()
    ticking()
for name, (asset, size, rot) in SETS.items():
    if ONLY is None or name in ONLY:
        copy_set(asset, name, size, rotate=rot)
