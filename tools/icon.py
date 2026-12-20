# SPDX-License-Identifier: GPL-3.0-or-later
"""Full-bleed 1024 px icon from Design/icon-original.jpg: crops the white margin and grows the glass rim into the four corners, so the system can apply its own mask."""
import math, pathlib, sys
from PIL import Image, ImageDraw, ImageFilter
R = pathlib.Path(__file__).resolve().parents[1]
im = Image.open(R / "Design/icon-original.jpg").convert("RGB"); W = im.width
dark = lambda p: sum(p) < 560
mid = W // 2; L = next(x for x in range(W) if dark(im.getpixel((x, mid)))); Rr = next(x for x in range(W - 1, 0, -1) if dark(im.getpixel((x, mid))))
T = next(y for y in range(W) if dark(im.getpixel((mid, y)))); B = next(y for y in range(W - 1, 0, -1) if dark(im.getpixel((mid, y)))); print("frame", L, T, Rr, B)
im = im.crop((L + 3, T + 3, Rr - 2, B - 2)).resize((1024, 1024), Image.LANCZOS)
rad, inset = 215, 10; px = im.load(); src = im.copy().load(); mask = Image.new("L", (1024, 1024), 0); mp = mask.load()
for y in range(1024):
    for x in range(1024):
        cx = rad if x < rad else 1023 - rad if x > 1023 - rad else x; cy = rad if y < rad else 1023 - rad if y > 1023 - rad else y
        d = math.hypot(x - cx, y - cy); lim = rad - inset
        if cx != x and cy != y and d > lim: px[x, y] = src[round(cx + (x - cx) * lim / d), round(cy + (y - cy) * lim / d)]; mp[x, y] = 255
soft = im.filter(ImageFilter.GaussianBlur(9)); im = Image.composite(soft, im, mask.filter(ImageFilter.GaussianBlur(2)))
im.save(R / "Design/icon-1024.png")
