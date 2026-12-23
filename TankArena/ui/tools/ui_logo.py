"""Brand assets for Tank Arena: the static TANK ARENA wordmark + emblem badges.

The wordmark is the single documented exception to the "no text in images" rule:
it is a fixed brand asset (not dynamic data).  All UI titles/labels remain real
Godot Label nodes.
"""
from __future__ import annotations

import math
import os
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

from ui_palette import *
from ui_icons import layer_shape, flat_shape, ell, poly, rrect, star, stroke_line, scale_pts

OUTLINE = (8, 10, 16, 255)


# ---------------------------------------------------------------------------
# Text helpers
# ---------------------------------------------------------------------------

def _char_metrics(text, font_path, size_px):
    f = ImageFont.truetype(font_path, size_px)
    out = []
    for ch in text:
        out.append(f.getbbox(ch))
    return out


def spaced_text_mask(text, font_path, size_px, spacing, ss=3, pad=12):
    """Render letter-spaced text into an L mask, vertically cropped to ink bounds.

    Returns (mask, (width, height)).  Uses supersampling for crisp anti-aliasing.
    """
    big_size = size_px * ss
    font = ImageFont.truetype(font_path, big_size)
    advances = [font.getlength(ch) for ch in text]
    spacing *= ss
    total_w = int(sum(advances) + spacing * (len(text) - 1))
    ascent, descent = font.getmetrics()
    line_h = ascent + descent
    pad *= ss
    big = Image.new("L", (int(total_w + pad * 2), int(line_h + pad * 2)), 0)
    d = ImageDraw.Draw(big)
    x = pad
    for ch, adv in zip(text, advances):
        d.text((x, pad), ch, font=font, fill=255)
        x += adv + spacing
    bbox = big.getbbox()
    big = big.crop((max(0, bbox[0] - 2 * ss), max(0, bbox[1] - 2 * ss), bbox[2] + 2 * ss, bbox[3] + 2 * ss))
    big = big.resize((max(1, round(big.width / ss)), max(1, round(big.height / ss))), Image.Resampling.LANCZOS)
    return big


def _grad_stops(size, stops):
    """Vertical multi-stop gradient. stops: [(pos0..1, rgba), ...]."""
    w, h = size
    img = Image.new("RGBA", size, stops[0][1])
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        col = stops[-1][1]
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / max(1e-6, p1 - p0)
                col = mix(c0, c1, k)
                break
        for x in range(w):
            px[x, y] = col
    return img


def _bevel_text_layer(mask, stops, *, outline_col, outline_px=4, rim_col=None, rim_px=2,
                      depth=6, depth_col=(26, 18, 10, 255), shine=0.55):
    """Convert an L mask into a beveled, outlined, metallic text RGBA layer."""
    w, h = mask.size
    pad = outline_px + depth + 8
    W, H = w + pad * 2, h + pad * 2
    base = Image.new("L", (W, H), 0)
    base.paste(mask, (pad, pad))

    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # Hard drop shadow + extrusion depth.
    shadow_mask = shifted(expand_mask(base, outline_px), 0, depth + 2).filter(ImageFilter.GaussianBlur(2.2))
    img.alpha_composite(fill_mask((W, H), mask_alpha(shadow_mask, 0.55), (0, 0, 0, 255)))
    for i in range(depth, 0, -1):
        ext = shifted(expand_mask(base, outline_px), 0, i)
        col = mix(depth_col, (10, 8, 8, 255), i / max(1, depth))
        img.alpha_composite(fill_mask((W, H), ext, col))
    # Outer outline.
    outer = expand_mask(base, outline_px)
    img.alpha_composite(fill_mask((W, H), outer, outline_col))
    # Metallic rim.
    if rim_col is not None and rim_px > 0:
        rim = expand_mask(base, rim_px)
        img.alpha_composite(fill_mask((W, H), rim, rim_col))
    # Gradient face.
    grad = _grad_stops((W, H), stops)
    img.alpha_composite(fill_mask((W, H), base, grad))
    # Bevel highlight (top/left edges) and inner shadow (bottom).
    shifted_img = Image.new("L", (W, H), 0)
    shifted_img.paste(base, (0, 2))
    top_edge = ImageChops.subtract(base, shifted_img)
    top_edge = ImageChops.multiply(top_edge, shrink_mask(base, 1))
    img.alpha_composite(fill_mask((W, H), mask_alpha(top_edge, shine), WHITE))

    shifted_up = Image.new("L", (W, H), 0)
    shifted_up.paste(base, (0, -2))
    bottom_edge = ImageChops.subtract(base, shifted_up)
    bottom_edge = ImageChops.multiply(bottom_edge, shrink_mask(base, 1))
    img.alpha_composite(fill_mask((W, H), mask_alpha(bottom_edge, 0.45), INK))

    # Diagonal sheen band across the face.
    sheen = Image.new("L", (W, H), 0)
    sd = ImageDraw.Draw(sheen)
    sd.polygon([(0, int(H * 0.12)), (W, int(H * 0.30)), (W, int(H * 0.42)), (0, int(H * 0.24))], fill=255)
    sheen = ImageChops.multiply(sheen, base)
    img.alpha_composite(fill_mask((W, H), mask_alpha(sheen, 0.13), WHITE))
    return img


def _blit_text(canvas, text, font_path, size_px, spacing, center, stops, **kw):
    m = spaced_text_mask(text, font_path, size_px, spacing)
    layer = _bevel_text_layer(m, stops, **kw)
    x = int(round(center[0] - layer.width / 2.0))
    y = int(round(center[1] - layer.height / 2.0))
    canvas.alpha_composite(layer, (x, y))
    return layer.size


SILVER_STOPS = [
    (0.00, (255, 255, 252, 255)),
    (0.28, (232, 240, 248, 255)),
    (0.50, (184, 200, 218, 255)),
    (0.54, (118, 138, 164, 255)),
    (0.80, (188, 204, 222, 255)),
    (1.00, (104, 124, 150, 255)),
]

GOLD_STOPS = [
    (0.00, (255, 250, 204, 255)),
    (0.30, (255, 220, 116, 255)),
    (0.52, (228, 154, 52, 255)),
    (0.62, (176, 104, 26, 255)),
    (0.82, (255, 196, 86, 255)),
    (1.00, (150, 82, 18, 255)),
]


# ---------------------------------------------------------------------------
# Wordmark
# ---------------------------------------------------------------------------

def _crest_plate(canvas, cx, box):
    """Angular shield plate behind the wordmark."""
    x0, y0, x1, y1 = box
    w, h = canvas.size
    midx = cx
    pts = [
        (x0 + 96, y0), (x1 - 96, y0), (x1, y0 + 32), (x1 - 44, y0 + 128),
        (x1 - 168, y0 + 164), (midx, y1), (x0 + 168, y0 + 164),
        (x0 + 44, y0 + 128), (x0, y0 + 32),
    ]
    inner = scale_pts(pts, 0.90, (midx, (y0 + y1) / 2.0))

    # Outer drop shadow.
    sh = polygon_mask(canvas.size, [(x + 4, y + 8) for x, y in pts]).filter(ImageFilter.GaussianBlur(7))
    canvas.alpha_composite(fill_mask(canvas.size, mask_alpha(sh, 0.65), (0, 0, 0, 255)))
    # Outer gold dark rim.
    canvas.alpha_composite(layer_shape(poly(pts), ((160, 104, 34, 255), (66, 36, 10, 255)), outline=(8, 8, 12, 255), outline_px=4, highlight=True, size=canvas.size, ss=3))
    # Inner gunmetal plate.
    canvas.alpha_composite(layer_shape(poly(inner), ((56, 70, 92, 255), (12, 20, 34, 255)), outline=(14, 12, 14, 255), outline_px=3, highlight=True, size=canvas.size, ss=3))
    # Recessed inner face.
    face = scale_pts(pts, 0.80, (midx, (y0 + y1) / 2.0 + 4))
    canvas.alpha_composite(layer_shape(poly(face), ((30, 42, 62, 255), (8, 13, 24, 255)), outline=(74, 52, 24, 255), outline_px=2, highlight=False, size=canvas.size, ss=3))

    # Gold pinstripes / inner bevel along the plate outline.
    def pinstripe(sd, ss):
        sd.line(inner + [inner[0]], fill=with_alpha(GOLD_LIGHT, 190), width=2.2)
        sd.line(face + [face[0]], fill=with_alpha(GOLD, 120), width=1.6)
    canvas.alpha_composite(draw_layer(canvas.size, pinstripe, ss=3))

    # Side chevrons on the wings of the plate.
    for side in (-1, 1):
        for i in range(3):
            off = i * 16
            bx = midx + side * (238 - off)
            by = y0 + 78
            pts_c = [(bx, by - 16), (bx + side * 22, by), (bx, by + 16)]
            canvas.alpha_composite(layer_shape(poly(pts_c), ((255, 220, 126, 255), (150, 88, 24, 255)) if i == 0 else ((150, 160, 178, 255), (54, 66, 86, 255)), outline=(10, 12, 18, 255), outline_px=2, highlight=False, size=canvas.size, ss=3))


def _wings(canvas, cx, cy):
    """Layered metallic wing blades behind the plate (both sides)."""
    w, h = canvas.size
    for side in (-1, 1):
        blades = [
            [(cx + side * 196, cy - 26), (cx + side * 300, cy - 6), (cx + side * 324, cy + 12), (cx + side * 254, cy + 4), (cx + side * 204, cy + 10)],
            [(cx + side * 192, cy + 14), (cx + side * 300, cy + 24), (cx + side * 316, cy + 44), (cx + side * 242, cy + 38), (cx + side * 190, cy + 44)],
            [(cx + side * 182, cy + 52), (cx + side * 276, cy + 56), (cx + side * 288, cy + 74), (cx + side * 226, cy + 72), (cx + side * 176, cy + 80)],
        ]
        for i, pts in enumerate(blades):
            top = (112 - i * 14, 130 - i * 12, 158 - i * 10, 255)
            bot = (30 - i * 4, 44 - i * 4, 66 - i * 4, 255)
            canvas.alpha_composite(layer_shape(poly(pts), (top, bot), outline=(8, 10, 16, 255), outline_px=3, size=(w, h), ss=3))
            # gold cutting edge along the top
            edge = pts[:3]
            canvas.alpha_composite(flat_shape(stroke_line(edge, 2.6), with_alpha(GOLD_LIGHT, 210), size=(w, h), ss=3, alpha=0.9))


def _hero_tank(canvas, cx, base_y):
    """Stylised tank rising behind the wordmark, barrel to the right."""
    w, h = canvas.size
    # Warm burst behind the tank.
    glow = radial_glow((w, h), (cx, base_y - 22), 150, 84, (255, 186, 84), 120, 2.0)
    canvas.alpha_composite(glow)

    # Rear sun rays.
    rays = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(rays)
    for ang, length, spread, a in [(-150, 128, 9, 90), (-128, 150, 7, 110), (-52, 150, 7, 110), (-30, 128, 9, 90), (-90, 112, 12, 90)]:
        ra = math.radians(ang)
        px, py = cx, base_y - 20
        p1 = (px + math.cos(ra - math.radians(spread)) * length, py + math.sin(ra - math.radians(spread)) * length)
        p2 = (px + math.cos(ra + math.radians(spread)) * length, py + math.sin(ra + math.radians(spread)) * length)
        sd.polygon([(px, py), p1, p2], fill=(255, 206, 110, a))
    canvas.alpha_composite(rays.filter(ImageFilter.GaussianBlur(1.6)))

    # Hull + tracks (mostly hidden by the TANK text; top is what reads).
    hull_top = ((142, 176, 92, 255), (54, 84, 42, 255))
    hull_dark = ((86, 116, 66, 255), (30, 50, 28, 255))
    canvas.alpha_composite(layer_shape(poly([(cx - 98, base_y - 32), (cx - 84, base_y - 62), (cx + 84, base_y - 62), (cx + 102, base_y - 32)]), hull_top, outline=(10, 16, 10, 255), outline_px=3, size=(w, h), ss=3))
    # Track pods.
    canvas.alpha_composite(layer_shape(rrect((cx - 108, base_y - 38, cx - 62, base_y - 6), 10), ((92, 102, 114, 255), (28, 36, 48, 255)), outline=(8, 12, 16, 255), outline_px=3, size=(w, h), ss=3))
    canvas.alpha_composite(layer_shape(rrect((cx + 62, base_y - 38, cx + 108, base_y - 6), 10), ((92, 102, 114, 255), (28, 36, 48, 255)), outline=(8, 12, 16, 255), outline_px=3, size=(w, h), ss=3))

    # Barrel: angled slightly upward, to the right.
    ang = math.radians(-13)
    dx, dy = math.cos(ang), math.sin(ang)
    nx, ny = -dy, dx
    b0 = (cx + 12, base_y - 62)

    def bp(along, side):
        return (b0[0] + dx * along + nx * side, b0[1] + dy * along + ny * side)

    barrel = [bp(0, 10), bp(96, 10), bp(96, -10), bp(0, -10)]
    canvas.alpha_composite(layer_shape(poly(barrel), ((126, 148, 118, 255), (44, 62, 44, 255)), outline=(8, 14, 10, 255), outline_px=3, size=(w, h), ss=3))
    muzzle = [bp(90, 17), bp(116, 17), bp(116, -17), bp(90, -17)]
    canvas.alpha_composite(layer_shape(poly(muzzle), ((172, 186, 190, 255), (48, 60, 70, 255)), outline=(8, 12, 16, 255), outline_px=3, size=(w, h), ss=3))
    canvas.alpha_composite(flat_shape(poly([bp(98, 15), bp(104, 15), bp(104, -15), bp(98, -15)]), GOLD, size=(w, h), ss=3, alpha=0.95))
    # Barrel highlight.
    canvas.alpha_composite(flat_shape(poly([bp(8, 6), bp(88, 6), bp(88, 1), bp(8, 1)]), with_alpha(WHITE, 110), size=(w, h), ss=3, alpha=0.9))

    # Turret dome.
    tx0, ty0, tx1, ty1 = cx - 62, base_y - 112, cx + 54, base_y - 48
    canvas.alpha_composite(layer_shape(ell((tx0, ty0, tx1, ty1)), ((170, 200, 108, 255), (58, 92, 46, 255)), outline=(8, 14, 10, 255), outline_px=4, size=(w, h), ss=3))
    # Hatch + highlights.
    canvas.alpha_composite(layer_shape(rrect((cx - 30, base_y - 106, cx + 8, base_y - 88), 7), ((92, 122, 74, 255), (36, 58, 32, 255)), outline=(8, 14, 10, 255), outline_px=2, size=(w, h), ss=3, highlight=False))
    canvas.alpha_composite(flat_shape(ell((cx - 48, base_y - 100, cx - 12, base_y - 76), True, 4), with_alpha(WHITE, 115), size=(w, h), ss=3, alpha=0.85))
    # Gold star emblem on turret.
    canvas.alpha_composite(layer_shape(star(cx - 18, base_y - 68, 13, 5.5), GOLD_STOPS, outline=(66, 40, 10, 255), outline_px=2, size=(w, h), ss=3, highlight=False))
    # Antenna.
    canvas.alpha_composite(flat_shape(stroke_line([(cx - 40, base_y - 100), (cx - 56, base_y - 132)], 3.0), (200, 212, 226, 255), size=(w, h), ss=3))
    canvas.alpha_composite(flat_shape(ell((cx - 60, base_y - 138, cx - 52, base_y - 130)), GOLD_LIGHT, size=(w, h), ss=3))


def build_logo():
    W, H = 640, 300
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cx = 320

    _wings(canvas, cx, 146)
    _crest_plate(canvas, cx, (72, 52, 568, 274))
    _hero_tank(canvas, cx - 28, 128)

    # TANK wordmark - big silver steel.
    _blit_text(canvas, "TANK", FONT_BOLD, 146, 8, (cx, 128), SILVER_STOPS,
               outline_col=(10, 12, 18, 255), outline_px=5, rim_col=(214, 152, 60, 255), rim_px=2,
               depth=6, depth_col=(34, 22, 12, 255), shine=0.65)
    # ARENA wordmark - gold.
    _blit_text(canvas, "ARENA", FONT_BOLD, 94, 13, (cx, 210), GOLD_STOPS,
               outline_col=(22, 12, 6, 255), outline_px=5, rim_col=(255, 214, 122, 255), rim_px=1.5,
               depth=5, depth_col=(42, 22, 8, 255), shine=0.6)

    # Bottom star + laurel-ish chevrons on the plate tip.
    canvas.alpha_composite(layer_shape(star(cx, 252, 22, 9.5), ((255, 246, 196, 255), (196, 118, 30, 255)), outline=(28, 16, 6, 255), outline_px=3, size=(W, H), ss=3, highlight=True))
    for side in (-1, 1):
        pts = [(cx + side * 32, 250), (cx + side * 52, 256), (cx + side * 40, 264), (cx + side * 64, 268)]
        canvas.alpha_composite(flat_shape(stroke_line(pts, 4.2), GOLD_LIGHT, size=(W, H), ss=3, alpha=0.95))

    # Sparkles.
    for sx, sy, r, a in [(112, 78, 9, 220), (532, 72, 8, 200), (456, 40, 5, 190), (176, 44, 5, 180), (594, 140, 5, 170)]:
        canvas.alpha_composite(flat_shape(star(sx, sy, r, r * 0.28, 4, 0), with_alpha(GOLD_PALE, a), size=(W, H), ss=3))

    save(canvas, "main_menu", "game_logo.png")
    # A smaller pre-scaled copy for compact headers (still crisp at 1x).
    small = canvas.resize((448, 210), Image.Resampling.LANCZOS)
    save(small, "main_menu", "game_logo_small.png")
    return {
        "game_logo": {"file": "main_menu/game_logo.png", "size": [W, H], "kind": "brand_logo", "contains_text": True, "note": "Static brand wordmark, documented exception"},
        "game_logo_small": {"file": "main_menu/game_logo_small.png", "size": [448, 210], "kind": "brand_logo", "contains_text": True},
    }


# ---------------------------------------------------------------------------
# Emblems
# ---------------------------------------------------------------------------

def _faction_banner():
    """Round red banner emblem with gold star + ring (reference nod)."""
    size = (128, 128)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    # Hanging ribbon tails.
    left = [(34, 96), (56, 104), (52, 126), (42, 118), (32, 126)]
    right = [(94, 96), (72, 104), (76, 126), (86, 118), (96, 126)]
    img.alpha_composite(layer_shape(poly(left), ((224, 72, 62, 255), (112, 20, 20, 255)), outline_px=3))
    img.alpha_composite(layer_shape(poly(right), ((224, 72, 62, 255), (112, 20, 20, 255)), outline_px=3))
    # Banner disc.
    img.alpha_composite(layer_shape(ell((12, 12, 116, 116)), GOLD_STOPS, outline=(30, 18, 6, 255), outline_px=4))
    img.alpha_composite(layer_shape(ell((24, 24, 104, 104)), ((214, 66, 56, 255), (108, 18, 18, 255)), outline=(60, 22, 10, 255), outline_px=2, highlight=False))
    img.alpha_composite(layer_shape(star(64, 66, 29, 12.5), GOLD_STOPS, outline=(70, 36, 8, 255), outline_px=2.5, highlight=False))
    img.alpha_composite(flat_shape(ell((28, 24, 100, 62), True, 2.5), with_alpha(WHITE, 90), alpha=0.8))
    return img


def _campaign_emblem():
    """Shield + chevrons + star badge for campaign header."""
    size = (128, 128)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    outer = [(64, 6), (112, 24), (108, 68), (88, 100), (64, 122), (40, 100), (20, 68), (16, 24)]
    inner = scale_pts(outer, 0.76, (64, 64))
    img.alpha_composite(layer_shape(poly(outer), GOLD_STOPS, outline=(14, 10, 8, 255), outline_px=4))
    img.alpha_composite(layer_shape(poly(inner), ((32, 58, 92, 255), (8, 16, 30, 255)), outline=(58, 36, 10, 255), outline_px=2))
    img.alpha_composite(layer_shape(star(64, 58, 25, 11), GOLD_STOPS, outline=(70, 38, 8, 255), outline_px=2, highlight=False))
    for i, y in enumerate((80, 92)):
        pts = [(44, y), (64, y + 11), (84, y)]
        img.alpha_composite(flat_shape(stroke_line(pts, 6), GOLD_LIGHT if i == 0 else GOLD, alpha=0.95))
    return img


def build_emblems():
    out = {}
    fb = _faction_banner()
    save(fb, "main_menu", "emblem_faction_banner.png")
    out["emblem_faction_banner"] = {"file": "main_menu/emblem_faction_banner.png", "size": [128, 128], "kind": "emblem"}
    ce = _campaign_emblem()
    save(ce, "main_menu", "emblem_campaign_shield.png")
    out["emblem_campaign_shield"] = {"file": "main_menu/emblem_campaign_shield.png", "size": [128, 128], "kind": "emblem"}
    # Rounded avatar silhouette (no player photo exists; paired with tank portrait).
    return out
