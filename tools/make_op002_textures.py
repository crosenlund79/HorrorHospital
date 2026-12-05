"""Textures for Operation 002 (Claude-made, template_ prefix; CC0 inputs only).

Usage: python3 tools/make_op002_textures.py <dir with Fabric031_1K-JPG_*.jpg (ambientCG, CC0)>
Writes assets/graphics/:
  template_blanket_weave_albedo.jpg / _normal.jpg / _rough.jpg   tiling wool weave (from Fabric031)
  template_blanket_stains.jpg      non-tiling stain map over the whole blanket (R = water
                                   stain, G = soot, B = tide lines)
  template_burn_sign_albedo.jpg    aged enamel "BURN WARD" plate (chips, rust, grime)
  template_burn_sign_rough.jpg
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "graphics")
RNG = np.random.default_rng(2002)


def value_noise(h, w, cell, seed):
    r = np.random.default_rng(seed)
    gh, gw = h // cell + 2, w // cell + 2
    g = r.random((gh, gw))
    y = np.linspace(0, gh - 2, h, endpoint=False)
    x = np.linspace(0, gw - 2, w, endpoint=False)
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = (y - y0)[:, None], (x - x0)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]
    b = g[y0][:, x0 + 1]
    c = g[y0 + 1][:, x0]
    d = g[y0 + 1][:, x0 + 1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def fbm(h, w, cell, seed, octaves=5):
    out = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += amp * value_noise(h, w, max(2, cell >> o), seed + o)
        tot += amp
        amp *= 0.5
    return out / tot


def save(arr, name, q=92):
    Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name), quality=q)
    print("wrote", name)


def blanket(src):
    col = np.asarray(Image.open(os.path.join(src, "Fabric031_1K-JPG_Color.jpg")).convert("RGB")) / 255.0
    lum = col.mean(axis=2, keepdims=True)
    # an old fibreglass/wool fire blanket: greyish oatmeal
    base = np.array([0.62, 0.58, 0.5])
    albedo = np.clip(base * (0.55 + 0.9 * (lum - lum.mean())) + 0.02, 0, 1)
    save(albedo, "template_blanket_weave_albedo.jpg")
    nrm = Image.open(os.path.join(src, "Fabric031_1K-JPG_NormalGL.jpg")).convert("RGB")
    nrm.save(os.path.join(OUT, "template_blanket_weave_normal.jpg"), quality=92)
    rough = Image.open(os.path.join(src, "Fabric031_1K-JPG_Roughness.jpg")).convert("L")
    rough.save(os.path.join(OUT, "template_blanket_weave_rough.jpg"), quality=92)
    print("wrote weave normal/rough")
    h, w = 1024, 1280
    n1 = fbm(h, w, 256, 11)
    n2 = fbm(h, w, 128, 23)
    water = np.clip((n1 - 0.52) * 4.0, 0, 1) ** 1.5
    tide = np.clip(1.0 - np.abs(n1 - 0.52) * 60.0, 0, 1) * 0.8
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - xx) / w, np.minimum(yy, h - yy) / h)
    soot = np.clip((0.22 - edge) * 5.0, 0, 1) * np.clip(n2 * 1.6 - 0.35, 0, 1)
    soot = np.maximum(soot, np.clip((n2 - 0.66) * 5.0, 0, 1) * 0.7)
    save(np.stack([water, soot, tide], -1), "template_blanket_stains.jpg")


def sign():
    W, H = 1536, 384
    cream = np.array([0.86, 0.83, 0.72])
    img = Image.new("RGB", (W, H), tuple(int(c * 255) for c in cream))
    d = ImageDraw.Draw(img)
    navy = (22, 30, 52)
    m = 22
    d.rounded_rectangle((m, m, W - m, H - m), radius=34, outline=navy, width=14)
    font = ImageFont.truetype("/usr/share/fonts/truetype/freefont/FreeSansBold.ttf", 210)
    text = "BURN WARD"
    tw = d.textlength(text, font=font)
    # slightly condensed lettering, as on enamel ward signs
    layer = Image.new("L", (int(tw) + 40, 260), 0)
    ImageDraw.Draw(layer).text((20, 10), text, font=font, fill=255)
    layer = layer.resize((int(layer.width * 0.86), layer.height), Image.LANCZOS)
    img.paste(navy, ((W - layer.width) // 2, (H - layer.height) // 2 + 4), layer)
    # screw holes
    for x in (64, W - 64):
        d.ellipse((x - 14, H // 2 - 14, x + 14, H // 2 + 14), fill=(40, 36, 30))
    a = np.asarray(img).astype(float) / 255.0
    rough = np.full((H, W), 0.28)
    yy, xx = np.mgrid[0:H, 0:W]
    n = fbm(H, W, 64, 5)
    n_f = fbm(H, W, 16, 9, 3)
    edge = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy))
    # enamel chipped off at the edges, round the screws and in scattered spots: black iron, rusting
    chip = (edge < 4 + 30 * n ** 3) | (n_f > 0.8) & (n > 0.55)
    for x in (64, W - 64):
        r = np.hypot(xx - x, yy - H // 2)
        chip |= r < 15 + 9 * n
    chip_soft = np.asarray(Image.fromarray((chip * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))) / 255.0
    rust = np.stack([0.36 + 0.12 * n, 0.2 + 0.05 * n, 0.1 + 0.02 * n], -1)
    iron = np.full_like(a, 0.07)
    halo = np.asarray(Image.fromarray((chip * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9))) / 255.0
    inner = np.clip(n_f * 1.4 - 0.2, 0, 1)
    chipped = iron * (1 - inner[..., None]) + rust * inner[..., None]
    a = a * (1 - chip_soft[..., None]) + chipped * chip_soft[..., None]
    a = a * (1 - 0.35 * np.clip(halo - chip_soft, 0, 1)[..., None] * np.array([0.6, 0.9, 1.2]))
    # grime: darker towards the bottom, rust streaks below the screws, overall dulling
    grime = 0.12 + 0.25 * (yy / H) ** 2 * fbm(H, W, 128, 3)
    for x in (64, W - 64):
        streak = np.exp(-((xx - x) / 10.0) ** 2) * (yy > H // 2) * (0.5 + 0.5 * n)
        a = a * (1 - 0.5 * streak[..., None] * np.array([0.3, 0.55, 0.8]))
    a = a * (1 - grime[..., None] * np.array([0.8, 0.85, 0.95]))
    rough = rough + 0.5 * chip_soft + 0.3 * grime
    save(a, "template_burn_sign_albedo.jpg")
    save(np.clip(rough, 0, 1), "template_burn_sign_rough.jpg")


if __name__ == "__main__":
    blanket(sys.argv[1])
    sign()
