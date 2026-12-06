#!/usr/bin/env python3
"""Operation 007: the ward's period signage in one atlas (vitreous-enamel door plates,
a "SILENCE" plate, a painted visiting-hours notice, a stopped clock face, a calendar).

    python3 tools/gen_signs.py

Writes assets/graphics/template_signs_albedo.png (1024 x 1024). SLOTS gives each item's
pixel rectangle; tools/blender/build_op007.py maps its sign quads onto the same rectangles.
Aged by chips (rust showing through the enamel), grime and water stains. Fixed seed.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "graphics")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SIZE = 1024

CREAM = (226, 220, 198)
GREEN = (34, 66, 52)
NAVY = (30, 40, 62)
RED = (150, 32, 26)
WHITE = (232, 230, 222)

# name: (x, y, w, h, background, ink, text, font)
SLOTS = {
    "ward3": (0, 0, 512, 128, CREAM, GREEN, "WARD 3", FONT),
    "room31": (512, 0, 512, 128, CREAM, GREEN, "SIDE WARD 31", FONT),
    "bathroom": (0, 128, 512, 128, CREAM, GREEN, "BATHROOM", FONT),
    "nurses": (512, 128, 512, 128, CREAM, GREEN, "SISTER'S STATION", FONT),
    "staff": (0, 256, 512, 128, NAVY, WHITE, "STAFF ONLY", FONT),
    "silence": (512, 256, 512, 128, NAVY, WHITE, "SILENCE", SERIF),
    "nosmoking": (0, 384, 512, 128, WHITE, RED, "NO SMOKING", FONT),
    "linen": (512, 384, 512, 128, CREAM, GREEN, "LINEN", FONT),
    "fireexit": (0, 512, 512, 128, WHITE, RED, "FIRE EXIT", FONT),
    "sluice": (512, 512, 512, 128, CREAM, GREEN, "SLUICE", FONT),
    "clock": (0, 768, 256, 256, None, None, None, None),
    "calendar": (256, 768, 256, 256, None, None, None, None),
    "visiting": (512, 640, 512, 384, None, None, None, None),
}


def noise(rng, w, h, cells):
    g = rng.random((max(2, h * cells // w), cells)).astype(np.float32)
    return np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255.0


def age(img, rng, chips=True, stain=0.5):
    """Grime gradient, water staining and enamel chips (rust showing through)."""
    a = np.asarray(img, np.float32) / 255.0
    h, w = a.shape[:2]
    n = noise(rng, w, h, 8) * 0.6 + noise(rng, w, h, 32) * 0.4
    grime = 0.82 + 0.18 * n
    grime *= 1.0 - 0.18 * np.linspace(0, 1, h)[:, None] ** 2           # dirt collects low
    a *= grime[..., None]
    st = np.clip((noise(rng, w, h, 5) - 0.6) / 0.25, 0, 1) * stain
    a = a * (1 - st[..., None] * 0.25) + st[..., None] * np.array([0.42, 0.34, 0.22]) * 0.25
    if chips:
        m = np.zeros((h, w), np.float32)
        yy, xx = np.mgrid[0:h, 0:w]
        for _ in range(int(rng.integers(5, 11))):
            # chips gather at the edges and round the fixing holes
            if rng.random() < 0.7:
                cx = rng.choice([rng.uniform(0, 0.08), rng.uniform(0.92, 1.0)]) * w
                cy = rng.uniform(0, 1) * h
            else:
                cx, cy = rng.uniform(0, 1) * w, rng.choice([0.0, 1.0]) * h
            r = rng.uniform(3, 11)
            d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) + noise(rng, w, h, 40) * 5
            m = np.maximum(m, (d < r).astype(np.float32))
        rust = np.array([0.24, 0.13, 0.07]) * (0.7 + 0.6 * noise(rng, w, h, 60))[..., None]
        a = a * (1 - m[..., None]) + rust * m[..., None]
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def plate(rng, w, h, bg, ink, text, font):
    im = Image.new("RGB", (w, h), bg)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((5, 5, w - 6, h - 6), radius=14, outline=ink, width=4)
    size = 64
    f = ImageFont.truetype(font, size)
    while d.textlength(text, font=f) > w - 90 and size > 20:
        size -= 2
        f = ImageFont.truetype(font, size)
    tw = d.textlength(text, font=f)
    d.text(((w - tw) / 2, h / 2 - size * 0.62), text, fill=ink, font=f)
    for x in (22, w - 22):    # fixing screws
        d.ellipse((x - 6, h / 2 - 6, x + 6, h / 2 + 6), fill=(70, 66, 58))
    return age(im.filter(ImageFilter.GaussianBlur(0.6)), rng)


def clock(rng, s):
    im = Image.new("RGB", (s, s), (40, 36, 30))
    d = ImageDraw.Draw(im)
    c = s / 2
    d.ellipse((6, 6, s - 6, s - 6), fill=(222, 214, 190), outline=(30, 28, 24), width=5)
    f = ImageFont.truetype(SERIF, 22)
    for i in range(1, 13):
        a = math.radians(i * 30 - 90)
        r = s * 0.37
        t = str(i)
        tw = d.textlength(t, font=f)
        d.text((c + r * math.cos(a) - tw / 2, c + r * math.sin(a) - 13), t, fill=(25, 24, 22), font=f)
    for i in range(60):
        a = math.radians(i * 6)
        r0 = s * (0.44 if i % 5 else 0.42)
        d.line((c + r0 * math.cos(a), c + r0 * math.sin(a), c + s * 0.46 * math.cos(a), c + s * 0.46 * math.sin(a)),
               fill=(30, 28, 24), width=2)
    # stopped at 3:17
    for ang, ln, wd in ((3 * 30 + 17 * 0.5 - 90, 0.24, 6), (17 * 6 - 90, 0.36, 4)):
        a = math.radians(ang)
        d.line((c, c, c + s * ln * math.cos(a), c + s * ln * math.sin(a)), fill=(20, 19, 17), width=wd)
    d.ellipse((c - 6, c - 6, c + 6, c + 6), fill=(20, 19, 17))
    return age(im, rng, chips=False, stain=0.8)


def calendar(rng, s):
    im = Image.new("RGB", (s, s), (214, 206, 182))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, s, 70), fill=(120, 40, 34))
    f = ImageFont.truetype(FONT, 25)
    d.text((16, 20), "OCTOBER 1961", fill=(236, 228, 206), font=f)
    fs = ImageFont.truetype(FONT, 15)
    for i, day in enumerate("MTWTFSS"):
        d.text((14 + i * 34, 80), day, fill=(60, 50, 40), font=fs)
    n = 1
    for row in range(5):
        for col in range(7):
            if row == 0 and col < 6:
                continue
            if n > 31:
                break
            d.text((14 + col * 34, 104 + row * 28), str(n), fill=(40, 36, 30), font=fs)
            if n < 19 and rng.random() < 0.9:   # days crossed off, then they stop
                x, y = 14 + col * 34, 104 + row * 28
                d.line((x - 2, y + 2, x + 20, y + 16), fill=(30, 34, 80), width=2)
            n += 1
    return age(im, rng, chips=False, stain=0.9)


def visiting(rng, w, h):
    im = Image.new("RGB", (w, h), (206, 200, 176))
    d = ImageDraw.Draw(im)
    d.rectangle((10, 10, w - 10, h - 10), outline=(40, 52, 44), width=5)
    lines = [("VISITING HOURS", 40, SERIF), ("", 14, FONT), ("Weekdays  2 - 3 p.m.   6.30 - 7.30 p.m.", 22, FONT),
             ("Sundays  2 - 4 p.m.", 22, FONT), ("", 14, FONT), ("Not more than two visitors to a bed.", 20, FONT),
             ("Children under 14 are not admitted.", 20, FONT), ("", 14, FONT), ("By Order  -  Hospital Management Committee", 16, FONT)]
    y = 34
    for t, sz, fnt in lines:
        f = ImageFont.truetype(fnt, sz)
        tw = d.textlength(t, font=f)
        d.text(((w - tw) / 2, y), t, fill=(34, 40, 36), font=f)
        y += sz + 12
    return age(im, rng, chips=False, stain=1.0)


def main():
    rng = np.random.default_rng(1957)
    atlas = Image.new("RGB", (SIZE, SIZE), (90, 86, 78))
    for name, (x, y, w, h, bg, ink, text, font) in SLOTS.items():
        if name == "clock":
            im = clock(rng, w)
        elif name == "calendar":
            im = calendar(rng, w)
        elif name == "visiting":
            im = visiting(rng, w, h)
        else:
            im = plate(rng, w, h, bg, ink, text, font)
        atlas.paste(im, (x, y))
    atlas.save(os.path.join(OUT, "template_signs_albedo.png"))
    print("wrote template_signs_albedo.png")


if __name__ == "__main__":
    main()


def record_sheet():
    """A typed case-notes sheet for the scattered patient records (template_record_albedo.png)."""
    rng = np.random.default_rng(31)
    w, h = 512, 724
    im = Image.new("RGB", (w, h), (214, 207, 184))
    d = ImageDraw.Draw(im)
    hf = ImageFont.truetype(FONT, 22)
    d.text((28, 22), "CASE NOTES", fill=(40, 40, 44), font=hf)
    sf = ImageFont.truetype(FONT, 13)
    d.text((300, 28), "Ward 3   No. ......", fill=(50, 50, 54), font=sf)
    d.line((24, 56, w - 24, 56), fill=(70, 60, 60), width=2)
    for i, lab in enumerate(["Name", "Age", "Admitted", "Diagnosis"]):
        d.text((28, 66 + i * 24), lab + ":", fill=(60, 56, 56), font=sf)
        d.line((120, 80 + i * 24, w - 30, 80 + i * 24), fill=(120, 110, 110), width=1)
    mono = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 12)
    y = 180
    while y < h - 40:
        d.line((24, y + 14, w - 24, y + 14), fill=(170, 160, 160), width=1)
        if rng.random() < 0.8:
            n = int(rng.integers(18, 60))
            words = "".join(rng.choice(list("abcdefghiklmnoprstuw   ")) for _ in range(n))
            d.text((34, y), words, fill=(46, 44, 60), font=mono)
        y += 18
    im = age(im, rng, chips=False, stain=1.0)
    im.save(os.path.join(OUT, "template_record_albedo.png"))
    print("wrote template_record_albedo.png")


if __name__ == "__main__" and True:
    record_sheet()
