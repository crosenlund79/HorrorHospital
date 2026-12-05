"""Draws the Operation 005 signage textures with PIL (Claude-made, template_ fallbacks):
  template_elev_dial.png   enamel floor-indicator dial: -1 0 1 2 3 4 on a semicircle
  template_elev_panel.png  engraved brass button plate (labels beside a column of buttons)
  template_bsm_sign.png    faded stencilled sign for the basement's locked west doors
Angles: the dial's needle points at floor f with angle DIAL_ANGLES[f] (degrees from
vertical, positive = clockwise), kept in src/elevator/elevator.gd as well.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "graphics")
SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FLOORS = [-1, 0, 1, 2, 3, 4]
DIAL_ANGLES = {f: -62.5 + 25.0 * i for i, f in enumerate(FLOORS)}
rng = random.Random(55)


def stains(img, n, alpha, size, color=(70, 52, 30)):
    w, h = img.size
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(n):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        r = rng.uniform(size * 0.3, size)
        d.ellipse((x - r, y - r * rng.uniform(0.5, 1.4), x + r, y + r), fill=color + (int(alpha * rng.uniform(0.3, 1.0)),))
    layer = layer.filter(ImageFilter.GaussianBlur(size * 0.35))
    return Image.alpha_composite(img, layer)


def dial():
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (226, 216, 190, 255))
    d = ImageDraw.Draw(img)
    cx, cy, R = W / 2, H - 40, 440
    d.ellipse((cx - R, cy - R, cx + R, cy + R), outline=(40, 34, 26, 255), width=10)
    font = ImageFont.truetype(SERIF, 92)
    for f, a in DIAL_ANGLES.items():
        t = math.radians(a)
        x0, y0 = cx + math.sin(t) * (R - 20), cy - math.cos(t) * (R - 20)
        x1, y1 = cx + math.sin(t) * (R - 70), cy - math.cos(t) * (R - 70)
        d.line((x0, y0, x1, y1), fill=(40, 34, 26, 255), width=9)
        lx, ly = cx + math.sin(t) * (R - 150), cy - math.cos(t) * (R - 150)
        label = str(f)
        bb = d.textbbox((0, 0), label, font=font)
        d.text((lx - (bb[2] - bb[0]) / 2, ly - (bb[3] - bb[1]) / 2 - bb[1]), label, font=font, fill=(36, 30, 24, 255))
    for i in range(41):
        t = math.radians(-70 + 140 * i / 40)
        d.line((cx + math.sin(t) * (R - 20), cy - math.cos(t) * (R - 20), cx + math.sin(t) * (R - 40),
                cy - math.cos(t) * (R - 40)), fill=(60, 52, 40, 255), width=3)
    d.ellipse((cx - 34, cy - 34, cx + 34, cy + 34), fill=(30, 26, 22, 255))
    img = stains(img, 70, 90, 60)
    img = stains(img, 25, 140, 18, (40, 30, 20))
    img.convert("RGB").save(os.path.join(OUT, "template_elev_dial.png"))


def panel():
    W, H = 256, 1024
    img = Image.new("RGBA", (W, H), (168, 132, 72, 255))
    d = ImageDraw.Draw(img)
    for _ in range(4000):
        y = rng.uniform(0, H)
        d.line((0, y, W, y + rng.uniform(-3, 3)), fill=(190, 156, 96, rng.randint(8, 30)))
    font = ImageFont.truetype(SANS, 64)
    small = ImageFont.truetype(SANS, 30)
    # labels left of the button column; buttons (meshes) sit at u = 0.68
    rows = ["4", "3", "2", "1", "0", "-1"]
    for i, lab in enumerate(rows):
        v = 0.12 + i * 0.105
        bb = d.textbbox((0, 0), lab, font=font)
        d.text((W * 0.36 - (bb[2] - bb[0]) / 2, v * H - (bb[3] - bb[1]) / 2 - bb[1]), lab, font=font, fill=(38, 28, 16, 255))
    for lab, v in (("ALARM", 0.80), ("STOP", 0.90)):
        bb = d.textbbox((0, 0), lab, font=small)
        d.text((W * 0.36 - (bb[2] - bb[0]) / 2, v * H - (bb[3] - bb[1]) / 2 - bb[1]), lab, font=small, fill=(38, 28, 16, 255))
    d.rectangle((6, 6, W - 7, H - 7), outline=(90, 66, 30, 255), width=6)
    img = stains(img, 120, 150, 30, (52, 40, 22))
    img = stains(img, 30, 120, 10, (40, 60, 40))
    img.convert("RGB").save(os.path.join(OUT, "template_elev_panel.png"))


def sign():
    W, H = 1024, 256
    img = Image.new("RGBA", (W, H), (150, 148, 140, 255))
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype(SANS, 150)
    txt = "MORTUARY"
    bb = d.textbbox((0, 0), txt, font=font)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).text(((W - (bb[2] - bb[0])) / 2, (H - (bb[3] - bb[1])) / 2 - bb[1]), txt, font=font, fill=(32, 30, 28, 200))
    # flaking paint: knock holes out of the stencil
    hole = Image.new("L", img.size, 255)
    hd = ImageDraw.Draw(hole)
    for _ in range(900):
        x, y, r = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(1, 7)
        hd.ellipse((x - r, y - r, x + r, y + r), fill=0)
    layer.putalpha(Image.composite(layer.getchannel("A"), Image.new("L", img.size, 0), hole))
    img = Image.alpha_composite(img, layer)
    img = stains(img, 60, 160, 50, (70, 58, 40))
    img.convert("RGB").save(os.path.join(OUT, "template_bsm_sign.png"))


dial()
panel()
sign()
print("textures written", DIAL_ANGLES)
