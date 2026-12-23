"""Procedural 128px icon set for the Premium Military UI.

Icons are built from layered vector-like shapes with supersampling, gradients,
dark outlines and bevel highlights.  No text is baked into any icon.
"""
from __future__ import annotations

import math
from PIL import Image, ImageChops, ImageFilter

from ui_palette import *

S = (128, 128)
OUTLINE = (6, 10, 18, 255)


def scale_pts(pts, k, center=(64, 64)):
    return [(center[0] + (x - center[0]) * k, center[1] + (y - center[1]) * k) for x, y in pts]


def rotate_pts(pts, deg, center=(64, 64)):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    out = []
    for x, y in pts:
        dx, dy = x - center[0], y - center[1]
        out.append((center[0] + dx * ca - dy * sa, center[1] + dx * sa + dy * ca))
    return out


def layer_shape(shape_fn, top, bottom=None, outline=OUTLINE, outline_px=3, highlight=True, size=S, ss=4):
    stops = None
    if bottom is None:
        if isinstance(top, (tuple, list)) and len(top) == 2 and isinstance(top[0], (tuple, list)):
            top, bottom = top[0], top[1]
        elif isinstance(top, (tuple, list)) and len(top) >= 2 and all(isinstance(st, (tuple, list)) and len(st) == 2 for st in top):
            stops = top
            top, bottom = stops[0][1], stops[-1][1]
        else:
            bottom = top
    mask = shape_mask(size, shape_fn, ss)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    if outline is not None and outline_px > 0:
        dil = mask.filter(ImageFilter.MaxFilter(int(round(outline_px)) * 2 + 1))
        img.alpha_composite(fill_mask(size, dil, outline))
    grad = vertical_gradient_stops(size, stops) if stops is not None else vertical_gradient(size, top, bottom)
    img.alpha_composite(fill_mask(size, mask, grad))
    if highlight:
        top_band = subtract_mask(mask, shifted(mask, 0, 2))
        img.alpha_composite(fill_mask(size, mask_alpha(top_band, 0.50), lighten(top, 0.55)))
        bot_band = subtract_mask(mask, shifted(mask, 0, -2))
        img.alpha_composite(fill_mask(size, mask_alpha(bot_band, 0.32), INK))
    return img


def flat_shape(shape_fn, fill, size=S, ss=4, alpha=1.0):
    mask = shape_mask(size, shape_fn, ss)
    if alpha < 1.0:
        mask = mask_alpha(mask, alpha)
    return fill_mask(size, mask, fill)


def ell(box, outline=False, width=1):
    if outline:
        return lambda sd, ss: sd.ellipse(box, outline=255, width=width)
    return lambda sd, ss: sd.ellipse(box, fill=255)


def poly(pts):
    return lambda sd, ss: sd.polygon(pts, fill=255)


def rrect(box, radius):
    return lambda sd, ss: sd.rounded_rectangle(box, radius, fill=255)


def star(cx, cy, ro, ri, n=5, rot=-90.0):
    return poly(star_points(cx, cy, ro, ri, n, rot))


def stroke_line(pts, width):
    def f(sd, ss):
        sd.line(pts, fill=255, width=width)
    return f


def gear_shape(cx, cy, r_out, r_in, teeth=8, hole_r=15):
    pts = []
    for i in range(teeth):
        base = 2 * math.pi * i / teeth
        step = 2 * math.pi / teeth
        for frac, r in [(-0.28, r_in), (-0.17, r_out), (0.17, r_out), (0.28, r_in)]:
            a = base + frac * step
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))

    def f(sd, ss):
        sd.polygon(pts, fill=255)
        sd.ellipse((cx - hole_r, cy - hole_r, cx + hole_r, cy + hole_r), fill=0)
    return f


GOLD_FILL = ((255, 226, 132, 255), (166, 100, 24, 255))
GOLD_BRIGHT = ((255, 240, 176, 255), (206, 140, 44, 255))
GOLD_DEEP = ((206, 146, 50, 255), (116, 70, 18, 255))
STEEL_FILL = ((150, 172, 200, 255), (50, 64, 88, 255))
STEEL_DEEP = ((92, 110, 136, 255), (28, 38, 56, 255))
SILVER_FILL = ((255, 255, 255, 255), (150, 168, 192, 255))
RED_FILL = ((255, 104, 86, 255), (140, 24, 24, 255))
GREEN_FILL = ((142, 214, 118, 255), (40, 112, 56, 255))
BLUE_FILL = ((116, 190, 244, 255), (30, 78, 140, 255))
TEAL_FILL = ((150, 236, 244, 255), (22, 100, 132, 255))
AMBER_FILL = ((255, 242, 150, 255), (228, 126, 20, 255))
OLIVE_FILL = ((146, 186, 94, 255), (54, 90, 42, 255))
OLIVE_DARK = ((92, 128, 68, 255), (34, 58, 32, 255))


def canvas():
    return Image.new("RGBA", S, (0, 0, 0, 0))


# ---------------------------------------------------------------------------
# Icon definitions
# ---------------------------------------------------------------------------

def icon_coin():
    img = canvas()
    img.alpha_composite(layer_shape(ell((12, 12, 116, 116)), GOLD_FILL, outline_px=4))
    img.alpha_composite(layer_shape(ell((24, 24, 104, 104)), GOLD_DEEP, outline=(84, 50, 12, 255), outline_px=2, highlight=False))
    img.alpha_composite(layer_shape(star(64, 66, 25, 11), GOLD_BRIGHT, outline=(92, 56, 14, 255), outline_px=2))
    img.alpha_composite(flat_shape(ell((22, 18, 106, 70), True, 3), with_alpha(GOLD_PALE, 130), alpha=0.8))
    for a in range(0, 360, 45):
        x = 64 + math.cos(math.radians(a)) * 40
        y = 64 + math.sin(math.radians(a)) * 40
        img.alpha_composite(flat_shape(ell((x - 2, y - 2, x + 2, y + 2)), with_alpha(GOLD_PALE, 180)))
    return img


def icon_gem():
    img = canvas()
    body = [(34, 42), (50, 20), (78, 20), (94, 42), (64, 114)]
    img.alpha_composite(layer_shape(poly(body), TEAL_FILL, outline_px=4))
    # facets
    lines = [
        [(34, 42), (94, 42)],
        [(34, 42), (52, 42), (64, 64), (64, 114)],
        [(94, 42), (76, 42), (64, 64)],
        [(50, 20), (52, 42)],
        [(78, 20), (76, 42)],
    ]
    for pts in lines:
        img.alpha_composite(flat_shape(stroke_line(pts, 2.4), with_alpha((224, 255, 255, 255), 170), alpha=0.85))
    # top facet highlight
    img.alpha_composite(flat_shape(poly([(50, 22), (78, 22), (74, 40), (54, 40)]), with_alpha(WHITE, 90)))
    # sparkle
    img.alpha_composite(flat_shape(star(92, 30, 9, 3, 4, 0), WHITE))
    return img


def icon_energy():
    img = canvas()
    bolt = [(72, 10), (28, 68), (56, 68), (46, 118), (100, 54), (70, 54)]
    img.alpha_composite(layer_shape(poly(bolt), AMBER_FILL, outline_px=4))
    img.alpha_composite(flat_shape(poly([(68, 20), (38, 62), (54, 62), (48, 96), (84, 58), (66, 58)]), with_alpha((255, 255, 230, 255), 130), alpha=0.8))
    return img


def icon_heart():
    img = canvas()
    pts = [(64, 114), (30, 82), (18, 58), (20, 38), (32, 24), (48, 22), (64, 34), (80, 22), (96, 24), (108, 38), (110, 58), (98, 82)]
    img.alpha_composite(layer_shape(poly(pts), RED_FILL, outline_px=4))
    img.alpha_composite(flat_shape(ell((34, 32, 62, 58), True, 5), with_alpha(WHITE, 130), alpha=0.85))
    img.alpha_composite(flat_shape(ell((50, 30, 62, 42)), with_alpha(WHITE, 180), alpha=0.9))
    return img


def icon_shield():
    img = canvas()
    outer = [(64, 10), (110, 26), (106, 68), (88, 98), (64, 118), (40, 98), (22, 68), (18, 26)]
    inner = scale_pts(outer, 0.76)
    img.alpha_composite(layer_shape(poly(outer), GOLD_FILL, outline_px=4))
    img.alpha_composite(layer_shape(poly(inner), BLUE_FILL, outline=(14, 28, 54, 255), outline_px=2))
    img.alpha_composite(layer_shape(star(64, 62, 22, 9), GOLD_BRIGHT, outline=(92, 56, 14, 255), outline_px=2))
    return img


def icon_ammo():
    img = canvas()
    # shell casing
    img.alpha_composite(layer_shape(rrect((42, 62, 86, 116), 8), GOLD_FILL, outline_px=4))
    # projectile
    proj = [(42, 64), (50, 38), (64, 16), (78, 38), (86, 64)]
    img.alpha_composite(layer_shape(poly(proj), ((255, 196, 110, 255), (160, 76, 30, 255)), outline_px=4))
    # casing highlight + band
    img.alpha_composite(flat_shape(rrect((46, 66, 52, 110), 3), with_alpha(WHITE, 90)))
    img.alpha_composite(flat_shape(rrect((42, 92, 86, 98), 2), with_alpha((96, 56, 12, 255), 170)))
    img.alpha_composite(flat_shape(stroke_line([(56, 40), (64, 24)], 3), with_alpha(WHITE, 150)))
    return img


def icon_trophy():
    img = canvas()
    # handles behind
    img.alpha_composite(layer_shape(lambda sd, ss: (sd.ellipse((12, 26, 46, 66), outline=255, width=9), sd.ellipse((82, 26, 116, 66), outline=255, width=9)), GOLD_DEEP, outline_px=3, highlight=False))
    # bowl
    def bowl(sd, ss):
        sd.polygon([(36, 18), (92, 18), (86, 52), (76, 68), (52, 68), (42, 52)], fill=255)
        sd.ellipse((44, 54, 84, 82), fill=255)
    img.alpha_composite(layer_shape(bowl, GOLD_FILL, outline_px=4))
    # stem + base
    img.alpha_composite(layer_shape(poly([(56, 74), (72, 74), (74, 94), (54, 94)]), GOLD_DEEP, outline_px=3, highlight=False))
    img.alpha_composite(layer_shape(rrect((38, 92, 90, 110), 6), GOLD_FILL, outline_px=4))
    # shine and star
    img.alpha_composite(flat_shape(rrect((44, 24, 52, 56), 4), with_alpha(WHITE, 110)))
    img.alpha_composite(layer_shape(star(64, 44, 14, 6), GOLD_BRIGHT, outline=(110, 66, 16, 255), outline_px=2, highlight=False))
    return img


def icon_star(empty=False):
    img = canvas()
    if empty:
        img.alpha_composite(layer_shape(star(64, 68, 52, 22), ((86, 100, 120, 255), (30, 42, 60, 255)), outline=(8, 14, 24, 255), outline_px=4))
        img.alpha_composite(layer_shape(star(64, 68, 34, 14), ((58, 72, 92, 255), (22, 32, 48, 255)), outline=(12, 20, 32, 255), outline_px=2, highlight=False))
    else:
        img.alpha_composite(layer_shape(star(64, 68, 52, 22), GOLD_FILL, outline=(50, 30, 8, 255), outline_px=4))
        img.alpha_composite(layer_shape(star(64, 68, 34, 14), GOLD_BRIGHT, outline=(126, 76, 20, 255), outline_px=2, highlight=False))
        img.alpha_composite(flat_shape(poly([(64, 42), (69, 54), (58, 54)]), with_alpha(WHITE, 130)))
    return img


def icon_medal():
    img = canvas()
    # ribbons
    left = [(44, 8), (62, 8), (72, 46), (56, 58), (40, 36)]
    right = [(66, 8), (84, 8), (88, 36), (72, 58), (56, 46)]
    img.alpha_composite(layer_shape(poly(left), ((236, 78, 68, 255), (128, 24, 24, 255)), outline_px=3))
    img.alpha_composite(layer_shape(poly(right), ((90, 156, 230, 255), (30, 70, 136, 255)), outline_px=3))
    # medal
    img.alpha_composite(layer_shape(ell((24, 42, 104, 122)), GOLD_FILL, outline_px=4))
    img.alpha_composite(layer_shape(ell((36, 54, 92, 110)), GOLD_DEEP, outline=(90, 54, 14, 255), outline_px=2, highlight=False))
    img.alpha_composite(layer_shape(star(64, 82, 19, 8), GOLD_BRIGHT, outline=(100, 60, 14, 255), outline_px=2, highlight=False))
    return img


def icon_gear():
    img = canvas()
    img.alpha_composite(layer_shape(gear_shape(64, 64, 54, 40, 8, 16), STEEL_FILL, outline_px=4))
    img.alpha_composite(flat_shape(ell((38, 38, 90, 90), True, 5), with_alpha(GOLD, 230), alpha=0.95))
    img.alpha_composite(flat_shape(ell((20, 22, 86, 60), True, 3), with_alpha(WHITE, 90), alpha=0.8))
    return img


def icon_mail():
    img = canvas()
    img.alpha_composite(layer_shape(rrect((12, 30, 116, 102), 10), ((78, 130, 186, 255), (24, 50, 94, 255)), outline_px=4))
    # flap and folds
    for pts, w in [([(18, 38), (64, 72), (110, 38)], 5), ([(18, 96), (50, 66)], 3.5), ([(110, 96), (78, 66)], 3.5)]:
        img.alpha_composite(flat_shape(stroke_line(pts, w), GOLD_LIGHT, alpha=0.95))
    img.alpha_composite(layer_shape(ell((54, 64, 74, 84)), GOLD_FILL, outline=(60, 36, 10, 255), outline_px=2, highlight=False))
    return img


def icon_gift():
    img = canvas()
    # bow loops
    img.alpha_composite(layer_shape(ell((34, 8, 68, 40)), GOLD_FILL, outline_px=3))
    img.alpha_composite(layer_shape(ell((60, 8, 94, 40)), GOLD_FILL, outline_px=3))
    # box
    img.alpha_composite(layer_shape(rrect((20, 54, 108, 112), 8), ((242, 86, 72, 255), (128, 26, 26, 255)), outline_px=4))
    # lid
    img.alpha_composite(layer_shape(rrect((12, 38, 116, 64), 7), ((255, 112, 94, 255), (164, 38, 34, 255)), outline_px=4))
    # ribbons
    img.alpha_composite(flat_shape(rrect((57, 39, 71, 111), 2), GOLD_LIGHT, alpha=0.95))
    img.alpha_composite(flat_shape(rrect((21, 56, 107, 62), 2), GOLD, alpha=0.85))
    # knot
    img.alpha_composite(layer_shape(ell((54, 28, 74, 48)), GOLD_BRIGHT, outline=(72, 42, 10, 255), outline_px=3, highlight=False))
    return img


def icon_calendar():
    img = canvas()
    img.alpha_composite(layer_shape(rrect((14, 24, 114, 114), 10), STEEL_DEEP, outline_px=4))
    # header band
    img.alpha_composite(flat_shape(rrect((18, 28, 110, 56), 6), GOLD, alpha=1.0))
    img.alpha_composite(flat_shape(rrect((18, 28, 110, 36), 5), with_alpha(GOLD_PALE, 170)))
    # rings
    for x in (36, 82):
        img.alpha_composite(layer_shape(rrect((x, 10, x + 12, 42), 6), SILVER_FILL, outline_px=3, highlight=False))
    # day dots
    for row in range(3):
        for col in range(4):
            cx = 30 + col * 23
            cy = 70 + row * 14
            img.alpha_composite(flat_shape(ell((cx - 4, cy - 4, cx + 4, cy + 4)), GOLD_LIGHT if (row + col) % 3 == 0 else MUTED))
    return img


def icon_mission():
    img = canvas()
    img.alpha_composite(layer_shape(rrect((24, 18, 104, 116), 10), ((80, 110, 144, 255), (30, 48, 76, 255)), outline_px=4))
    # clip
    img.alpha_composite(layer_shape(rrect((44, 8, 84, 30), 7), GOLD_FILL, outline_px=4))
    # paper
    img.alpha_composite(layer_shape(rrect((36, 34, 92, 104), 5), ((246, 240, 222, 255), (196, 186, 160, 255)), outline=(24, 30, 42, 255), outline_px=2, highlight=False))
    # lines
    for y, w in [(48, 34), (60, 26), (92, 30)]:
        img.alpha_composite(flat_shape(rrect((44, y, 44 + w, y + 4), 2), (120, 130, 146, 255), alpha=0.9))
    # check
    check = [(44, 74), (52, 66), (62, 78), (84, 54), (92, 62), (62, 94)]
    img.alpha_composite(layer_shape(poly(check), GREEN_FILL, outline=(10, 40, 20, 255), outline_px=2, highlight=False))
    return img


def icon_target():
    img = canvas()
    img.alpha_composite(layer_shape(ell((10, 10, 118, 118), True, 9), STEEL_FILL, outline_px=3, highlight=False))
    img.alpha_composite(layer_shape(ell((26, 26, 102, 102), True, 8), GOLD_FILL, outline=(50, 30, 8, 255), outline_px=3, highlight=False))
    img.alpha_composite(layer_shape(ell((46, 46, 82, 82)), RED_FILL, outline=(50, 8, 8, 255), outline_px=3))
    for a in (0, 90, 180, 270):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        img.alpha_composite(flat_shape(stroke_line([(64 + ca * 40, 64 + sa * 40), (64 + ca * 60, 64 + sa * 60)], 6), GOLD_LIGHT, alpha=0.95))
    img.alpha_composite(flat_shape(ell((56, 52, 68, 64)), with_alpha(WHITE, 150)))
    return img


def icon_tank():
    img = canvas()
    # tracks
    for box in [(16, 26, 112, 48), (16, 80, 112, 102)]:
        img.alpha_composite(layer_shape(rrect(box, 8), ((82, 94, 110, 255), (24, 32, 46, 255)), outline_px=4))
    # tread blocks
    for x in range(24, 108, 12):
        for y in (32, 86):
            img.alpha_composite(flat_shape(rrect((x, y, x + 6, y + 8), 2), with_alpha((160, 176, 196, 255), 150), alpha=0.9))
    # hull
    img.alpha_composite(layer_shape(rrect((24, 42, 102, 86), 10), OLIVE_FILL, outline_px=4))
    # barrel
    img.alpha_composite(layer_shape(rrect((70, 57, 116, 71), 4), OLIVE_DARK, outline_px=4, highlight=False))
    img.alpha_composite(layer_shape(rrect((106, 51, 122, 77), 5), ((110, 124, 142, 255), (36, 44, 58, 255)), outline_px=3, highlight=False))
    # turret
    img.alpha_composite(layer_shape(ell((38, 44, 88, 84)), ((172, 210, 112, 255), (62, 102, 48, 255)), outline_px=4))
    img.alpha_composite(layer_shape(star(60, 64, 12, 5), GOLD_BRIGHT, outline=(70, 42, 10, 255), outline_px=2, highlight=False))
    # hull star
    img.alpha_composite(flat_shape(star(36, 64, 6, 2.5), with_alpha(WHITE, 180)))
    return img


def icon_weapon():
    img = canvas()
    # cannon barrel pointing up-right
    b = (34, 86)
    ang = math.radians(-28)
    dx, dy = math.cos(ang), math.sin(ang)
    px, py = -dy, dx
    def pt(along, side):
        return (b[0] + dx * along + px * side, b[1] + dy * along + py * side)
    barrel = [pt(0, 11), pt(78, 11), pt(78, -11), pt(0, -11)]
    img.alpha_composite(layer_shape(poly(barrel), STEEL_FILL, outline_px=4))
    # muzzle brake
    muzzle = [pt(74, 17), pt(92, 17), pt(92, -17), pt(74, -17)]
    img.alpha_composite(layer_shape(poly(muzzle), ((92, 106, 128, 255), (26, 34, 48, 255)), outline_px=4, highlight=False))
    img.alpha_composite(flat_shape(poly([pt(80, 15), pt(85, 15), pt(85, -15), pt(80, -15)]), GOLD, alpha=0.95))
    # barrel highlight
    img.alpha_composite(flat_shape(poly([pt(8, 7), pt(68, 7), pt(68, 3), pt(8, 3)]), with_alpha(WHITE, 90)))
    # mount
    img.alpha_composite(layer_shape(ell((14, 66, 58, 110)), GOLD_FILL, outline_px=4))
    img.alpha_composite(layer_shape(ell((26, 78, 46, 98)), GOLD_DEEP, outline=(80, 48, 12, 255), outline_px=2, highlight=False))
    # base
    img.alpha_composite(layer_shape(rrect((8, 102, 68, 118), 7), STEEL_DEEP, outline_px=4, highlight=False))
    return img


def icon_upgrade():
    img = canvas()
    top = [(24, 60), (64, 18), (104, 60), (104, 78), (64, 36), (24, 78)]
    bot = [(24, 92), (64, 50), (104, 92), (104, 110), (64, 68), (24, 110)]
    img.alpha_composite(layer_shape(poly(bot), GOLD_DEEP, outline_px=4))
    img.alpha_composite(layer_shape(poly(top), GOLD_FILL, outline_px=4))
    return img


def icon_lock(unlocked=False):
    img = canvas()
    # shackle
    def shackle(sd, ss):
        if not unlocked:
            sd.rounded_rectangle((34, 10, 94, 76), 26, outline=255, width=12)
        else:
            # open shackle: lifted arc whose right leg clearly clears the lock body
            sd.arc((34, 2, 98, 66), 190, 350, fill=255, width=12)
            sd.rectangle((34, 34, 46, 76), fill=255)
    img.alpha_composite(layer_shape(shackle, STEEL_FILL, outline_px=3, highlight=False))
    img.alpha_composite(layer_shape(rrect((20, 54, 108, 116), 12), GOLD_FILL, outline_px=4))
    # keyhole
    img.alpha_composite(flat_shape(ell((54, 70, 74, 90)), INK))
    img.alpha_composite(flat_shape(rrect((59, 84, 69, 104), 4), INK))
    return img


def icon_warning():
    img = canvas()
    tri = [(64, 10), (118, 110), (10, 110)]
    img.alpha_composite(layer_shape(poly(tri), ((255, 228, 104, 255), (224, 138, 24, 255)), outline=(40, 24, 6, 255), outline_px=4))
    img.alpha_composite(flat_shape(rrect((57, 42, 71, 82), 7), INK, alpha=1.0))
    img.alpha_composite(flat_shape(ell((56, 88, 72, 104)), INK))
    img.alpha_composite(flat_shape(poly([(64, 22), (72, 38), (56, 38)]), with_alpha(WHITE, 110)))
    return img


def icon_notification():
    img = canvas()
    # top knob
    img.alpha_composite(layer_shape(ell((55, 8, 73, 26)), GOLD_DEEP, outline_px=3, highlight=False))
    # bell body
    def bell(sd, ss):
        sd.ellipse((28, 20, 100, 92), fill=255)
        sd.polygon([(28, 56), (100, 56), (112, 94), (16, 94)], fill=255)
        sd.rounded_rectangle((18, 84, 110, 102), 8, fill=255)
    img.alpha_composite(layer_shape(bell, GOLD_FILL, outline_px=4))
    # rim
    img.alpha_composite(layer_shape(rrect((14, 88, 114, 104), 7), GOLD_BRIGHT, outline=(56, 32, 8, 255), outline_px=3, highlight=False))
    # clapper
    img.alpha_composite(layer_shape(ell((52, 102, 76, 124)), GOLD_DEEP, outline_px=3, highlight=False))
    # highlight
    img.alpha_composite(flat_shape(ell((40, 30, 58, 74), True, 5), with_alpha(WHITE, 140), alpha=0.85))
    return img


def icon_play():
    img = canvas()
    tri = [(30, 18), (108, 64), (30, 110)]
    img.alpha_composite(layer_shape(poly(tri), SILVER_FILL, outline=(10, 16, 26, 255), outline_px=5))
    img.alpha_composite(flat_shape(poly([(38, 30), (88, 64), (38, 52)]), with_alpha(WHITE, 110)))
    return img


def icon_pause():
    img = canvas()
    img.alpha_composite(layer_shape(rrect((30, 20, 56, 108), 8), SILVER_FILL, outline_px=4))
    img.alpha_composite(layer_shape(rrect((72, 20, 98, 108), 8), SILVER_FILL, outline_px=4))
    return img


def _speaker(img):
    sp = [(8, 46), (34, 46), (60, 22), (60, 106), (34, 82), (8, 82)]
    img.alpha_composite(layer_shape(poly(sp), SILVER_FILL, outline_px=4))


def icon_sound(on=True):
    img = canvas()
    _speaker(img)
    if on:
        for box, w in [((64, 42, 108, 86), 6), ((80, 24, 128, 104), 6)]:
            img.alpha_composite(layer_shape(lambda sd, ss, box=box, w=w: sd.arc(box, -55, 55, fill=255, width=w), GOLD_FILL, outline=(44, 26, 6, 255), outline_px=2, highlight=False))
    else:
        x = [(76, 44), (88, 34), (118, 72), (106, 84), (96, 70), (86, 84), (74, 72), (96, 58)]
        img.alpha_composite(layer_shape(poly([(76, 44), (88, 34), (118, 72), (106, 84), (96, 70), (86, 84), (74, 72), (96, 58)]), RED_FILL, outline=(36, 8, 8, 255), outline_px=3, highlight=False))
    return img


def icon_music(on=True):
    img = canvas()
    # beam + stems + heads
    def note(sd, ss):
        sd.ellipse((18, 80, 52, 110), fill=255)
        sd.ellipse((70, 70, 104, 100), fill=255)
        sd.rectangle((44, 34, 54, 96), fill=255)
        sd.rectangle((96, 24, 106, 86), fill=255)
        sd.polygon([(44, 30), (106, 16), (106, 40), (44, 54)], fill=255)
    img.alpha_composite(layer_shape(note, GOLD_FILL, outline_px=4))
    # head holes / shine
    img.alpha_composite(flat_shape(ell((24, 86, 46, 104)), with_alpha(INK, 90), alpha=0.5))
    if not on:
        x = [(70, 52), (82, 42), (114, 86), (102, 98), (92, 84), (82, 98), (70, 86), (92, 72)]
        img.alpha_composite(layer_shape(poly(x), RED_FILL, outline=(36, 8, 8, 255), outline_px=3, highlight=False))
    return img


def icon_globe():
    img = canvas()
    img.alpha_composite(layer_shape(ell((10, 10, 118, 118)), ((84, 168, 226, 255), (24, 68, 128, 255)), outline_px=4))
    # continents-ish blobs
    img.alpha_composite(flat_shape(poly([(34, 40), (52, 30), (66, 38), (58, 54), (42, 58), (30, 52)]), with_alpha((118, 200, 118, 255), 235), alpha=0.85))
    img.alpha_composite(flat_shape(poly([(70, 70), (92, 62), (102, 78), (90, 98), (72, 96), (62, 84)]), with_alpha((118, 200, 118, 255), 235), alpha=0.8))
    # grid
    img.alpha_composite(layer_shape(ell((34, 12, 94, 116), True, 4), GOLD_LIGHT, outline=None, outline_px=0, highlight=False))
    img.alpha_composite(flat_shape(stroke_line([(64, 12), (64, 116)], 3.5), GOLD_LIGHT, alpha=0.9))
    for y in (44, 84):
        img.alpha_composite(flat_shape(stroke_line([(14, y), (114, y)], 3), GOLD_LIGHT, alpha=0.75))
    img.alpha_composite(layer_shape(ell((10, 10, 118, 118), True, 6), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=3, highlight=False))
    return img


def icon_info():
    img = canvas()
    img.alpha_composite(layer_shape(ell((10, 10, 118, 118)), ((86, 156, 224, 255), (26, 64, 122, 255)), outline_px=4))
    img.alpha_composite(flat_shape(ell((20, 20, 108, 108), True, 3), with_alpha(GOLD, 220), alpha=0.9))
    img.alpha_composite(flat_shape(ell((55, 33, 73, 51)), GOLD_LIGHT))
    img.alpha_composite(flat_shape(rrect((56, 57, 72, 96), 6), GOLD_LIGHT))
    return img


def icon_exit():
    img = canvas()
    # door
    img.alpha_composite(layer_shape(rrect((14, 12, 72, 116), 8), STEEL_FILL, outline_px=4))
    img.alpha_composite(flat_shape(rrect((24, 24, 58, 104), 5), with_alpha(INK, 200)))
    img.alpha_composite(flat_shape(ell((46, 60, 54, 68)), GOLD_LIGHT))
    # arrow
    arrow = [(52, 54), (86, 54), (86, 38), (116, 64), (86, 90), (86, 74), (52, 74)]
    img.alpha_composite(layer_shape(poly(arrow), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=4))
    return img


def icon_levels():
    img = canvas()
    left = [(8, 32), (40, 22), (40, 98), (8, 108)]
    mid = [(40, 22), (88, 34), (88, 110), (40, 98)]
    right = [(88, 34), (120, 24), (120, 100), (88, 110)]
    img.alpha_composite(layer_shape(poly(left), ((96, 164, 104, 255), (38, 88, 54, 255)), outline_px=4))
    img.alpha_composite(layer_shape(poly(mid), ((124, 188, 118, 255), (48, 104, 62, 255)), outline_px=4))
    img.alpha_composite(layer_shape(poly(right), ((92, 158, 100, 255), (34, 82, 50, 255)), outline_px=4))
    # route
    route = [(20, 84), (46, 64), (68, 76), (98, 48)]
    img.alpha_composite(flat_shape(stroke_line(route, 4), GOLD_LIGHT, alpha=0.95))
    for x, y in [(20, 84), (46, 64), (68, 76)]:
        img.alpha_composite(flat_shape(ell((x - 4, y - 4, x + 4, y + 4)), GOLD_PALE))
    # destination pin
    img.alpha_composite(layer_shape(star(98, 44, 15, 6.5), GOLD_BRIGHT, outline=(60, 34, 8, 255), outline_px=3, highlight=False))
    return img


def icon_shop():
    img = canvas()
    # handle
    img.alpha_composite(layer_shape(stroke_line([(10, 24), (26, 24), (36, 40)], 7), STEEL_FILL, outline_px=3, highlight=False))
    # basket
    basket = [(28, 40), (108, 40), (96, 86), (42, 86)]
    img.alpha_composite(layer_shape(poly(basket), GOLD_FILL, outline_px=4))
    for x in (52, 68, 84):
        img.alpha_composite(flat_shape(stroke_line([(x, 46), (x - 2, 80)], 3), with_alpha((92, 56, 14, 255), 170), alpha=0.8))
    # wheels
    img.alpha_composite(layer_shape(ell((36, 94, 58, 116)), STEEL_FILL, outline_px=4))
    img.alpha_composite(layer_shape(ell((82, 94, 104, 116)), STEEL_FILL, outline_px=4))
    img.alpha_composite(flat_shape(ell((42, 100, 52, 110)), with_alpha(WHITE, 110)))
    img.alpha_composite(flat_shape(ell((88, 100, 98, 110)), with_alpha(WHITE, 110)))
    img.alpha_composite(layer_shape(star(66, 62, 13, 5.5), GOLD_BRIGHT, outline=(92, 56, 14, 255), outline_px=2, highlight=False))
    return img


def icon_back():
    img = canvas()
    arrow = [(14, 64), (52, 26), (52, 48), (114, 48), (114, 80), (52, 80), (52, 102)]
    img.alpha_composite(layer_shape(poly(arrow), SILVER_FILL, outline=(10, 16, 26, 255), outline_px=4))
    return img


def icon_arrow_right():
    img = canvas()
    arrow = [(114, 64), (76, 26), (76, 48), (14, 48), (14, 80), (76, 80), (76, 102)]
    img.alpha_composite(layer_shape(poly(arrow), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=4))
    return img


def icon_chevron_down():
    img = canvas()
    pts = [(20, 42), (64, 84), (108, 42), (108, 62), (64, 104), (20, 62)]
    img.alpha_composite(layer_shape(poly(pts), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=4))
    return img


def icon_confirm():
    img = canvas()
    pts = [(16, 66), (30, 52), (50, 74), (98, 20), (112, 34), (50, 104)]
    img.alpha_composite(layer_shape(poly(pts), GREEN_FILL, outline=(8, 34, 18, 255), outline_px=4))
    return img


def icon_cancel():
    img = canvas()
    pts = [(22, 36), (36, 22), (64, 50), (92, 22), (106, 36), (78, 64), (106, 92), (92, 106), (64, 78), (36, 106), (22, 92), (50, 64)]
    img.alpha_composite(layer_shape(poly(pts), RED_FILL, outline=(40, 8, 8, 255), outline_px=4))
    return img


def icon_plus():
    img = canvas()
    pts = [(54, 16), (74, 16), (74, 54), (112, 54), (112, 74), (74, 74), (74, 112), (54, 112), (54, 74), (16, 74), (16, 54), (54, 54)]
    img.alpha_composite(layer_shape(poly(pts), GREEN_FILL, outline=(8, 34, 18, 255), outline_px=4))
    return img


def icon_minus():
    img = canvas()
    img.alpha_composite(layer_shape(rrect((16, 52, 112, 76), 6), RED_FILL, outline=(40, 8, 8, 255), outline_px=4))
    return img


def icon_home():
    img = canvas()
    pts = [(64, 10), (120, 58), (102, 58), (102, 114), (26, 114), (26, 58), (8, 58)]
    img.alpha_composite(layer_shape(poly(pts), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=4))
    img.alpha_composite(flat_shape(rrect((52, 74, 76, 114), 5), INK))
    img.alpha_composite(flat_shape(ell((56, 60, 72, 76)), GOLD_LIGHT))
    return img


def icon_restart():
    img = canvas()
    def shape(sd, ss):
        sd.arc((18, 18, 110, 110), 40, 330, fill=255, width=13)
        sd.polygon([(84, 8), (118, 34), (78, 54)], fill=255)
    img.alpha_composite(layer_shape(shape, ((160, 230, 170, 255), (40, 130, 70, 255)), outline_px=4))
    return img


def icon_next():
    img = canvas()
    p1 = [(16, 24), (60, 64), (16, 104), (16, 84), (38, 64), (16, 44)]
    p2 = [(60, 24), (104, 64), (60, 104), (60, 84), (82, 64), (60, 44)]
    img.alpha_composite(layer_shape(poly(p1), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=4))
    img.alpha_composite(layer_shape(poly(p2), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=4))
    return img


def icon_clock():
    img = canvas()
    img.alpha_composite(layer_shape(ell((10, 10, 118, 118)), STEEL_DEEP, outline_px=4))
    img.alpha_composite(layer_shape(ell((10, 10, 118, 118), True, 6), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=3, highlight=False))
    img.alpha_composite(flat_shape(stroke_line([(64, 64), (64, 30)], 6), GOLD_LIGHT))
    img.alpha_composite(flat_shape(stroke_line([(64, 64), (88, 76)], 6), GOLD_LIGHT))
    img.alpha_composite(flat_shape(ell((56, 56, 72, 72)), GOLD_PALE))
    return img


def icon_skull():
    img = canvas()
    img.alpha_composite(layer_shape(ell((22, 12, 106, 96)), ((240, 238, 226, 255), (150, 156, 168, 255)), outline_px=4))
    img.alpha_composite(layer_shape(rrect((42, 74, 86, 116), 8), ((226, 224, 212, 255), (140, 146, 158, 255)), outline_px=4))
    img.alpha_composite(flat_shape(ell((36, 44, 58, 68)), INK))
    img.alpha_composite(flat_shape(ell((70, 44, 92, 68)), INK))
    img.alpha_composite(flat_shape(poly([(64, 62), (56, 78), (72, 78)]), INK))
    for x in (52, 64, 76):
        img.alpha_composite(flat_shape(rrect((x, 94, x + 4, 112), 1), with_alpha(INK, 200)))
    img.alpha_composite(flat_shape(ell((34, 22, 64, 46), True, 4), with_alpha(WHITE, 110)))
    return img


def icon_fire():
    img = canvas()
    outer = [(64, 8), (80, 34), (98, 40), (108, 68), (98, 96), (64, 120), (30, 96), (20, 68), (32, 46), (46, 60), (50, 30)]
    img.alpha_composite(layer_shape(poly(outer), ((255, 232, 110, 255), (226, 72, 28, 255)), outline=(46, 16, 6, 255), outline_px=4))
    inner = [(64, 52), (78, 74), (74, 96), (64, 108), (54, 96), (50, 74)]
    img.alpha_composite(layer_shape(poly(inner), ((255, 255, 220, 255), (255, 176, 60, 255)), outline=None, outline_px=0, highlight=False))
    return img


def icon_speed():
    img = canvas()
    pts = [(10, 42), (64, 42), (88, 14), (88, 42), (118, 42), (118, 62), (88, 62), (88, 90), (64, 62), (10, 62)]
    img.alpha_composite(layer_shape(poly(pts), GOLD_FILL, outline=(40, 24, 6, 255), outline_px=4))
    return img


def icon_reload():
    return icon_restart()


def icon_damage():
    img = canvas()
    pts = []
    for i in range(16):
        r = 56 if i % 2 == 0 else 28
        a = math.radians(i * 22.5 - 90)
        pts.append((64 + math.cos(a) * r, 64 + math.sin(a) * r))
    img.alpha_composite(layer_shape(poly(pts), ((255, 200, 90, 255), (226, 64, 40, 255)), outline=(46, 14, 8, 255), outline_px=4))
    img.alpha_composite(flat_shape(ell((48, 48, 80, 80)), with_alpha(WHITE, 150)))
    return img


# ---------------------------------------------------------------------------
# Registry
# ---------------------------------------------------------------------------

ICON_BUILDERS = [
    ("icon_coin", icon_coin),
    ("icon_gem", icon_gem),
    ("icon_energy", icon_energy),
    ("icon_heart", icon_heart),
    ("icon_shield", icon_shield),
    ("icon_ammo", icon_ammo),
    ("icon_trophy", icon_trophy),
    ("icon_star", lambda: icon_star(False)),
    ("icon_star_empty", lambda: icon_star(True)),
    ("icon_medal", icon_medal),
    ("icon_gear", icon_gear),
    ("icon_mail", icon_mail),
    ("icon_gift", icon_gift),
    ("icon_calendar", icon_calendar),
    ("icon_mission", icon_mission),
    ("icon_target", icon_target),
    ("icon_tank", icon_tank),
    ("icon_weapon", icon_weapon),
    ("icon_upgrade", icon_upgrade),
    ("icon_lock", lambda: icon_lock(False)),
    ("icon_unlock", lambda: icon_lock(True)),
    ("icon_warning", icon_warning),
    ("icon_notification", icon_notification),
    ("icon_play", icon_play),
    ("icon_pause", icon_pause),
    ("icon_sound_on", lambda: icon_sound(True)),
    ("icon_sound_off", lambda: icon_sound(False)),
    ("icon_music_on", lambda: icon_music(True)),
    ("icon_music_off", lambda: icon_music(False)),
    ("icon_globe", icon_globe),
    ("icon_info", icon_info),
    ("icon_exit", icon_exit),
    ("icon_levels", icon_levels),
    ("icon_shop", icon_shop),
    ("icon_back", icon_back),
    ("icon_arrow_right", icon_arrow_right),
    ("icon_chevron_down", icon_chevron_down),
    ("icon_confirm", icon_confirm),
    ("icon_cancel", icon_cancel),
    ("icon_plus", icon_plus),
    ("icon_minus", icon_minus),
    ("icon_home", icon_home),
    ("icon_restart", icon_restart),
    ("icon_next", icon_next),
    ("icon_clock", icon_clock),
    ("icon_skull", icon_skull),
    ("icon_fire", icon_fire),
    ("icon_speed", icon_speed),
    ("icon_damage", icon_damage),
]

ICON_ALIASES = {
    "icon_settings": "icon_gear",
    "icon_upgrades": "icon_upgrade",
    "icon_missions": "icon_mission",
    "icon_achievements": "icon_trophy",
    "icon_map": "icon_levels",
    "icon_close": "icon_cancel",
    "icon_check": "icon_confirm",
    "icon_arrow_left": "icon_back",
    "icon_reload": "icon_restart",
    "icon_hp": "icon_heart",
    "icon_armor": "icon_shield",
    "icon_experience": "icon_star",
}


def build_icons():
    out = {}
    for name, fn in ICON_BUILDERS:
        img = fn()
        # safety: force exact icon size
        if img.size != S:
            img = img.resize(S, Image.Resampling.LANCZOS)
        save(img, "icons", name + ".png")
        out[name] = {"file": "icons/%s.png" % name, "size": list(S), "kind": "icon"}
    for alias, src in ICON_ALIASES.items():
        src_path = os.path.join(ASSETS, "icons", src + ".png")
        dst_path = os.path.join(ASSETS, "icons", alias + ".png")
        with open(src_path, "rb") as f:
            data = f.read()
        with open(dst_path, "wb") as f:
            f.write(data)
        out[alias] = {"file": "icons/%s.png" % alias, "size": list(S), "kind": "icon", "alias_of": src}
    return out
