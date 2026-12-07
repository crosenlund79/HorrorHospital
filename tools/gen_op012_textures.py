#!/usr/bin/env python3
"""Operation 012: textures for the children's ward (fixed seeds, no external assets).

    python3 tools/gen_op012_textures.py

Writes into assets/graphics/:
  template_cw_drawings.png  1024 x 1024 atlas of twelve crayon drawings on yellowed paper
                            (4 x 3 slots of 256 x 341; DRAW_SLOTS in build_op012.py)
  template_cw_frieze.png    2048 x 256 nursery frieze (faded animals) for the wall band
  template_cw_signs.png     1024 x 512 enamel door plates (8 slots of 512 x 128)
  template_cw_blocks.png    512 x 512 letter-block faces (4 x 4)
  template_cw_chalk.png     1024 x 512 a blackboard with a child's chalk writing
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

import gen_signs

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "graphics")
FONT = gen_signs.FONT
HAND = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

CRAYON = {
    "red": (178, 46, 40), "blue": (44, 74, 150), "yellow": (222, 178, 46), "green": (64, 128, 60),
    "brown": (110, 70, 40), "black": (34, 30, 30), "orange": (210, 112, 40), "pink": (206, 120, 140),
    "grey": (110, 108, 104), "purple": (100, 60, 120),
}


class Crayon:
    """Waxy crayon strokes on a paper image: strokes are drawn into a mask, then broken up
    by the paper's tooth (the wax skips the hollows)."""

    def __init__(self, w, h, rng):
        self.w, self.h, self.rng = w, h, rng
        self.layers = []      # (mask image, colour)
        tooth = gen_signs.noise(rng, w, h, w // 2) * 0.6 + gen_signs.noise(rng, w, h, w // 5) * 0.4
        self.tooth = tooth

    def new(self, colour):
        m = Image.new("L", (self.w, self.h), 0)
        self.layers.append((m, CRAYON[colour]))
        return ImageDraw.Draw(m)

    def jline(self, d, pts, width=4, wobble=1.6, passes=2):
        for _ in range(passes):
            q = [(x + self.rng.normal(0, wobble), y + self.rng.normal(0, wobble)) for (x, y) in pts]
            d.line(q, fill=255, width=width, joint="curve")

    def circle(self, d, cx, cy, r, width=4, n=28, passes=2, ry=None):
        ry = ry if ry is not None else r
        pts = [(cx + r * math.cos(2 * math.pi * i / n) * (1 + self.rng.normal(0, 0.04)),
                cy + ry * math.sin(2 * math.pi * i / n) * (1 + self.rng.normal(0, 0.04))) for i in range(n + 2)]
        self.jline(d, pts, width, 1.0, passes)

    def scribble(self, d, box, density=1.0, width=5, angle=0.3):
        x0, y0, x1, y1 = box
        n = int(max(4, (y1 - y0) / 5 * density))
        for i in range(n):
            y = y0 + (y1 - y0) * i / n
            d.line((x0 + self.rng.normal(0, 3), y + self.rng.normal(0, 2), x1 + self.rng.normal(0, 3),
                    y + (x1 - x0) * angle * 0.1 + self.rng.normal(0, 2)), fill=255, width=width)

    def text(self, d, x, y, s, size=26):
        f = ImageFont.truetype(HAND, size)
        for ch in s:
            g = Image.new("L", (size * 2, size * 2), 0)
            ImageDraw.Draw(g).text((size * 0.4, size * 0.2), ch, fill=255, font=f)
            g = g.rotate(self.rng.normal(0, 9), resample=Image.BICUBIC)
            sc = 1.0 + self.rng.normal(0, 0.1)
            g = g.resize((int(g.width * sc), int(g.height * sc)))
            # thicken for a crayon line
            g = g.filter(ImageFilter.MaxFilter(3))
            d._image.paste(255, (int(x), int(y + self.rng.normal(0, 2))), g)
            x += f.getlength(ch) * sc * 1.05 + 2

    def compose(self, paper):
        a = np.asarray(paper, np.float32) / 255.0
        for m, c in self.layers:
            mm = np.asarray(m.filter(ImageFilter.GaussianBlur(0.7)), np.float32) / 255.0
            wax = mm * np.clip((self.tooth - 0.18) / 0.4, 0, 1) * 0.92
            col = np.array(c, np.float32) / 255.0
            a = a * (1 - wax[..., None]) + col * wax[..., None]
        return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def paper(rng, w, h, tone=(222, 212, 182)):
    im = Image.new("RGB", (w, h), tone)
    a = np.asarray(im, np.float32) / 255.0
    n = gen_signs.noise(rng, w, h, 6) * 0.5 + gen_signs.noise(rng, w, h, 40) * 0.5
    a *= (0.9 + 0.1 * n)[..., None]
    # yellowed edges and a fold
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum.reduce([xx, w - 1 - xx, yy, h - 1 - yy]).astype(np.float32)
    a *= (1.0 - 0.22 * np.exp(-edge / 14.0))[..., None]
    a[:, :, 2] *= (1.0 - 0.12 * np.exp(-edge / 30.0))
    fold = h // 2 + int(rng.integers(-20, 20))
    a[fold - 1:fold + 1] *= 0.86
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def stains(img, rng, amount=0.7):
    a = np.asarray(img, np.float32) / 255.0
    h, w = a.shape[:2]
    st = np.clip((gen_signs.noise(rng, w, h, 4) - 0.58) / 0.25, 0, 1) * amount
    a = a * (1 - st[..., None] * 0.3) + st[..., None] * np.array([0.5, 0.38, 0.2]) * 0.3
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def stick_figure(cr, d, x, y, s=1.0, arms=0.0, skirt=False, hair=None):
    """y = feet."""
    head = y - 120 * s
    cr.circle(d, x, head, 14 * s, 4)
    cr.jline(d, [(x, head + 14 * s), (x, y - 40 * s)], 4)
    if skirt:
        cr.jline(d, [(x, y - 80 * s), (x - 22 * s, y - 38 * s), (x + 22 * s, y - 38 * s), (x, y - 80 * s)], 4)
    cr.jline(d, [(x, y - 40 * s), (x - 14 * s, y)], 4)
    cr.jline(d, [(x, y - 40 * s), (x + 14 * s, y)], 4)
    cr.jline(d, [(x - 30 * s, y - 85 * s - arms * 20 * s), (x, y - 92 * s), (x + 30 * s, y - 85 * s - arms * 20 * s)], 4)
    return head


def drawing(i, rng, w, h):
    pap = paper(rng, w, h)
    cr = Crayon(w, h, rng)
    if i == 0:      # a house, the sun, a family
        d = cr.new("red")
        cr.jline(d, [(40, 210), (40, 140), (110, 90), (180, 140), (180, 210), (40, 210)], 5)
        d = cr.new("blue")
        cr.jline(d, [(90, 210), (90, 170), (120, 170), (120, 210)], 4)
        d = cr.new("yellow")
        cr.circle(d, 210, 50, 22, 5)
        for k in range(8):
            a = k * math.pi / 4
            cr.jline(d, [(210 + 30 * math.cos(a), 50 + 30 * math.sin(a)), (210 + 44 * math.cos(a), 50 + 44 * math.sin(a))], 4)
        d = cr.new("green")
        cr.scribble(d, (10, 270, 246, 300), 0.6, 4)
        d = cr.new("black")
        for k, x in enumerate((70, 120, 170, 210)):
            stick_figure(cr, d, x, 300, 0.75 if k < 2 else 0.5, skirt=(k == 1))
    elif i == 1:    # a girl holding a red balloon
        d = cr.new("black")
        stick_figure(cr, d, 110, 300, 1.0, arms=1.0, skirt=True)
        cr.jline(d, [(140, 190), (160, 110), (170, 80)], 2, 1.0, 1)
        d = cr.new("red")
        cr.circle(d, 175, 62, 24, 5, ry=30)
        cr.scribble(d, (155, 40, 195, 88), 1.6, 5)
        d = cr.new("yellow")
        cr.scribble(d, (90, 150, 130, 168), 1.0, 4)
        d = cr.new("blue")
        cr.text(d, 30, 24, "ME", 30)
    elif i == 2:    # the ward at night: beds, and a tall one standing between them
        d = cr.new("blue")
        cr.scribble(d, (0, 0, w, 90), 0.8, 6)
        d = cr.new("black")
        for x in (30, 100, 170):
            cr.jline(d, [(x, 250), (x, 210), (x + 50, 210), (x + 50, 250)], 4)
            cr.jline(d, [(x, 225), (x + 50, 225)], 3)
            cr.circle(d, x + 12, 205, 7, 3)
        d = cr.new("grey")
        cr.jline(d, [(150, 60), (150, 240)], 6)
        cr.circle(d, 150, 48, 12, 5)
        cr.jline(d, [(150, 100), (122, 200)], 4)
        cr.jline(d, [(150, 100), (180, 200)], 4)
    elif i == 3:    # TEDDY, one eye
        d = cr.new("brown")
        cr.circle(d, 128, 120, 40, 5)
        cr.circle(d, 95, 82, 14, 5)
        cr.circle(d, 161, 82, 14, 5)
        cr.circle(d, 128, 220, 56, 5, ry=66)
        cr.scribble(d, (92, 170, 164, 270), 0.7, 4)
        d = cr.new("black")
        cr.circle(d, 112, 112, 5, 4)
        cr.jline(d, [(136, 106), (152, 120)], 3)
        cr.jline(d, [(152, 106), (136, 120)], 3)
        cr.jline(d, [(116, 140), (128, 146), (140, 140)], 3)
        d = cr.new("red")
        cr.jline(d, [(100, 162), (156, 162)], 6)
        cr.text(d, 60, 290, "TEDDY", 28)
    elif i == 4:    # a bed, and two eyes under it
        d = cr.new("blue")
        cr.jline(d, [(30, 200), (30, 130), (226, 130), (226, 200)], 5)
        cr.jline(d, [(30, 160), (226, 160)], 5)
        d = cr.new("black")
        cr.scribble(d, (36, 170, 220, 236), 2.2, 6)
        d = cr.new("yellow")
        for x in (110, 140):
            cr.circle(d, x, 200, 5, 4, n=10)
        d = cr.new("black")
        cr.text(d, 40, 270, "DONT LOOK", 24)
    elif i == 5:    # a woman with long dark hair, carrying a box: she will come back
        d = cr.new("brown")
        cr.jline(d, [(114, 140), (102, 180), (98, 222)], 7)
        cr.jline(d, [(142, 140), (154, 180), (158, 222)], 7)
        cr.scribble(d, (110, 126, 146, 142), 1.4, 6)
        d = cr.new("black")
        stick_figure(cr, d, 128, 300, 1.25, skirt=False)
        cr.jline(d, [(160, 190), (190, 190), (190, 215), (160, 215), (160, 190)], 4)
        cr.circle(d, 175, 202, 6, 3, n=10)
        d = cr.new("red")
        cr.text(d, 26, 16, "SHE COMES", 24)
        cr.text(d, 76, 52, "BACK", 24)
    elif i == 6:    # a ball and a dog
        d = cr.new("red")
        cr.circle(d, 70, 230, 30, 5)
        d = cr.new("blue")
        cr.jline(d, [(44, 220), (96, 238)], 4)
        d = cr.new("brown")
        cr.circle(d, 170, 200, 40, 5, ry=22)
        cr.circle(d, 214, 170, 16, 5)
        for x in (146, 160, 182, 196):
            cr.jline(d, [(x, 216), (x, 250)], 4)
        cr.jline(d, [(130, 196), (112, 178)], 4)
        d = cr.new("green")
        cr.scribble(d, (10, 255, 246, 290), 0.6, 4)
    elif i == 7:    # hand prints in paint
        d = cr.new("red")
        for (hx, hy, s) in ((80, 140, 1.0), (170, 210, 0.8)):
            cr.circle(d, hx, hy, 30 * s, 10, ry=36 * s)
            for k in range(5):
                a = math.radians(-150 + k * 30)
                cr.jline(d, [(hx + 26 * s * math.cos(a), hy + 30 * s * math.sin(a)),
                             (hx + 58 * s * math.cos(a), hy + 64 * s * math.sin(a))], int(12 * s))
            cr.scribble(d, (hx - 24 * s, hy - 26 * s, hx + 24 * s, hy + 30 * s), 2.0, 8)
    elif i == 8:    # the hospital: rows of windows, a face in one
        d = cr.new("grey")
        cr.jline(d, [(20, 300), (20, 70), (236, 70), (236, 300)], 5)
        d = cr.new("blue")
        for r in range(3):
            for c in range(4):
                x, y = 40 + c * 50, 100 + r * 62
                cr.jline(d, [(x, y), (x + 28, y), (x + 28, y + 34), (x, y + 34), (x, y)], 3, 1.0, 1)
        d = cr.new("black")
        cr.scribble(d, (142, 164, 168, 196), 2.0, 4)
        d = cr.new("yellow")
        cr.circle(d, 150, 176, 3, 3, n=8)
        cr.circle(d, 160, 176, 3, 3, n=8)
    elif i == 9:    # the lake, a boat, a cabin with a light on
        d = cr.new("blue")
        cr.scribble(d, (0, 190, w, 260), 1.0, 5)
        d = cr.new("brown")
        cr.jline(d, [(150, 180), (150, 130), (190, 100), (230, 130), (230, 180), (150, 180)], 4)
        cr.jline(d, [(40, 214), (110, 214), (96, 232), (54, 232), (40, 214)], 4)
        d = cr.new("yellow")
        cr.scribble(d, (180, 140, 200, 158), 1.6, 4)
        d = cr.new("black")
        cr.scribble(d, (0, 0, w, 60), 0.6, 5)
    elif i == 10:   # MUMMY with a heart
        d = cr.new("pink")
        stick_figure(cr, d, 90, 290, 1.1, skirt=True)
        d = cr.new("black")
        stick_figure(cr, d, 170, 290, 0.6, arms=1.0)
        d = cr.new("red")
        cr.jline(d, [(128, 120), (112, 100), (100, 108), (128, 140), (156, 108), (144, 100), (128, 120)], 5)
        d = cr.new("purple")
        cr.text(d, 54, 20, "MUMMY", 32)
    else:           # a page scribbled over completely in black
        d = cr.new("blue")
        stick_figure(cr, d, 128, 280, 1.0)
        d = cr.new("black")
        cr.scribble(d, (6, 6, w - 6, h - 6), 2.6, 7, angle=1.2)
        cr.scribble(d, (6, 6, w - 6, h - 6), 1.4, 6, angle=-1.6)
    img = cr.compose(pap)
    return stains(img, rng, 0.8 if i in (4, 8, 11) else 0.5)


def frieze(rng):
    w, h = 2048, 256
    im = Image.new("RGB", (w, h), (214, 204, 172))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w, 10), fill=(120, 140, 120))
    d.rectangle((0, h - 10, w, h), fill=(120, 140, 120))
    d.line((0, 214, w, 214), fill=(140, 160, 116), width=6)
    cols = [(204, 170, 70), (150, 170, 196), (196, 150, 150), (150, 180, 140)]
    for k in range(8):
        x0 = k * 256 + 40
        c = cols[k % 4]
        kind = k % 4
        if kind == 0:     # duck
            d.ellipse((x0 + 30, 140, x0 + 150, 206), fill=c)
            d.ellipse((x0 + 120, 100, x0 + 170, 150), fill=c)
            d.polygon([(x0 + 166, 122), (x0 + 196, 128), (x0 + 166, 136)], fill=(210, 130, 60))
            d.ellipse((x0 + 146, 112, x0 + 154, 120), fill=(50, 46, 40))
        elif kind == 1:   # elephant
            d.ellipse((x0 + 20, 110, x0 + 170, 196), fill=c)
            d.ellipse((x0 + 130, 84, x0 + 200, 150), fill=c)
            d.rectangle((x0 + 186, 130, x0 + 200, 196), fill=c)
            for x in (x0 + 40, x0 + 76, x0 + 116, x0 + 146):
                d.rectangle((x, 180, x + 20, 212), fill=c)
            d.ellipse((x0 + 168, 104, x0 + 176, 112), fill=(50, 46, 40))
        elif kind == 2:   # rabbit
            d.ellipse((x0 + 50, 130, x0 + 150, 208), fill=c)
            d.ellipse((x0 + 120, 104, x0 + 172, 150), fill=c)
            d.ellipse((x0 + 130, 40, x0 + 146, 116), fill=c)
            d.ellipse((x0 + 150, 44, x0 + 166, 118), fill=c)
            d.ellipse((x0 + 40, 150, x0 + 64, 172), fill=(230, 224, 210))
            d.ellipse((x0 + 152, 118, x0 + 159, 125), fill=(50, 46, 40))
        else:             # lamb
            for j in range(7):
                d.ellipse((x0 + 30 + j * 18, 126 + (j % 2) * 10, x0 + 76 + j * 18, 176 + (j % 2) * 10), fill=(228, 222, 206))
            d.ellipse((x0 + 150, 110, x0 + 196, 150), fill=(90, 86, 80))
            for x in (x0 + 60, x0 + 140):
                d.rectangle((x, 180, x + 10, 212), fill=(90, 86, 80))
    im = im.filter(ImageFilter.GaussianBlur(1.0))
    a = np.asarray(im, np.float32) / 255.0
    # faded towards the cream, yellowed, torn in places (darker paste where paper is gone)
    a = a * 0.72 + np.array([0.84, 0.8, 0.68]) * 0.28
    n = gen_signs.noise(rng, w, h, 24)
    a *= (0.86 + 0.14 * n)[..., None]
    tear = np.clip((gen_signs.noise(rng, w, h, 70) * 0.7 + gen_signs.noise(rng, w, h, 300) * 0.3 - 0.8) / 0.02, 0, 1)
    tear *= np.clip((gen_signs.noise(rng, w, h, 10) - 0.45) / 0.1, 0, 1)
    a = a * (1 - tear[..., None]) + np.array([0.42, 0.4, 0.34]) * tear[..., None]
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    return stains(img, rng, 0.9)


SIGN_SLOTS = [("childrens", "CHILDREN'S WARD"), ("playroom", "PLAYROOM"), ("observation", "OBSERVATION"),
              ("bathroom", "BATHROOM"), ("side1", "SIDE ROOM 1"), ("side2", "SIDE ROOM 2"), ("side3", "SIDE ROOM 3"),
              ("store", "STORE")]


def signs(rng):
    atlas = Image.new("RGB", (1024, 512), (90, 86, 78))
    for k, (name, text) in enumerate(SIGN_SLOTS):
        im = gen_signs.plate(rng, 512, 128, gen_signs.CREAM, gen_signs.GREEN, text, FONT)
        atlas.paste(im, ((k % 2) * 512, (k // 2) * 128))
    return atlas


def blocks(rng):
    im = Image.new("RGB", (512, 512), (0, 0, 0))
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(gen_signs.SERIF, 84)
    cols = [(170, 50, 40), (40, 70, 140), (200, 160, 40), (50, 110, 60)]
    letters = "ABCDEFGHIJKLMNOP"
    for k, ch in enumerate(letters):
        x, y = (k % 4) * 128, (k // 4) * 128
        d.rectangle((x, y, x + 127, y + 127), fill=(206, 188, 150))
        d.rectangle((x + 6, y + 6, x + 121, y + 121), outline=cols[(k + 1) % 4], width=6)
        tw = d.textlength(ch, font=f)
        d.text((x + 64 - tw / 2, y + 12), ch, fill=cols[k % 4], font=f)
    a = np.asarray(im, np.float32) / 255.0
    n = gen_signs.noise(rng, 512, 512, 64)
    chips = np.clip((gen_signs.noise(rng, 512, 512, 90) - 0.7) / 0.08, 0, 1)
    a = a * (0.8 + 0.2 * n)[..., None]
    a = a * (1 - chips[..., None]) + np.array([0.48, 0.36, 0.22]) * chips[..., None]
    return stains(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)), rng, 0.6)


def chalk(rng):
    w, h = 1024, 512
    im = Image.new("RGB", (w, h), (34, 40, 36))
    a = np.asarray(im, np.float32) / 255.0
    n = gen_signs.noise(rng, w, h, 30)
    a *= (0.85 + 0.3 * n)[..., None]
    # old wiping smears
    sm = np.clip(gen_signs.noise(rng, w, h, 6) - 0.4, 0, 1)
    a += sm[..., None] * 0.12
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    cr = Crayon(w, h, rng)
    for (x, y, s, size) in ((60, 40, "MONDAY", 52), (60, 130, "THE CAT SAT ON THE MAT", 44),
                            (60, 220, "1 2 3 4 5 6 7", 44), (60, 320, "WE ARE ALL GOOD", 44),
                            (60, 400, "WE ARE ALL QUIET", 44)):
        cr.text(d, x, y, s, size)
    # a small house and a sun in the corner, as on every blackboard
    cr.circle(d, 900, 90, 34, 4)
    cr.jline(d, [(820, 330), (820, 260), (880, 210), (940, 260), (940, 330), (820, 330)], 4)
    mm = np.asarray(m.filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255.0
    grain = np.clip((gen_signs.noise(rng, w, h, 400) - 0.25) / 0.5, 0, 1)
    v = mm * grain * 0.85
    a = np.asarray(img, np.float32) / 255.0
    a = a * (1 - v[..., None]) + np.array([0.86, 0.86, 0.82]) * v[..., None]
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def main():
    rng = np.random.default_rng(1962)
    atlas = Image.new("RGB", (1024, 1024), (200, 190, 160))
    for i in range(12):
        im = drawing(i, rng, 256, 341)
        atlas.paste(im, ((i % 4) * 256, (i // 4) * 341))
    atlas.save(os.path.join(OUT, "template_cw_drawings.png"))
    frieze(rng).save(os.path.join(OUT, "template_cw_frieze.png"))
    signs(rng).save(os.path.join(OUT, "template_cw_signs.png"))
    blocks(rng).save(os.path.join(OUT, "template_cw_blocks.png"))
    chalk(rng).save(os.path.join(OUT, "template_cw_chalk.png"))
    print("wrote the children's ward textures")


if __name__ == "__main__":
    main()
