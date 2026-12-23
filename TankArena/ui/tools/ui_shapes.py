"""Panels and buttons for the Premium Military UI kit.

Everything is generated as separate, text-free PNG files.  Panels and buttons
use nine-patch-safe layouts: all ornaments live inside the declared margins.
"""
from __future__ import annotations

import os
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from ui_palette import *


# ---------------------------------------------------------------------------
# Panels
# ---------------------------------------------------------------------------

def _panel_borders(size, box, radius, outer, accent_dark, accent, accent_light, inset_outer=0, inset_accent=4, inset_inner=7, w_outer=4, w_accent=3, w_inner=2):
    w, h = size
    x0, y0, x1, y1 = box

    def draw(sd, ss):
        b0 = (x0 + inset_outer, y0 + inset_outer, x1 - inset_outer, y1 - inset_outer)
        sd.rounded_rectangle(b0, radius, outline=outer, width=w_outer)
        b1 = (x0 + inset_accent, y0 + inset_accent, x1 - inset_accent, y1 - inset_accent)
        sd.rounded_rectangle(b1, max(2, radius - 2), outline=accent_dark, width=w_accent)
        b2 = (x0 + inset_inner, y0 + inset_inner, x1 - inset_inner, y1 - inset_inner)
        sd.rounded_rectangle(b2, max(2, radius - 3), outline=accent, width=w_inner)
        # inner soft highlight line (top / left)
        b3 = (x0 + inset_inner + 2, y0 + inset_inner + 2, x1 - inset_inner - 2, y1 - inset_inner - 2)
        sd.rounded_rectangle(b3, max(2, radius - 5), outline=with_alpha(accent_light, 70), width=1)
        return draw
    return draw


def _panel_corners(size, inset, length, color, shadow=None, width=2.0, rivet=None, rivet_r=2.4):
    w, h = size

    def draw(sd, ss):
        x0, y0, x1, y1 = inset, inset, w - inset, h - inset
        segs = [
            [(x0 + length, y0), (x0, y0), (x0, y0 + length)],
            [(x1 - length, y0), (x1, y0), (x1, y0 + length)],
            [(x0, y1 - length), (x0, y1), (x0 + length, y1)],
            [(x1, y1 - length), (x1, y1), (x1 - length, y1)],
        ]
        if shadow is not None:
            for pts in segs:
                sd.line([(x + 1.5, y + 1.5) for x, y in pts], fill=with_alpha(shadow, 190), width=width + 1.5)
        for pts in segs:
            sd.line(pts, fill=color, width=width)
        if rivet is not None:
            for cx, cy in [(x0 + 7, y0 + 7), (x1 - 7, y0 + 7), (x0 + 7, y1 - 7), (x1 - 7, y1 - 7)]:
                sd.ellipse((cx - rivet_r, cy - rivet_r, cx + rivet_r, cy + rivet_r), fill=rivet)
                sd.ellipse((cx - rivet_r, cy - rivet_r, cx - rivet_r + rivet_r * 0.9, cy - rivet_r + rivet_r * 0.9), fill=with_alpha(GOLD_PALE, 210))
                sd.arc((cx - rivet_r, cy - rivet_r, cx + rivet_r, cy + rivet_r), 20, 160, fill=with_alpha(GOLD_LIGHT, 170), width=1)
    return draw


def make_panel(name, size, margin_x, margin_y, *, radius=16, top=NAVY_MID, bottom=NAVY_DEEP,
               accent=GOLD, accent_light=GOLD_LIGHT, outer=NAVY_DEEP, header_h=0,
               header_top=None, header_bottom=None, corners=True, corner_len=22, rivets=True,
               box_inset=2, accent_band=None, top_stripe=None, grain=False, folder="panels"):
    w, h = size
    box = (box_inset, box_inset, w - box_inset, h - box_inset)
    mask = rounded_mask(size, box, radius)
    grad = vertical_gradient(size, top, bottom)
    img = fill_mask(size, mask, grad)

    # Optional top stripe (inside the frame).
    if top_stripe is not None:
        stripe_mask = rounded_mask(size, (box[0] + 6, box[1] + 6, box[2] - 6, box[1] + 14), 4)
        img.alpha_composite(fill_mask(size, stripe_mask, top_stripe))

    # Optional vertical accent band (e.g. profile frame).
    if accent_band is not None:
        band_mask = rounded_mask(size, (box[0] + 5, box[1] + 5, box[0] + 13, box[3] - 5), 4)
        band_mask = ImageChops.multiply(band_mask, mask)
        band_grad = vertical_gradient(size, lighten(accent_band, 0.25), darken(accent_band, 0.25))
        img.alpha_composite(fill_mask(size, band_mask, band_grad))

    # Header band (popup titles). Clipped to the inner panel.
    if header_h > 0:
        hh = box[1] + 6 + header_h
        hbox = (box[0] + 6, box[1] + 6, box[2] - 6, hh)
        hmask = rounded_mask(size, hbox, max(2, radius - 6))
        hmask = ImageChops.multiply(hmask, shrink_mask(mask, 6))
        htop = header_top if header_top is not None else lighten(accent, 0.05)
        hbot = header_bottom if header_bottom is not None else darken(accent, 0.48)
        hgrad = vertical_gradient(size, htop, hbot)
        img.alpha_composite(fill_mask(size, hmask, hgrad))
        # header shine + lower divider
        shine = Image.new("RGBA", size, (0, 0, 0, 0))
        sdw = ImageDraw.Draw(shine)
        sdw.line([(box[0] + 16, box[1] + 9), (box[2] - 16, box[1] + 9)], fill=with_alpha(WHITE, 70), width=1)
        sdw.line([(box[0] + 8, hh), (box[2] - 8, hh)], fill=with_alpha(INK, 170), width=2)
        sdw.line([(box[0] + 8, hh + 2), (box[2] - 8, hh + 2)], fill=with_alpha(accent_light, 120), width=1)
        img.alpha_composite(shine)

    # Borders.
    img.alpha_composite(draw_layer(size, _panel_borders(
        size, box, radius, outer, darken(accent, 0.50), accent, accent_light,
        inset_outer=box_inset, inset_accent=box_inset + 4, inset_inner=box_inset + 7)))

    # Corner ornaments + rivets (kept inside margins).
    if corners or rivets:
        inset = box_inset + 10
        length = corner_len
        if rivets:
            rv = GOLD_DARK if accent[0] >= accent[2] else darken(accent, 0.25)
            img.alpha_composite(draw_layer(size, _panel_corners(
                size, inset, length, with_alpha(accent_light, 220), shadow=INK, width=2.0,
                rivet=rv, rivet_r=2.4)))
        else:
            img.alpha_composite(draw_layer(size, _panel_corners(
                size, inset, length, with_alpha(accent_light, 220), shadow=INK, width=2.0)))

    if grain:
        add_grain(img, sigma=4.0, alpha=8, seed=hash(name) & 0xFFFF)

    path = save(img, folder, name + ".png")
    return {
        "file": folder + "/" + name + ".png",
        "size": [w, h],
        "ninepatch": {"left": margin_x, "right": margin_x, "top": margin_y, "bottom": margin_y},
    }


def build_panels():
    out = {}
    out["panel_main"] = make_panel("panel_main", (192, 192), 40, 40, radius=16, top=NAVY_MID, bottom=NAVY_DEEP, accent=GOLD)
    out["panel_small"] = make_panel("panel_small", (128, 128), 28, 28, radius=12, top=(16, 28, 44, 255), bottom=NAVY_DEEP, accent=STEEL_LIGHT, accent_light=STEEL_PALE, corner_len=14)
    out["panel_large"] = make_panel("panel_large", (256, 256), 48, 48, radius=22, top=(20, 36, 56, 255), bottom=NAVY_DEEP, accent=GOLD, corner_len=28)
    out["panel_card"] = make_panel("panel_card", (160, 160), 28, 28, radius=14, top=(18, 32, 50, 255), bottom=(9, 16, 27, 255), accent=STEEL_LIGHT, accent_light=STEEL_PALE, corner_len=16, top_stripe=with_alpha(GOLD, 220))
    out["panel_tooltip"] = make_panel("panel_tooltip", (96, 96), 20, 20, radius=10, top=(14, 24, 38, 250), bottom=(8, 14, 24, 250), accent=GOLD_DARK, accent_light=GOLD, corner_len=10, rivets=False, grain=False)
    out["panel_confirmation"] = make_panel("panel_confirmation", (192, 192), 40, 52, radius=16, top=NAVY_MID, bottom=NAVY_DEEP, accent=GOLD, header_h=38, header_top=(76, 56, 24, 255), header_bottom=(34, 24, 10, 255))
    out["panel_popup"] = make_panel("panel_popup", (256, 256), 48, 58, radius=18, top=(20, 34, 54, 255), bottom=NAVY_DEEP, accent=GOLD, header_h=42, header_top=(118, 82, 30, 255), header_bottom=(44, 30, 12, 255), corner_len=26)

    # Title bar: horizontal header strip.
    out["panel_title"] = make_panel("panel_title", (256, 64), 32, 18, radius=12, top=(52, 42, 24, 255), bottom=(18, 26, 38, 255), accent=GOLD, header_h=0, corner_len=14, rivets=False, top_stripe=with_alpha(GOLD_LIGHT, 160))

    # Main-menu composed frames (nine-patch, reused in Godot).
    out["player_profile_frame"] = make_panel("player_profile_frame", (256, 96), 26, 22, radius=14, top=(18, 32, 50, 255), bottom=(8, 14, 24, 255), accent=GOLD, accent_band=GOLD, corner_len=14, rivets=True)
    out["currency_panel"] = make_panel("currency_panel", (192, 64), 24, 20, radius=14, top=(20, 34, 52, 255), bottom=(8, 14, 24, 255), accent=GOLD, corner_len=12, rivets=True)
    out["level_progress_panel"] = make_panel("level_progress_panel", (256, 128), 28, 24, radius=16, top=(18, 34, 48, 255), bottom=(8, 14, 24, 255), accent=GOLD, corner_len=18, rivets=True, top_stripe=with_alpha(GREEN_LIGHT, 150))

    # Avatar frame (fixed-size composition, square).
    avatar = make_panel("avatar_frame", (96, 96), 20, 20, radius=16, top=(24, 40, 58, 255), bottom=(8, 14, 24, 255), accent=GOLD, corner_len=12, rivets=False, box_inset=2)
    out["avatar_frame"] = avatar

    # Divider.
    size = (256, 12)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 5, 256, 6], fill=with_alpha(GOLD, 150))
    d.rectangle([0, 7, 256, 8], fill=with_alpha(INK, 180))
    for x in (4, 252):
        d.polygon([(x, 1), (x + 5, 6), (x, 11), (x - 5, 6)] if x == 252 else [(x, 1), (x + 10, 6), (x, 11)], fill=GOLD_LIGHT)
    save(img, "panels", "divider_gold.png")
    out["divider_gold"] = {"file": "panels/divider_gold.png", "size": [256, 12], "ninepatch": {"left": 16, "right": 16, "top": 6, "bottom": 6}}
    return out


# ---------------------------------------------------------------------------
# Buttons
# ---------------------------------------------------------------------------

BUTTON_STYLES = {
    "primary": {
        "top": (255, 198, 92, 255), "bottom": (188, 112, 28, 255),
        "accent": GOLD_LIGHT, "border": (56, 34, 10, 255), "text": INK,
    },
    "green": {
        "top": (40, 78, 54, 255), "bottom": (16, 38, 28, 255),
        "accent": (112, 174, 108, 255), "border": (8, 20, 14, 255), "text": TEXT,
    },
    "amber": {
        "top": (64, 50, 30, 255), "bottom": (28, 22, 14, 255),
        "accent": GOLD, "border": (18, 12, 6, 255), "text": TEXT,
    },
    "teal": {
        "top": (30, 68, 80, 255), "bottom": (12, 34, 44, 255),
        "accent": TEAL_LIGHT, "border": (6, 18, 24, 255), "text": TEXT,
    },
    "gold_steel": {
        "top": (58, 54, 44, 255), "bottom": (24, 28, 32, 255),
        "accent": GOLD, "border": (16, 12, 6, 255), "text": TEXT,
    },
    "steel": {
        "top": (42, 58, 78, 255), "bottom": (16, 28, 42, 255),
        "accent": (132, 152, 178, 255), "border": (8, 14, 22, 255), "text": TEXT,
    },
    "danger": {
        "top": (112, 34, 32, 255), "bottom": (46, 14, 14, 255),
        "accent": (236, 94, 76, 255), "border": (26, 6, 6, 255), "text": TEXT,
    },
}


def _state_colors(style, state):
    spec = BUTTON_STYLES[style]
    top, bottom, accent, border = spec["top"], spec["bottom"], spec["accent"], spec["border"]
    if state == "normal":
        return top, bottom, accent, border
    if state == "hover":
        return lighten(top, 0.14), lighten(bottom, 0.10), lighten(accent, 0.18), border
    if state == "pressed":
        return darken(top, 0.22), darken(bottom, 0.10), darken(accent, 0.12), border
    if state == "disabled":
        gray = (86, 92, 100, 255)
        return mix(top, gray, 0.70), mix(bottom, gray, 0.72), mix(accent, gray, 0.75), mix(border, gray, 0.5)
    return top, bottom, accent, border


def _chamfer_line(sd, box, cut, color, width):
    pts = chamfer_points(box, cut)
    sd.line(pts + [pts[0]], fill=color, width=width, joint="curve")


def make_button(name, size, style, state, *, cut=12, ornate=False, icon_round=False):
    w, h = size
    if icon_round:
        return make_icon_button(name, size, style, state)
    top, bottom, accent, border = _state_colors(style, state)
    box = (2, 2, w - 2, h - 2)
    base_mask = chamfer_mask(size, box, cut)

    if state == "focus":
        img = Image.new("RGBA", size, (0, 0, 0, 0))
        glow = draw_layer(size, lambda sd, ss: _chamfer_line(sd, (1, 1, w - 1, h - 1), cut, with_alpha(GOLD_LIGHT, 160), 4))
        glow = glow.filter(ImageFilter.GaussianBlur(1.6))
        img.alpha_composite(glow)
        img.alpha_composite(draw_layer(size, lambda sd, ss: (_chamfer_line(sd, (1, 1, w - 1, h - 1), cut, with_alpha(GOLD_PALE, 255), 2.2))))
        # corner ticks
        def ticks(sd, ss):
            x0, y0, x1, y1 = 1, 1, w - 1, h - 1
            c = cut
            for pts in [[(x0 + c + 6, y0), (x0 + c + 22, y0)], [(x1 - c - 22, y1), (x1 - c - 6, y1)],
                        [(x0, y1 - c - 22), (x0, y1 - c - 6)], [(x1, y0 + c + 6), (x1, y0 + c + 22)]]:
                sd.line(pts, fill=GOLD_PALE, width=2.4)
        img.alpha_composite(draw_layer(size, ticks))
        return img

    grad = vertical_gradient(size, top, bottom)
    img = fill_mask(size, base_mask, grad)

    # Metallic top gloss.
    gbox = (box[0] + 5, box[1] + 4, box[2] - 5, box[1] + int((h - 4) * 0.52))
    gmask = chamfer_mask(size, gbox, max(2, cut - 4))
    gmask = ImageChops.multiply(gmask, shrink_mask(base_mask, 4))
    galpha = 92 if style == "primary" else 50
    img.alpha_composite(fill_mask(size, mask_alpha(gmask, galpha / 255.0), WHITE))

    # Hover outer glow.
    if state == "hover":
        glow = draw_layer(size, lambda sd, ss: _chamfer_line(sd, (1, 1, w - 1, h - 1), cut, with_alpha(lighten(accent, 0.25), 180), 3.5))
        glow = glow.filter(ImageFilter.GaussianBlur(2.2))
        img.alpha_composite(glow)

    # Borders.
    def borders(sd, ss):
        _chamfer_line(sd, box, cut, border, 3.5)
        _chamfer_line(sd, (box[0] + 3, box[1] + 3, box[2] - 3, box[3] - 3), max(2, cut - 1.5), accent, 2.2)
        if ornate:
            _chamfer_line(sd, (box[0] + 7, box[1] + 7, box[2] - 7, box[3] - 7), max(2, cut - 3.5), with_alpha(accent, 120), 1.2)
        # top highlight line (only the straight top edge, between chamfers)
        sd.line([(box[0] + cut + 5, box[1] + 4), (box[2] - cut - 5, box[1] + 4)], fill=with_alpha(lighten(accent, 0.35), 150), width=1.2)
        # bottom shadow line
        sd.line([(box[0] + cut + 5, box[3] - 4), (box[2] - cut - 5, box[3] - 4)], fill=with_alpha(INK, 150), width=1.6)
        # end cap notches
        sd.line([(box[0] + 9, h / 2), (box[0] + 3 + cut * 0.4, h / 2)], fill=with_alpha(accent, 150), width=1.6)
        sd.line([(box[2] - 9, h / 2), (box[2] - 3 - cut * 0.4, h / 2)], fill=with_alpha(accent, 150), width=1.6)
    img.alpha_composite(draw_layer(size, borders))

    if state == "pressed":
        # inset top shadow
        def inset(sd, ss):
            sd.line([(box[0] + cut + 4, box[1] + 6), (box[2] - cut - 4, box[1] + 6)], fill=with_alpha(INK, 150), width=3.0)
            sd.line([(box[0] + cut + 4, box[1] + 9), (box[2] - cut - 4, box[1] + 9)], fill=with_alpha(INK, 70), width=2.0)
        img.alpha_composite(draw_layer(size, inset))
        img.alpha_composite(fill_mask(size, mask_alpha(shrink_mask(base_mask, 4), 0.12), INK))
    elif state == "disabled":
        img.putalpha(img.getchannel("A").point(lambda v: int(v * 0.82)))

    return img


def make_icon_button(name, size, style, state):
    w, h = size
    top, bottom, accent, border = _state_colors(style, state)
    box = (2, 2, w - 2, h - 2)
    mask = rounded_mask(size, box, w // 2)
    if state == "focus":
        img = Image.new("RGBA", size, (0, 0, 0, 0))
        img.alpha_composite(draw_layer(size, lambda sd, ss: sd.ellipse((1, 1, w - 1, h - 1), outline=GOLD_PALE, width=2.4)))
        img.alpha_composite(draw_layer(size, lambda sd, ss: sd.arc((4, 4, w - 4, h - 4), 200, 340, fill=GOLD_PALE, width=2.0)))
        return img
    grad = vertical_gradient(size, top, bottom)
    img = fill_mask(size, mask, grad)
    # gloss
    gmask = shape_mask(size, lambda sd, ss: sd.ellipse((box[0] + 7, box[1] + 5, box[2] - 7, box[1] + h * 0.50), fill=255))
    gmask = ImageChops.multiply(gmask, shrink_mask(mask, 5))
    img.alpha_composite(fill_mask(size, mask_alpha(gmask, 0.16 if style != "primary" else 0.45), WHITE))
    if state == "hover":
        glow = draw_layer(size, lambda sd, ss: sd.ellipse((1, 1, w - 1, h - 1), outline=with_alpha(lighten(accent, 0.25), 190), width=3.5))
        img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(2.0)))

    def borders(sd, ss):
        sd.ellipse(box, outline=border, width=3.4)
        sd.ellipse((box[0] + 3, box[1] + 3, box[2] - 3, box[3] - 3), outline=accent, width=2.2)
        sd.arc((box[0] + 6, box[1] + 6, box[2] - 6, box[3] - 6), 205, 325, fill=with_alpha(lighten(accent, 0.4), 150), width=1.4)
        sd.arc((box[0] + 6, box[1] + 6, box[2] - 6, box[3] - 6), 30, 150, fill=with_alpha(INK, 150), width=1.5)
    img.alpha_composite(draw_layer(size, borders))
    if state == "pressed":
        img.alpha_composite(fill_mask(size, mask_alpha(shrink_mask(mask, 3), 0.18), INK))
    elif state == "disabled":
        img.putalpha(img.getchannel("A").point(lambda v: int(v * 0.82)))
    return img


BUTTON_SPECS = [
    # name, size, style, cut, ornate
    ("btn_play", (256, 72), "primary", 14, True),
    ("btn_levels", (192, 64), "green", 12, False),
    ("btn_upgrades", (192, 64), "amber", 12, False),
    ("btn_missions", (192, 64), "teal", 12, False),
    ("btn_shop", (192, 64), "gold_steel", 12, False),
    ("btn_settings", (192, 64), "steel", 12, False),
    ("btn_exit", (192, 64), "danger", 12, False),
    ("btn_back", (160, 56), "steel", 10, False),
    ("btn_confirm", (160, 56), "primary", 10, False),
    ("btn_cancel", (160, 56), "danger", 10, False),
]

# Generic aliases so other screens can theme by role.
BUTTON_ALIASES = {
    "btn_primary": "btn_play",
    "btn_secondary": "btn_settings",
    "btn_green": "btn_levels",
    "btn_amber": "btn_upgrades",
    "btn_danger": "btn_exit",
    "btn_small_secondary": "btn_back",
    "btn_small_primary": "btn_confirm",
    "btn_small_danger": "btn_cancel",
}

BUTTON_MARGINS = {
    "btn_play": (36, 24),
    "btn_levels": (28, 20),
    "btn_upgrades": (28, 20),
    "btn_missions": (28, 20),
    "btn_shop": (28, 20),
    "btn_settings": (28, 20),
    "btn_exit": (28, 20),
    "btn_back": (24, 18),
    "btn_confirm": (24, 18),
    "btn_cancel": (24, 18),
    "btn_icon": (20, 20),
}

STATES = ["normal", "hover", "pressed", "disabled", "focus"]


def build_buttons():
    out = {}
    # Round icon button plate (5 states).
    for state in STATES:
        img = make_button("btn_icon", (64, 64), "steel", state, icon_round=True)
        save(img, "buttons", "btn_icon_%s.png" % state)
    out["btn_icon"] = {"file": "buttons/btn_icon_%s.png", "size": [64, 64], "ninepatch": {"left": 20, "right": 20, "top": 20, "bottom": 20}, "states": STATES}

    for name, size, style, cut, ornate in BUTTON_SPECS:
        for state in STATES:
            img = make_button(name, size, style, state, cut=cut, ornate=ornate)
            save(img, "buttons", "%s_%s.png" % (name, state))
        mx, my = BUTTON_MARGINS[name]
        out[name] = {
            "file": "buttons/%s_%%s.png" % name, "size": list(size),
            "ninepatch": {"left": mx, "right": mx, "top": my, "bottom": my},
            "states": STATES, "style": style,
        }

    # Aliases (copies).
    for alias, src in BUTTON_ALIASES.items():
        for state in STATES:
            src_path = os.path.join(ASSETS, "buttons", "%s_%s.png" % (src, state))
            dst_path = os.path.join(ASSETS, "buttons", "%s_%s.png" % (alias, state))
            with open(src_path, "rb") as f:
                data = f.read()
            with open(dst_path, "wb") as f:
                f.write(data)
        mx, my = BUTTON_MARGINS[src]
        out[alias] = {
            "file": "buttons/%s_%%s.png" % alias, "size": out[src]["size"],
            "ninepatch": {"left": mx, "right": mx, "top": my, "bottom": my},
            "states": STATES, "alias_of": src,
        }
    return out
