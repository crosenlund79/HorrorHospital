"""Typewritten manuscript page textures for the cabin (Operation 003).

  assets/graphics/template_manuscript.png   the page in the typewriter: one typed line
  assets/graphics/template_paper.png        blank aged paper (the stack of finished pages)

The page is 8.5 x 11 in at 120 px/in. The line is typed in Courier 10 Pitch (Bitstream,
freely redistributable; only rendered into the image) with uneven ink: every character
is struck with its own pressure, slight vertical jitter and a ribbon that runs dry.
Run from the project root: python3 tools/cabin/make_manuscript.py
"""
import random

import numpy as np

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1020, 1320          # 8.5 x 11 in at 120 px/in
PX_PER_IN = 120
FONT = "/usr/share/fonts/X11/Type1/c0419bt_.pfb"
LINE = "He turned around, and standing behind him was..."
# top margin of the first line (in): the line sits just above the platen in the model
LINE_Y_IN = 0.62   # just above the paper bail, where the last typed line shows
LEFT_IN = 0.8
rng = random.Random(1950)


def paper():
    img = Image.new("RGB", (W, H), (226, 219, 198))
    px = img.load()
    # fibres and uneven ageing
    noise = Image.effect_noise((W, H), 18).filter(ImageFilter.GaussianBlur(0.6))
    blot = Image.effect_noise((W // 16, H // 16), 40).resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(18))
    n = noise.load()
    b = blot.load()
    for y in range(H):
        for x in range(W):
            d = (n[x, y] - 128) * 0.08 + (b[x, y] - 128) * 0.10
            # slightly darker, yellower towards the edges
            e = min(x, y, W - 1 - x, H - 1 - y)
            edge = max(0.0, 1.0 - e / 60.0) * 14.0
            r, g, bl = px[x, y]
            px[x, y] = (int(r + d - edge * 0.6), int(g + d - edge * 0.8), int(bl + d - edge * 1.3))
    return img


def typed(img):
    # a large "Pica"-like face, 8 characters per inch (bigger than usual, to be readable)
    font = ImageFont.truetype(FONT, 26)
    pitch = PX_PER_IN / 8.0
    ink = Image.new("L", (W, H), 0)
    x0 = LEFT_IN * PX_PER_IN
    y0 = LINE_Y_IN * PX_PER_IN
    dry = 1.0
    for i, ch in enumerate(LINE):
        if ch == " ":
            continue
        layer = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(layer)
        dx = rng.uniform(-0.6, 0.6)
        dy = rng.uniform(-0.9, 0.9) + (0.8 if ch in "aeo" and rng.random() < 0.2 else 0)
        d.text((x0 + i * pitch + dx, y0 + dy), ch, font=font, fill=255)
        dry = max(0.55, dry - rng.uniform(0.0, 0.012))
        strength = rng.uniform(0.7, 1.0) * dry
        layer = layer.filter(ImageFilter.GaussianBlur(0.45)).point(lambda v, s=strength: int(v * s))
        ink = Image.fromarray(np.maximum(np.array(ink), np.array(layer)))
    # ribbon texture: ink is grainy
    grain = Image.effect_noise((W, H), 70).point(lambda v: 160 + v // 3)
    ink = Image.fromarray((np.array(ink).astype(float) * np.array(grain) / 255.0).astype("uint8"))
    black = Image.new("RGB", (W, H), (28, 26, 30))
    return Image.composite(black, img, ink)


if __name__ == "__main__":
    base = paper()
    base.save("assets/graphics/template_paper.png")
    typed(base.copy()).save("assets/graphics/template_manuscript.png")
    print("wrote manuscript textures")
