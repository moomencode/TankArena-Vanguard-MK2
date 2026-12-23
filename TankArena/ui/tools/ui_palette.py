"""Shared palette + drawing helpers for the Tank Arena UI asset generator.

All game UI assets are generated procedurally (no baked text except the static
brand wordmark in game_logo.png).  Every helper works in "final pixel"
coordinates and optionally supersamples for clean edges.
"""
from __future__ import annotations

import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # .../TankArena/ui
PROJECT = os.path.dirname(ROOT)                                     # .../TankArena
ASSETS = os.path.join(ROOT, "assets")
FONT_BOLD = os.path.join(PROJECT, "assets", "fonts", "Tajawal-Bold.ttf")
FONT_REGULAR = os.path.join(PROJECT, "assets", "fonts", "Tajawal-Regular.ttf")
REF_BG = os.path.join(os.path.dirname(PROJECT), "TankArena_UI_Design_References_v1.zip")

# --- Premium Military palette --------------------------------------------------
NAVY_DEEP = (8, 13, 22, 255)
NAVY = (12, 22, 36, 255)
NAVY_MID = (18, 32, 50, 255)
NAVY_LIGHT = (28, 46, 68, 255)
STEEL_DARK = (36, 46, 60, 255)
STEEL = (62, 78, 98, 255)
STEEL_LIGHT = (116, 134, 158, 255)
STEEL_PALE = (176, 190, 208, 255)
GOLD_DARK = (120, 76, 22, 255)
GOLD_MID = (176, 116, 36, 255)
GOLD = (218, 158, 56, 255)
GOLD_LIGHT = (250, 206, 112, 255)
GOLD_PALE = (255, 236, 178, 255)
AMBER = (255, 172, 62, 255)
GREEN_DARK = (20, 44, 32, 255)
GREEN = (46, 92, 58, 255)
GREEN_LIGHT = (96, 154, 96, 255)
TEAL_DARK = (16, 46, 56, 255)
TEAL = (44, 102, 112, 255)
TEAL_LIGHT = (104, 176, 178, 255)
RED_DARK = (72, 18, 18, 255)
RED = (150, 38, 32, 255)
RED_LIGHT = (226, 80, 64, 255)
BLUE = (56, 116, 178, 255)
BLUE_LIGHT = (126, 186, 240, 255)
PURPLE = (86, 62, 132, 255)
TEXT = (242, 246, 252, 255)
TEXT_SOFT = (206, 216, 230, 255)
MUTED = (150, 164, 184, 255)
INK = (8, 14, 22, 255)
WHITE = (255, 255, 255, 255)
TRANSPARENT = (0, 0, 0, 0)

PALETTE = {
    "navy_deep": "#080D16",
    "navy": "#0C1624",
    "navy_mid": "#122032",
    "navy_light": "#1C2E44",
    "steel_dark": "#242E3C",
    "steel": "#3E4E62",
    "steel_light": "#74869E",
    "gold_dark": "#784C16",
    "gold_mid": "#B07424",
    "gold": "#DA9E38",
    "gold_light": "#FACE70",
    "gold_pale": "#FFECB2",
    "amber": "#FFAC3E",
    "green_dark": "#142C20",
    "green": "#2E5C3A",
    "green_light": "#609A60",
    "teal_dark": "#102E38",
    "teal": "#2C6670",
    "teal_light": "#68B0B2",
    "red_dark": "#481212",
    "red": "#962620",
    "red_light": "#E25040",
    "text": "#F2F6FC",
    "muted": "#96A4B8",
    "ink": "#080E16",
}


def rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def with_alpha(c, a):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def mix(c1, c2, t):
    t = max(0.0, min(1.0, float(t)))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
        int(round((c1[3] if len(c1) > 3 else 255) + ((c2[3] if len(c2) > 3 else 255) - (c1[3] if len(c1) > 3 else 255)) * t)),
    )


def lighten(c, t):
    return mix(c, WHITE, t)


def darken(c, t):
    return mix(c, INK, t)


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def ensure_dir(path):
    os.makedirs(path, exist_ok=True)
    return path


def save(img, *parts):
    path = os.path.join(ASSETS, *parts)
    ensure_dir(os.path.dirname(path))
    img.save(path, "PNG")
    return path


def vertical_gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGBA", (w, h), top)
    px = img.load()
    denom = max(1, h - 1)
    for y in range(h):
        col = mix(top, bottom, y / denom)
        for x in range(w):
            px[x, y] = col
    return img


def vertical_gradient_stops(size, stops):
    """Multi-stop vertical gradient. stops: [(pos 0..1, rgba), ...] sorted."""
    w, h = size
    img = Image.new("RGBA", (w, h), stops[0][1])
    px = img.load()
    denom = max(1, h - 1)
    for y in range(h):
        t = y / denom
        col = stops[-1][1]
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                col = mix(c0, c1, (t - p0) / max(1e-6, p1 - p0))
                break
        for x in range(w):
            px[x, y] = col
    return img


def horizontal_gradient(size, left, right):
    w, h = size
    img = Image.new("RGBA", (w, h), left)
    px = img.load()
    denom = max(1, w - 1)
    for x in range(w):
        col = mix(left, right, x / denom)
        for y in range(h):
            px[x, y] = col
    return img


def diagonal_gradient(size, top_left, bottom_right):
    w, h = size
    img = Image.new("RGBA", (w, h), top_left)
    px = img.load()
    denom = max(1, w + h - 2)
    for y in range(h):
        for x in range(w):
            px[x, y] = mix(top_left, bottom_right, (x + y) / denom)
    return img


def radial_glow(size, center, rx, ry, color, max_alpha=255, power=2.0):
    """Transparent RGBA image with an elliptical soft glow."""
    w, h = size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = center
    for y in range(h):
        for x in range(w):
            d = math.sqrt(((x - cx) / max(1.0, rx)) ** 2 + ((y - cy) / max(1.0, ry)) ** 2)
            if d >= 1.0:
                continue
            a = int(max_alpha * ((1.0 - d) ** power))
            if a > 0:
                px[x, y] = (color[0], color[1], color[2], a)
    return img


class SD:
    """Scaled ImageDraw wrapper: coordinates are given in final pixels."""

    def __init__(self, draw, scale):
        self.d = draw
        self.s = scale

    def _b(self, box):
        return [box[0] * self.s, box[1] * self.s, box[2] * self.s, box[3] * self.s]

    def _p(self, pts):
        return [(x * self.s, y * self.s) for x, y in pts]

    def _w(self, width):
        return max(1, int(round(width * self.s)))

    def ellipse(self, box, fill=None, outline=None, width=1):
        self.d.ellipse(self._b(box), fill=fill, outline=outline, width=self._w(width))

    def rectangle(self, box, fill=None, outline=None, width=1):
        self.d.rectangle(self._b(box), fill=fill, outline=outline, width=self._w(width))

    def rounded_rectangle(self, box, radius, fill=None, outline=None, width=1):
        self.d.rounded_rectangle(self._b(box), radius=radius * self.s, fill=fill, outline=outline, width=self._w(width))

    def polygon(self, pts, fill=None, outline=None, width=1):
        p = self._p(pts)
        if fill is not None:
            self.d.polygon(p, fill=fill)
        if outline is not None:
            self.d.line(p + [p[0]], fill=outline, width=self._w(width), joint="curve")

    def line(self, pts, fill, width=1, joint="curve"):
        self.d.line(self._p(pts), fill=fill, width=self._w(width), joint=joint)

    def arc(self, box, start, end, fill, width=1):
        self.d.arc(self._b(box), start=start, end=end, fill=fill, width=self._w(width))

    def pie(self, box, start, end, fill):
        self.d.pieslice(self._b(box), start=start, end=end, fill=fill)

    def chord(self, box, start, end, fill):
        self.d.chord(self._b(box), start=start, end=end, fill=fill)

    def text(self, xy, text, font, fill, anchor=None, stroke_width=0, stroke_fill=None):
        kw = {}
        if anchor is not None:
            kw["anchor"] = anchor
        if stroke_width:
            kw["stroke_width"] = int(round(stroke_width * self.s))
            kw["stroke_fill"] = stroke_fill
        self.d.text((xy[0] * self.s, xy[1] * self.s), text, font=font, fill=fill, **kw)


def shape_mask(size, draw_fn, ss=4):
    """Render a white-on-transparent shape and return an anti-aliased L mask."""
    big = Image.new("L", (size[0] * ss, size[1] * ss), 0)
    d = ImageDraw.Draw(big)
    draw_fn(SD(d, ss), ss)
    return big.resize(size, Image.Resampling.LANCZOS)


def draw_layer(size, draw_fn, ss=4):
    """Render a color RGBA layer (supersampled) and downsample it."""
    big = Image.new("RGBA", (size[0] * ss, size[1] * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    draw_fn(SD(d, ss), ss)
    return big.resize(size, Image.Resampling.LANCZOS)


def fill_mask(size, mask, fill):
    """Composite a color or gradient through an L mask."""
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    if isinstance(fill, Image.Image):
        layer.paste(fill, (0, 0), mask)
    else:
        solid = Image.new("RGBA", size, fill)
        layer.paste(solid, (0, 0), mask)
    return layer


def rounded_mask(size, box, radius, ss=4):
    return shape_mask(size, lambda sd, s: sd.rounded_rectangle(box, radius, fill=255), ss)


def chamfer_points(box, cut):
    x0, y0, x1, y1 = box
    cut = min(cut, (x1 - x0) / 2.0, (y1 - y0) / 2.0)
    return [
        (x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut),
        (x1 - cut, y1), (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut),
    ]


def chamfer_mask(size, box, cut, ss=4):
    return shape_mask(size, lambda sd, s: sd.polygon(chamfer_points(box, cut), fill=255), ss)


def polygon_mask(size, pts, ss=4):
    return shape_mask(size, lambda sd, s: sd.polygon(pts, fill=255), ss)


def star_points(cx, cy, r_outer, r_inner, n=5, rot=-90.0):
    pts = []
    for i in range(n * 2):
        r = r_outer if i % 2 == 0 else r_inner
        a = math.radians(rot + i * 180.0 / n)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def star_mask(size, cx, cy, r_outer, r_inner, n=5, rot=-90.0, ss=4):
    return polygon_mask(size, star_points(cx, cy, r_outer, r_inner, n, rot), ss)


def expand_mask(mask, px):
    """Dilate an L mask by px pixels."""
    px = int(round(px))
    if px <= 0:
        return mask
    return mask.filter(ImageFilter.MaxFilter(px * 2 + 1))


def shrink_mask(mask, px):
    px = int(round(px))
    if px <= 0:
        return mask
    return mask.filter(ImageFilter.MinFilter(px * 2 + 1))


def add_outline(mask, color, px):
    """Return RGBA of an outline around an L mask."""
    return fill_mask(mask.size, expand_mask(mask, px), color)


def shifted(mask, dx, dy):
    out = Image.new("L", mask.size, 0)
    out.paste(mask, (int(dx), int(dy)))
    return out


def mask_alpha(mask, amount):
    return mask.point(lambda v: int(v * amount))


def subtract_mask(a, b):
    from PIL import ImageChops
    return ImageChops.subtract(a, b)


def text_mask(size, text, font, center=None, anchor="mm", ss=4):
    """Return anti-aliased L mask of text drawn at supersampled resolution."""
    big = Image.new("L", (size[0] * ss, size[1] * ss), 0)
    d = ImageDraw.Draw(big)
    if center is None:
        d.text((size[0] * ss / 2.0, size[1] * ss / 2.0), text, font=font, fill=255, anchor=anchor)
    else:
        d.text((center[0] * ss, center[1] * ss), text, font=font, fill=255, anchor=anchor)
    return big.resize(size, Image.Resampling.LANCZOS)


def composite_center(canvas, layer, center):
    """alpha_composite layer onto canvas at center (x, y) of layer."""
    x = int(round(center[0] - layer.size[0] / 2.0))
    y = int(round(center[1] - layer.size[1] / 2.0))
    canvas.alpha_composite(layer, (x, y))


def add_grain(img, sigma=5.0, alpha=10, seed=1):
    """Very subtle metallic grain (kept low so nine-patch stretching stays clean)."""
    rng = random.Random(seed)
    w, h = img.size
    noise = Image.new("L", (w, h))
    px = noise.load()
    for y in range(h):
        for x in range(w):
            px[x, y] = max(0, min(255, int(128 + rng.gauss(0, sigma))))
    grain = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    grain.putalpha(noise.point(lambda v: int(abs(v - 128) * alpha / 128.0)))
    # Keep grain only where the image already has alpha.
    a = img.getchannel("A")
    grain.putalpha(Image.composite(grain.getchannel("A"), Image.new("L", (w, h), 0), a))
    img.alpha_composite(grain)
    return img


def load_bold(size):
    return ImageFont.truetype(FONT_BOLD, size)


def rect_points(box):
    x0, y0, x1, y1 = box
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
