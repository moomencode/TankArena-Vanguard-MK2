"""Second-tier UI assets: bars, level frames, HUD, mobile controls, missions,
shop cards, popups, controls and FX textures."""
from __future__ import annotations

import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps, ImageEnhance

from ui_palette import *
from ui_shapes import make_panel, make_button, BUTTON_STYLES, _state_colors
from ui_icons import layer_shape, flat_shape, ell, poly, rrect, star, stroke_line, icon_star, scale_pts, gear_shape


def _meta(path, size, ninepatch=None, **extra):
    d = {"file": path, "size": list(size)}
    if ninepatch:
        d["ninepatch"] = ninepatch
    d.update(extra)
    return d


def _copy(src_abs, *dest_parts):
    path = os.path.join(ASSETS, *dest_parts)
    ensure_dir(os.path.dirname(path))
    with open(src_abs, "rb") as f:
        data = f.read()
    with open(path, "wb") as f:
        f.write(data)
    return path


def _resized(name, size):
    img = Image.open(os.path.join(ASSETS, "icons", name + ".png")).convert("RGBA")
    return img.resize(size, Image.Resampling.LANCZOS)


# ---------------------------------------------------------------------------
# Bars
# ---------------------------------------------------------------------------

def make_bar_pair(folder, prefix, *, top, bottom, border, bg_top, bg_bottom, bg_border,
                  size=(256, 16), margin_x=10, margin_y=4, radius=7, fill_inset=2):
    w, h = size
    # --- background groove
    mask = rounded_mask((w, h), (0, 0, w, h), radius)
    bg = fill_mask((w, h), mask, vertical_gradient((w, h), bg_top, bg_bottom))
    # top inner shadow
    sh = rounded_mask((w, h), (2, 2, w - 2, max(3, int(h * 0.45))), max(2, radius - 2))
    bg.alpha_composite(fill_mask((w, h), mask_alpha(sh, 0.35), INK))
    bg.alpha_composite(draw_layer((w, h), lambda sd, ss: sd.rounded_rectangle((0.8, 0.8, w - 0.8, h - 0.8), radius, outline=bg_border, width=2.0)))
    bg.alpha_composite(draw_layer((w, h), lambda sd, ss: sd.line([(radius, 1.8), (w - radius, 1.8)], fill=with_alpha(WHITE, 40), width=1.0)))
    save(bg, folder, prefix + "_bg.png")

    # --- fill (2px transparent inset so the groove border stays visible)
    fi = fill_inset
    fmask = rounded_mask((w, h), (fi, fi, w - fi, h - fi), max(2, radius - 1))
    fill = fill_mask((w, h), fmask, vertical_gradient((w, h), top, bottom))
    # gloss
    gh = max(fi + 3, int(h * 0.48))
    gmask = rounded_mask((w, h), (fi + 2, fi + 1, w - fi - 2, gh), max(2, radius - 3))
    gmask = ImageChops.multiply(gmask, shrink_mask(fmask, 1))
    fill.alpha_composite(fill_mask((w, h), mask_alpha(gmask, 0.28), WHITE))
    fill.alpha_composite(draw_layer((w, h), lambda sd, ss: sd.rounded_rectangle((fi, fi, w - fi, h - fi), max(2, radius - 1), outline=border, width=1.2)))
    save(fill, folder, prefix + "_fill.png")
    margins = {"left": margin_x, "right": margin_x, "top": margin_y, "bottom": margin_y}
    return {
        prefix + "_bg": _meta(f"{folder}/{prefix}_bg.png", size, margins, kind="bar_bg"),
        prefix + "_fill": _meta(f"{folder}/{prefix}_fill.png", size, margins, kind="bar_fill"),
    }


def build_bars():
    out = {}
    out.update(make_bar_pair("levels", "progress_bar", top=(255, 216, 122, 255), bottom=(196, 126, 38, 255), border=(96, 58, 14, 255), bg_top=(18, 28, 44, 255), bg_bottom=(6, 10, 18, 255), bg_border=(96, 74, 42, 255)))
    out.update(make_bar_pair("levels", "xp_bar", top=(158, 236, 178, 255), bottom=(38, 138, 82, 255), border=(12, 52, 30, 255), bg_top=(14, 26, 34, 255), bg_bottom=(6, 10, 16, 255), bg_border=(54, 96, 88, 255)))
    out.update(make_bar_pair("hud", "health_bar", top=(255, 122, 102, 255), bottom=(158, 28, 28, 255), border=(72, 10, 10, 255), bg_top=(28, 14, 16, 255), bg_bottom=(8, 6, 10, 255), bg_border=(96, 42, 42, 255)))
    out.update(make_bar_pair("hud", "armor_bar", top=(136, 206, 255, 255), bottom=(36, 96, 180, 255), border=(12, 40, 84, 255), bg_top=(14, 20, 34, 255), bg_bottom=(6, 8, 14, 255), bg_border=(44, 68, 104, 255)))
    out.update(make_bar_pair("missions", "mission_progress", top=(158, 236, 178, 255), bottom=(38, 138, 82, 255), border=(12, 52, 30, 255), bg_top=(14, 26, 34, 255), bg_bottom=(6, 10, 16, 255), bg_border=(54, 96, 88, 255)))
    out.update(make_bar_pair("shop", "upgrade_progress", top=(255, 216, 122, 255), bottom=(196, 126, 38, 255), border=(96, 58, 14, 255), bg_top=(18, 28, 44, 255), bg_bottom=(6, 10, 18, 255), bg_border=(96, 74, 42, 255)))
    out.update(make_bar_pair("controls", "slider", top=(255, 216, 122, 255), bottom=(196, 126, 38, 255), border=(96, 58, 14, 255), bg_top=(16, 26, 40, 255), bg_bottom=(6, 10, 18, 255), bg_border=(86, 70, 46, 255), size=(192, 16), radius=8, fill_inset=2))
    return out


# ---------------------------------------------------------------------------
# Levels
# ---------------------------------------------------------------------------

def _level_badge():
    size = (128, 128)
    outer = [(64, 6), (112, 32), (112, 94), (64, 122), (16, 94), (16, 32)]
    inner = scale_pts(outer, 0.80, (64, 64))
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    img.alpha_composite(layer_shape(poly(outer), ((255, 222, 130, 255), (166, 100, 24, 255)), outline_px=4))
    img.alpha_composite(layer_shape(poly(inner), ((30, 52, 80, 255), (8, 14, 24, 255)), outline=(58, 36, 10, 255), outline_px=2))
    # subtle top highlight inside
    img.alpha_composite(flat_shape(poly([(64, 22), (98, 40), (88, 46), (64, 33), (40, 46), (30, 40)]), with_alpha(GOLD_LIGHT, 150)))
    # small side gems
    for x in (31, 97):
        img.alpha_composite(flat_shape(star(x, 64, 5, 2.2, 4, 0), GOLD_LIGHT))
    save(img, "levels", "level_badge.png")
    small = img.resize((64, 64), Image.Resampling.LANCZOS)
    save(small, "levels", "level_badge_small.png")
    return {
        "level_badge": _meta("levels/level_badge.png", size, kind="badge"),
        "level_badge_small": _meta("levels/level_badge_small.png", (64, 64), kind="badge"),
    }


def _stars():
    full = _resized("icon_star", (64, 64))
    empty = _resized("icon_star_empty", (64, 64))
    half = empty.copy()
    mask = Image.new("L", (64, 64), 0)
    ImageDraw.Draw(mask).rectangle([0, 0, 31, 64], fill=255)
    gold_a = ImageChops.multiply(full.getchannel("A"), mask)
    half.alpha_composite(Image.composite(full, Image.new("RGBA", (64, 64), (0, 0, 0, 0)), mask))
    # simpler: paste left half of full over empty
    half = empty.copy()
    half.paste(full.crop((0, 0, 32, 64)), (0, 0), full.crop((0, 0, 32, 64)).getchannel("A"))
    save(full, "levels", "star_full.png")
    save(empty, "levels", "star_empty.png")
    save(half, "levels", "star_half.png")
    return {
        "star_full": _meta("levels/star_full.png", (64, 64), kind="icon"),
        "star_empty": _meta("levels/star_empty.png", (64, 64), kind="icon"),
        "star_half": _meta("levels/star_half.png", (64, 64), kind="icon"),
    }


def _level_frames():
    out = {}
    out["level_frame_locked"] = make_panel("level_frame_locked", (192, 192), 32, 32, radius=16, top=(26, 32, 44, 255), bottom=(12, 16, 24, 255), accent=(98, 110, 128, 255), accent_light=(166, 178, 196, 255), corner_len=20, folder="levels")
    out["level_frame_unlocked"] = make_panel("level_frame_unlocked", (192, 192), 32, 32, radius=16, top=(22, 38, 58, 255), bottom=(8, 14, 24, 255), accent=GOLD, corner_len=20, folder="levels")
    out["level_frame_completed"] = make_panel("level_frame_completed", (192, 192), 32, 32, radius=16, top=(20, 42, 34, 255), bottom=(8, 16, 14, 255), accent=GOLD, accent_light=GOLD_LIGHT, corner_len=20, top_stripe=with_alpha(GREEN_LIGHT, 200), folder="levels")
    out["level_selection_frame"] = make_panel("level_selection_frame", (192, 192), 32, 32, radius=16, top=(30, 52, 78, 255), bottom=(10, 18, 30, 255), accent=GOLD_PALE, accent_light=WHITE, outer=GOLD_DARK, corner_len=22, folder="levels")
    for k, v in out.items():
        v["file"] = "levels/" + k + ".png"
    return out


def build_levels():
    out = {}
    out.update(_level_badge())
    out.update(_stars())
    out.update(_level_frames())
    return out


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

def build_hud():
    out = {}
    # Portrait
    size = (128, 128)
    bg = Image.new("RGBA", size, (0, 0, 0, 0))
    ring = shape_mask(size, ell((8, 8, 120, 120)), 4)
    grad = vertical_gradient(size, (34, 64, 58, 255), (8, 16, 24, 255))
    bg.alpha_composite(fill_mask(size, ring, grad))
    glow = radial_glow(size, (64, 62), 54, 54, (255, 210, 110), 70, 2.0)
    bg.alpha_composite(Image.composite(glow, Image.new("RGBA", size, (0, 0, 0, 0)), ring))
    tank = _resized("icon_tank", (100, 100))
    bg.alpha_composite(tank, (14, 16))
    save(bg, "hud", "player_portrait.png")
    # Frame
    fr = Image.new("RGBA", size, (0, 0, 0, 0))
    fmask = shape_mask(size, lambda sd, ss: (sd.ellipse((4, 4, 124, 124), outline=255, width=9), sd.ellipse((12, 12, 116, 116), outline=255, width=3)), 4)
    fr.alpha_composite(fill_mask(size, fmask, vertical_gradient(size, (255, 222, 130, 255), (150, 92, 24, 255))))
    fr.alpha_composite(flat_shape(ell((20, 14, 108, 58), True, 3), with_alpha(WHITE, 90), alpha=0.8))
    save(fr, "hud", "player_portrait_frame.png")
    out["player_portrait"] = _meta("hud/player_portrait.png", size, kind="portrait")
    out["player_portrait_frame"] = _meta("hud/player_portrait_frame.png", size, kind="frame")

    # Panels
    for name, kw in {
        "ammo_panel": dict(top=(20, 34, 52, 255), bottom=(8, 14, 24, 255), accent=GOLD, corner_len=14),
        "weapon_panel": dict(top=(18, 30, 46, 255), bottom=(8, 14, 24, 255), accent=STEEL_LIGHT, accent_light=STEEL_PALE, corner_len=14),
        "currency_display": dict(top=(22, 34, 48, 255), bottom=(8, 14, 24, 255), accent=GOLD, corner_len=12),
    }.items():
        m = make_panel(name, (192, 64), 24, 20, radius=14, rivets=True, folder="hud", **kw)
        m["file"] = "hud/" + name + ".png"
        out[name] = m

    # Minimap frame (fixed 192x192 with translucent center + grid)
    size = (192, 192)
    panel = make_panel("minimap_frame", size, 28, 28, radius=16, top=(10, 18, 30, 235), bottom=(5, 9, 16, 240), accent=GOLD, corner_len=20, rivets=False, box_inset=2, folder="hud")
    img = Image.open(os.path.join(ASSETS, "hud", "minimap_frame.png")).convert("RGBA")
    # grid lines inside
    grid = Image.new("RGBA", size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(grid)
    for i in range(1, 6):
        p = 28 + i * 22.6
        gd.line([(p, 26), (p, 166)], fill=with_alpha(GOLD, 34), width=1)
        gd.line([(26, p), (166, p)], fill=with_alpha(GOLD, 34), width=1)
    # north marker
    gd.polygon([(96, 12), (106, 28), (86, 28)], fill=GOLD_LIGHT)
    img.alpha_composite(grid)
    save(img, "hud", "minimap_frame.png")
    out["minimap_frame"] = _meta("hud/minimap_frame.png", size, {"left": 28, "right": 28, "top": 28, "bottom": 28}, kind="panel")

    # Pause button
    for state in ("normal", "pressed"):
        img = make_button("pause_button", (96, 96), "steel", state, icon_round=True)
        img.alpha_composite(_resized("icon_pause", (46, 46)), (25, 25))
        save(img, "hud", "pause_button_%s.png" % state)
    out["pause_button"] = _meta("hud/pause_button_%s.png", (96, 96), {"left": 28, "right": 28, "top": 28, "bottom": 28}, states=["normal", "pressed"])
    return out


# ---------------------------------------------------------------------------
# Mobile controls
# ---------------------------------------------------------------------------

def build_mobile():
    out = {}
    # Joystick base 256
    size = (256, 256)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    outer = shape_mask(size, ell((6, 6, 250, 250)), 3)
    img.alpha_composite(fill_mask(size, outer, vertical_gradient(size, (64, 82, 104, 235), (18, 28, 42, 235))))
    inner = shape_mask(size, ell((38, 38, 218, 218)), 3)
    img.alpha_composite(fill_mask(size, inner, vertical_gradient(size, (10, 18, 30, 190), (24, 40, 60, 210))))
    # radial glow
    glow = radial_glow(size, (128, 128), 104, 104, (120, 180, 240), 46, 2.2)
    img.alpha_composite(Image.composite(glow, Image.new("RGBA", size, (0, 0, 0, 0)), outer))
    # rings
    for box, col, w in [((6, 6, 250, 250), (8, 14, 22, 255), 6), ((12, 12, 244, 244), with_alpha(GOLD, 220), 5), ((38, 38, 218, 218), with_alpha(GOLD_LIGHT, 150), 2.5), ((120, 120, 136, 136), with_alpha(STEEL_LIGHT, 150), 2)]:
        img.alpha_composite(draw_layer(size, lambda sd, ss, box=box, col=col, w=w: sd.ellipse(box, outline=col, width=w)))
    # directional arrows
    def arrows(sd, ss):
        for a in (0, 90, 180, 270):
            rad = math.radians(a)
            cx, cy = 128 + math.cos(rad) * 92, 128 + math.sin(rad) * 92
            tx, ty = -math.sin(rad), math.cos(rad)
            rx, ry = math.cos(rad), math.sin(rad)
            tip = (cx + rx * 14, cy + ry * 14)
            b1 = (cx - rx * 8 + tx * 11, cy - ry * 8 + ty * 11)
            b2 = (cx - rx * 8 - tx * 11, cy - ry * 8 - ty * 11)
            sd.polygon([tip, b1, b2], fill=with_alpha(GOLD_LIGHT, 190))
    img.alpha_composite(draw_layer(size, arrows))
    save(img, "mobile_controls", "joystick_base.png")
    out["joystick_base"] = _meta("mobile_controls/joystick_base.png", size, kind="control")

    # Joystick thumb 128
    size = (128, 128)
    th = Image.new("RGBA", size, (0, 0, 0, 0))
    th.alpha_composite(layer_shape(ell((6, 6, 122, 122)), ((255, 224, 136, 255), (164, 98, 24, 255)), outline_px=4))
    th.alpha_composite(layer_shape(ell((22, 22, 106, 106)), ((56, 82, 112, 255), (14, 26, 44, 255)), outline=(54, 34, 10, 255), outline_px=2))
    th.alpha_composite(layer_shape(ell((46, 46, 82, 82)), ((255, 226, 132, 255), (170, 104, 28, 255)), outline=(60, 36, 10, 255), outline_px=2))
    th.alpha_composite(flat_shape(ell((26, 18, 82, 52), True, 3), with_alpha(WHITE, 90), alpha=0.8))
    save(th, "mobile_controls", "joystick_thumb.png")
    out["joystick_thumb"] = _meta("mobile_controls/joystick_thumb.png", size, kind="control")

    specs = [
        ("btn_fire", 160, "danger", "icon_target", 86, ["normal", "pressed"]),
        ("btn_weapon_switch", 128, "amber", "icon_weapon", 66, ["normal", "pressed"]),
        ("btn_skill", 128, "teal", "icon_energy", 66, ["normal", "pressed"]),
    ]
    for name, sz, style, icon, isz, states in specs:
        for st in states:
            img = make_button(name, (sz, sz), style, st, icon_round=True)
            ic = _resized(icon, (isz, isz))
            off = (sz - isz) // 2
            img.alpha_composite(ic, (off, off))
            save(img, "mobile_controls", "%s_%s.png" % (name, st))
        out[name] = _meta("mobile_controls/%s_%%s.png" % name, (sz, sz), {"left": sz // 4, "right": sz // 4, "top": sz // 4, "bottom": sz // 4}, states=states)
    return out


# ---------------------------------------------------------------------------
# Missions + achievements
# ---------------------------------------------------------------------------

def _achievement_badge():
    size = (128, 128)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    # ribbon tails
    img.alpha_composite(layer_shape(poly([(34, 82), (54, 94), (46, 122), (34, 112), (22, 122), (18, 92)]), ((236, 78, 68, 255), (120, 22, 22, 255)), outline_px=3))
    img.alpha_composite(layer_shape(poly([(94, 82), (74, 94), (82, 122), (94, 112), (106, 122), (110, 92)]), ((90, 156, 230, 255), (28, 66, 130, 255)), outline_px=3))
    # badge
    hexp = [(64, 4), (112, 30), (112, 86), (64, 112), (16, 86), (16, 30)]
    img.alpha_composite(layer_shape(poly(hexp), ((255, 224, 136, 255), (160, 96, 24, 255)), outline_px=4))
    inner = scale_pts(hexp, 0.80, (64, 58))
    img.alpha_composite(layer_shape(poly(inner), ((44, 72, 104, 255), (12, 24, 42, 255)), outline=(56, 34, 10, 255), outline_px=2))
    img.alpha_composite(layer_shape(star(64, 58, 25, 11), ((255, 240, 176, 255), (206, 140, 44, 255)), outline=(70, 42, 10, 255), outline_px=2, highlight=False))
    save(img, "missions", "achievement_badge.png")
    return _meta("missions/achievement_badge.png", size, kind="badge")


def _mission_completed():
    size = (64, 64)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    img.alpha_composite(layer_shape(ell((4, 4, 60, 60)), ((255, 226, 136, 255), (164, 98, 24, 255)), outline_px=3))
    img.alpha_composite(layer_shape(ell((13, 13, 51, 51)), ((40, 84, 52, 255), (16, 48, 30, 255)), outline=(44, 28, 8, 255), outline_px=2))
    check = [(20, 35), (26, 29), (32, 37), (46, 22), (52, 28), (32, 47)]
    img.alpha_composite(layer_shape(poly(check), ((170, 240, 170, 255), (60, 160, 84, 255)), outline=(8, 30, 16, 255), outline_px=1.5, highlight=False))
    save(img, "missions", "mission_completed.png")
    return _meta("missions/mission_completed.png", size, kind="icon")


def build_missions():
    out = {}
    for name, kw in {
        "mission_card": dict(top=(18, 34, 52, 255), bottom=(8, 14, 24, 255), accent=GOLD, corner_len=20),
        "mission_reward_panel": dict(top=(20, 42, 36, 255), bottom=(8, 16, 14, 255), accent=GOLD, accent_light=GOLD_LIGHT, corner_len=20, top_stripe=with_alpha(GREEN_LIGHT, 190)),
    }.items():
        out[name] = make_panel(name, (256, 128), 28, 28, radius=16, folder="missions", **kw)
    out.update(make_bar_pair("missions", "achievement_progress", top=(255, 216, 122, 255), bottom=(196, 126, 38, 255), border=(96, 58, 14, 255), bg_top=(18, 28, 44, 255), bg_bottom=(6, 10, 18, 255), bg_border=(96, 74, 42, 255)))
    out["achievement_badge"] = _achievement_badge()
    out["mission_completed"] = _mission_completed()
    out["reward_notification"] = make_panel("reward_notification", (256, 96), 26, 22, radius=14, top=(42, 34, 18, 255), bottom=(14, 12, 8, 255), accent=GOLD, corner_len=16, folder="missions")
    return out


# ---------------------------------------------------------------------------
# Shop + upgrades
# ---------------------------------------------------------------------------

def build_shop():
    out = {}
    cards = {
        "shop_item_card": (STEEL_LIGHT, (20, 34, 52, 255), (8, 14, 24, 255)),
        "coin_purchase_card": (GOLD, (36, 34, 24, 255), (12, 12, 10, 255)),
        "gem_purchase_card": (TEAL_LIGHT, (18, 40, 48, 255), (8, 16, 22, 255)),
        "tank_upgrade_card": (GREEN_LIGHT, (20, 40, 32, 255), (8, 16, 14, 255)),
        "weapon_upgrade_card": (GOLD, (40, 32, 18, 255), (14, 12, 8, 255)),
        "armor_upgrade_card": (BLUE_LIGHT, (18, 32, 54, 255), (8, 12, 22, 255)),
    }
    for name, (accent, top, bottom) in cards.items():
        m = make_panel(name, (192, 256), 32, 32, radius=16, top=top, bottom=bottom, accent=accent, accent_light=lighten(accent, 0.35), corner_len=20, folder="shop")
        out[name] = m

    for name, style in (("buy_button", "primary"), ("upgrade_button", "green")):
        for st in ("normal", "hover", "pressed", "disabled", "focus"):
            img = make_button(name, (160, 56), style, st, cut=10)
            save(img, "shop", "%s_%s.png" % (name, st))
        mx, my = 24, 18
        out[name] = _meta("shop/%s_%%s.png" % name, (160, 56), {"left": mx, "right": mx, "top": my, "bottom": my}, states=["normal", "hover", "pressed", "disabled", "focus"])

    out["insufficient_currency_popup"] = make_panel("insufficient_currency_popup", (256, 192), 48, 52, radius=18, top=(28, 24, 28, 255), bottom=(10, 10, 14, 255), accent=RED_LIGHT, accent_light=(255, 170, 160, 255), header_h=38, header_top=(150, 44, 38, 255), header_bottom=(58, 14, 14, 255), corner_len=24, folder="shop")
    return out


# ---------------------------------------------------------------------------
# Popups
# ---------------------------------------------------------------------------

def build_popups():
    out = {}
    specs = {
        "victory_popup": dict(size=(256, 256), accent=GOLD, top=(24, 36, 44, 255), bottom=(8, 13, 20, 255), header_top=(150, 106, 38, 255), header_bottom=(58, 40, 14, 255), header_h=42, margin_y=56),
        "defeat_popup": dict(size=(256, 256), accent=RED_LIGHT, top=(34, 22, 24, 255), bottom=(10, 8, 10, 255), header_top=(150, 44, 38, 255), header_bottom=(58, 14, 14, 255), header_h=42, margin_y=56),
        "reward_popup": dict(size=(256, 256), accent=GOLD, top=(18, 36, 38, 255), bottom=(8, 14, 16, 255), header_top=(160, 112, 40, 255), header_bottom=(64, 44, 16, 255), header_h=42, margin_y=56),
        "level_up_popup": dict(size=(256, 256), accent=BLUE_LIGHT, top=(18, 30, 52, 255), bottom=(8, 12, 22, 255), header_top=(64, 112, 178, 255), header_bottom=(20, 44, 84, 255), header_h=42, margin_y=56),
        "mission_complete_popup": dict(size=(256, 256), accent=GREEN_LIGHT, top=(16, 34, 26, 255), bottom=(8, 14, 12, 255), header_top=(54, 116, 68, 255), header_bottom=(18, 46, 28, 255), header_h=42, margin_y=56),
        "confirm_exit_popup": dict(size=(256, 256), accent=RED_LIGHT, top=(26, 28, 36, 255), bottom=(10, 12, 18, 255), header_top=(140, 42, 36, 255), header_bottom=(54, 14, 14, 255), header_h=42, margin_y=56),
        "pause_dialog": dict(size=(256, 256), accent=STEEL_LIGHT, top=(20, 30, 46, 255), bottom=(8, 12, 20, 255), header_top=(78, 98, 126, 255), header_bottom=(26, 38, 58, 255), header_h=42, margin_y=56),
        "notification_popup": dict(size=(256, 192), accent=GOLD, top=(22, 32, 46, 255), bottom=(8, 13, 20, 255), header_top=(150, 106, 38, 255), header_bottom=(58, 40, 14, 255), header_h=38, margin_y=52),
    }
    for name, s in specs.items():
        m = make_panel(name, s["size"], 48, s["margin_y"], radius=18, top=s["top"], bottom=s["bottom"], accent=s["accent"], accent_light=lighten(s["accent"], 0.35), header_h=s["header_h"], header_top=s["header_top"], header_bottom=s["header_bottom"], corner_len=26 if s["size"][1] >= 256 else 20, folder="popups")
        out[name] = m
    return out


# ---------------------------------------------------------------------------
# Controls (settings)
# ---------------------------------------------------------------------------

def _slider_grabber(highlight=False):
    size = (32, 32)
    top = (255, 236, 156, 255) if highlight else (255, 212, 116, 255)
    bot = (206, 142, 44, 255) if highlight else (176, 104, 28, 255)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    img.alpha_composite(layer_shape(ell((4, 4, 28, 28)), (top, bot), outline=(52, 30, 8, 255), outline_px=3))
    img.alpha_composite(flat_shape(ell((10, 8, 22, 18), True, 2), with_alpha(WHITE, 120), alpha=0.85))
    return img


def _checkbox(checked):
    size = (32, 32)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    img.alpha_composite(layer_shape(rrect((4, 4, 28, 28), 6), ((255, 224, 136, 255), (176, 106, 28, 255)) if checked else ((34, 48, 66, 255), (14, 22, 34, 255)), outline_px=3))
    if checked:
        check = [(9, 17), (13, 13), (16, 17), (23, 9), (27, 13), (16, 24)]
        img.alpha_composite(layer_shape(poly(check), ((22, 52, 32, 255), (10, 28, 18, 255)), outline=None, outline_px=0, highlight=False))
    return img


def _toggle(on):
    size = (64, 32)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    track = rrect((3, 5, 61, 27), 11)
    img.alpha_composite(layer_shape(track, ((112, 190, 120, 255), (30, 92, 52, 255)) if on else ((72, 86, 106, 255), (24, 34, 48, 255)), outline_px=3))
    cx = 44 if on else 20
    img.alpha_composite(layer_shape(ell((cx - 10, 6, cx + 10, 26)), ((255, 230, 146, 255), (178, 108, 30, 255)), outline=(48, 28, 8, 255), outline_px=3))
    img.alpha_composite(flat_shape(ell((cx - 6, 9, cx + 2, 17), True, 2), with_alpha(WHITE, 120), alpha=0.8))
    return img


def build_controls():
    out = {}
    save(_slider_grabber(False), "controls", "slider_grabber.png")
    save(_slider_grabber(True), "controls", "slider_grabber_highlight.png")
    save(_checkbox(True), "controls", "checkbox_checked.png")
    save(_checkbox(False), "controls", "checkbox_unchecked.png")
    save(_toggle(True), "controls", "toggle_on.png")
    save(_toggle(False), "controls", "toggle_off.png")
    out["slider_grabber"] = _meta("controls/slider_grabber.png", (32, 32), kind="icon")
    out["slider_grabber_highlight"] = _meta("controls/slider_grabber_highlight.png", (32, 32), kind="icon")
    out["checkbox_checked"] = _meta("controls/checkbox_checked.png", (32, 32), kind="icon")
    out["checkbox_unchecked"] = _meta("controls/checkbox_unchecked.png", (32, 32), kind="icon")
    out["toggle_on"] = _meta("controls/toggle_on.png", (64, 32), kind="icon")
    out["toggle_off"] = _meta("controls/toggle_off.png", (64, 32), kind="icon")
    return out


# ---------------------------------------------------------------------------
# FX
# ---------------------------------------------------------------------------

def build_fx():
    out = {}
    save(radial_glow((16, 16), (8, 8), 8, 8, (255, 214, 120), 255, 2.2), "fx", "particle_gold.png")
    save(radial_glow((128, 128), (64, 64), 62, 62, (255, 206, 104), 255, 2.2), "fx", "glow_gold.png")
    save(radial_glow((128, 128), (64, 64), 62, 62, (255, 90, 72), 220, 2.2), "fx", "glow_red.png")
    save(radial_glow((128, 128), (64, 64), 62, 62, (110, 180, 255), 210, 2.2), "fx", "glow_blue.png")
    out["particle_gold"] = _meta("fx/particle_gold.png", (16, 16), kind="fx")
    out["glow_gold"] = _meta("fx/glow_gold.png", (128, 128), kind="fx")
    out["glow_red"] = _meta("fx/glow_red.png", (128, 128), kind="fx")
    out["glow_blue"] = _meta("fx/glow_blue.png", (128, 128), kind="fx")

    # Vignette overlay designed for the 960x540 base viewport.
    w, h = 960, 540
    vig = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = vig.load()
    for y in range(h):
        ny = (y - h / 2.0) / (h / 2.0)
        for x in range(w):
            nx = (x - w / 2.0) / (w / 2.0)
            d = math.sqrt((nx * 0.92) ** 2 + (ny * 0.98) ** 2)
            a = 0.0
            if d > 0.55:
                t = min(1.0, (d - 0.55) / 0.75)
                a = smooth(t) * 150.0
            # top and bottom cinematic fade
            top = max(0.0, 1.0 - y / 120.0)
            bot = max(0.0, (y - 380.0) / 160.0)
            a = max(a, smooth(top) * 130.0, smooth(min(1.0, bot)) * 170.0)
            if a > 0:
                px[x, y] = (4, 8, 14, int(a))
    save(vig, "fx", "vignette.png")
    out["vignette"] = _meta("fx/vignette.png", (w, h), kind="overlay")
    return out


# ---------------------------------------------------------------------------
# Backgrounds (reference main-menu art + graded variants)
# ---------------------------------------------------------------------------

def _grade(src, tint, brightness, saturation, blur=0.0, top_fade=0.75, bottom_fade=0.85):
    img = src.convert("RGB")
    if blur > 0:
        img = img.filter(ImageFilter.GaussianBlur(blur))
    gray = ImageOps.grayscale(img)
    gray_rgb = Image.merge("RGB", (gray, gray, gray))
    img = Image.blend(img, gray_rgb, 1.0 - saturation)
    img = ImageChops.multiply(img, Image.new("RGB", img.size, tint))
    img = ImageEnhance.Brightness(img).enhance(brightness)
    out = img.convert("RGBA")
    # baked cinematic fade top/bottom
    w, h = out.size
    fade = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = fade.load()
    for y in range(h):
        a = 0.0
        if y < h * 0.22:
            a = (1.0 - y / (h * 0.22)) * top_fade
        elif y > h * 0.78:
            a = ((y - h * 0.78) / (h * 0.22)) * bottom_fade
        if a > 0:
            for x in range(w):
                px[x, y] = (4, 8, 14, int(a * 255))
    out.alpha_composite(fade)
    return out


def _load_reference_main(refs_path):
    """Loads the reference main-menu background from a folder or the design zip."""
    if os.path.isdir(refs_path):
        p = os.path.join(refs_path, "backgrounds", "01_Main_Menu_Background_No_UI.png")
        return Image.open(p).convert("RGBA")
    import io
    import zipfile
    with zipfile.ZipFile(refs_path) as z:
        name = None
        for n in z.namelist():
            if n.endswith("01_Main_Menu_Background_No_UI.png"):
                name = n
                break
        if name is None:
            raise FileNotFoundError("01_Main_Menu_Background_No_UI.png not in " + refs_path)
        return Image.open(io.BytesIO(z.read(name))).convert("RGBA")


def build_backgrounds(refs_path):
    out = {}
    try:
        main = _load_reference_main(refs_path)
    except Exception as exc:  # pragma: no cover - only when reference pack is missing
        fallback = os.path.join(ASSETS, "backgrounds", "main_menu_background.png")
        if not os.path.exists(fallback):
            raise
        print("[warn] reference pack unavailable (%s); keeping existing main_menu_background.png" % exc)
        main = Image.open(fallback).convert("RGBA")
    save(main, "backgrounds", "main_menu_background.png")
    out["main_menu_background"] = _meta("backgrounds/main_menu_background.png", main.size, kind="background", source="reference_pack/backgrounds/01_Main_Menu_Background_No_UI.png")

    for name, tint, br, sat, blur in [
        ("levels_background.png", (150, 205, 190), 0.62, 0.55, 0.6),
        ("upgrade_background.png", (170, 172, 214), 0.55, 0.45, 0.8),
        ("shop_background.png", (206, 194, 154), 0.58, 0.50, 0.8),
    ]:
        graded = _grade(main, tint, br, sat, blur)
        save(graded, "backgrounds", name)
        out[name.replace(".png", "")] = _meta("backgrounds/" + name, graded.size, kind="background", source="derived_from_main_menu_background")
    return out
