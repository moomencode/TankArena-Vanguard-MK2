"""Deterministic generator for the Tank Arena Premium Military UI kit.

Usage (from TankArena/):
    python ui/tools/build_ui_assets.py [--refs <folder-or-zip>] [--sheets-only]

Outputs:
    ui/assets/*                    PNG asset library (separate, transparent PNGs)
    ui/assets/_previews/*.png      Contact sheets for visual QA
    ui/asset_manifest.json         Full machine-readable manifest
"""
from __future__ import annotations

import argparse
import datetime
import json
import os
import sys
import time
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from PIL import Image  # noqa: E402

from ui_palette import ASSETS, PALETTE, PROJECT, REF_BG, ensure_dir, save  # noqa: E402
from ui_shapes import build_panels, build_buttons  # noqa: E402
from ui_icons import build_icons  # noqa: E402
from ui_widgets import (  # noqa: E402
    build_bars, build_levels, build_hud, build_mobile, build_missions, build_shop,
    build_popups, build_controls, build_fx, build_backgrounds,
)
from ui_logo import build_logo, build_emblems  # noqa: E402
from ui_preview import contact_sheet  # noqa: E402

PREVIEWS = os.path.join(ASSETS, "_previews")


def _abs(rel):
    return os.path.join(ASSETS, *rel.split("/"))


def _mk_sheets(cats):
    def paths(folder, names):
        return [(os.path.join(ASSETS, folder, n + ".png"), n) for n in names if os.path.exists(os.path.join(ASSETS, folder, n + ".png"))]

    sheets = []

    # 1. Backgrounds + brand
    items = [
        (_abs("backgrounds/main_menu_background.png"), "main_menu_background"),
        (_abs("backgrounds/levels_background.png"), "levels_background"),
        (_abs("backgrounds/upgrade_background.png"), "upgrade_background"),
        (_abs("backgrounds/shop_background.png"), "shop_background"),
        (_abs("main_menu/game_logo.png"), "game_logo (brand)"),
        (_abs("main_menu/emblem_faction_banner.png"), "emblem_faction_banner"),
        (_abs("main_menu/emblem_campaign_shield.png"), "emblem_campaign_shield"),
    ]
    sheets.append(contact_sheet(items, os.path.join(PREVIEWS, "01_backgrounds_brand.png"),
                                title="Tank Arena UI - Backgrounds & Brand", cols=3, cell=(420, 270), thumb=(390, 210)))

    # 2. Panels
    names = ["panel_main", "panel_small", "panel_large", "panel_title", "panel_popup", "panel_confirmation",
             "panel_card", "panel_tooltip", "player_profile_frame", "currency_panel", "level_progress_panel",
             "avatar_frame", "divider_gold"]
    items = paths("panels", names)
    sheets.append(contact_sheet(items, os.path.join(PREVIEWS, "02_panels.png"),
                                title="Tank Arena UI - Panels (nine-patch)", cols=5, cell=(280, 250), thumb=(250, 190)))

    # 3. Buttons
    items = []
    for n in ["btn_play", "btn_levels", "btn_upgrades", "btn_missions", "btn_shop", "btn_settings", "btn_exit",
              "btn_back", "btn_confirm", "btn_cancel", "btn_icon"]:
        for st in ["normal", "hover", "pressed", "disabled", "focus"]:
            p = os.path.join(ASSETS, "buttons", f"{n}_{st}.png")
            if os.path.exists(p):
                items.append((p, f"{n}_{st}"))
    sheets.append(contact_sheet(items, os.path.join(PREVIEWS, "03_buttons.png"),
                                title="Tank Arena UI - Button states", cols=5, cell=(310, 150), thumb=(280, 100), label_size=12))

    # 4. Icons (two sheets)
    icon_names = [n for n, _ in __import__("ui_icons").ICON_BUILDERS]
    icon_items = paths("icons", icon_names)
    half = (len(icon_items) + 1) // 2
    sheets.append(contact_sheet(icon_items[:half], os.path.join(PREVIEWS, "04_icons_a.png"),
                                title="Tank Arena UI - Icons A", cols=7, cell=(200, 190), thumb=(128, 118), label_size=13))
    sheets.append(contact_sheet(icon_items[half:], os.path.join(PREVIEWS, "05_icons_b.png"),
                                title="Tank Arena UI - Icons B", cols=7, cell=(200, 190), thumb=(128, 118), label_size=13))

    # 5. Bars, levels, HUD
    items = []
    for folder, n in [
        ("levels", "progress_bar_bg"), ("levels", "progress_bar_fill"), ("levels", "xp_bar_bg"), ("levels", "xp_bar_fill"),
        ("hud", "health_bar_bg"), ("hud", "health_bar_fill"), ("hud", "armor_bar_bg"), ("hud", "armor_bar_fill"),
        ("missions", "mission_progress_bg"), ("missions", "mission_progress_fill"), ("shop", "upgrade_progress_bg"), ("shop", "upgrade_progress_fill"),
        ("levels", "level_badge"), ("levels", "level_badge_small"), ("levels", "star_full"), ("levels", "star_empty"), ("levels", "star_half"),
        ("levels", "level_frame_locked"), ("levels", "level_frame_unlocked"), ("levels", "level_frame_completed"), ("levels", "level_selection_frame"),
        ("hud", "player_portrait"), ("hud", "player_portrait_frame"), ("hud", "ammo_panel"), ("hud", "weapon_panel"),
        ("hud", "currency_display"), ("hud", "minimap_frame"), ("hud", "pause_button_normal"), ("hud", "pause_button_pressed"),
    ]:
        p = os.path.join(ASSETS, folder, n + ".png")
        if os.path.exists(p):
            items.append((p, n))
    sheets.append(contact_sheet(items, os.path.join(PREVIEWS, "06_bars_levels_hud.png"),
                                title="Tank Arena UI - Bars, Levels & HUD", cols=6, cell=(250, 180), thumb=(220, 125), label_size=12))

    # 6. Mobile controls
    items = []
    for n in ["joystick_base", "joystick_thumb", "btn_fire_normal", "btn_fire_pressed", "btn_weapon_switch_normal",
              "btn_weapon_switch_pressed", "btn_skill_normal", "btn_skill_pressed"]:
        p = os.path.join(ASSETS, "mobile_controls", n + ".png")
        if os.path.exists(p):
            items.append((p, n))
    sheets.append(contact_sheet(items, os.path.join(PREVIEWS, "07_mobile_controls.png"),
                                title="Tank Arena UI - Mobile Controls", cols=4, cell=(280, 270), thumb=(230, 200)))

    # 7. Missions / shop / popups
    items = []
    for folder, n in [
        ("missions", "mission_card"), ("missions", "mission_reward_panel"), ("missions", "achievement_progress_bg"),
        ("missions", "achievement_progress_fill"), ("missions", "achievement_badge"), ("missions", "mission_completed"),
        ("missions", "reward_notification"),
        ("shop", "shop_item_card"), ("shop", "coin_purchase_card"), ("shop", "gem_purchase_card"),
        ("shop", "tank_upgrade_card"), ("shop", "weapon_upgrade_card"), ("shop", "armor_upgrade_card"),
        ("shop", "insufficient_currency_popup"),
        ("shop", "buy_button_normal"), ("shop", "buy_button_disabled"), ("shop", "upgrade_button_normal"), ("shop", "upgrade_button_disabled"),
        ("popups", "victory_popup"), ("popups", "defeat_popup"), ("popups", "reward_popup"), ("popups", "level_up_popup"),
        ("popups", "mission_complete_popup"), ("popups", "confirm_exit_popup"), ("popups", "pause_dialog"), ("popups", "notification_popup"),
    ]:
        p = os.path.join(ASSETS, folder, n + ".png")
        if os.path.exists(p):
            items.append((p, n))
    sheets.append(contact_sheet(items, os.path.join(PREVIEWS, "08_missions_shop_popups.png"),
                                title="Tank Arena UI - Missions, Shop & Popups", cols=5, cell=(280, 250), thumb=(250, 190), label_size=12))

    # 8. Controls + FX
    items = []
    for folder, n in [
        ("controls", "slider_bg"), ("controls", "slider_fill"), ("controls", "slider_grabber"), ("controls", "slider_grabber_highlight"),
        ("controls", "checkbox_checked"), ("controls", "checkbox_unchecked"), ("controls", "toggle_on"), ("controls", "toggle_off"),
        ("fx", "particle_gold"), ("fx", "glow_gold"), ("fx", "glow_red"), ("fx", "glow_blue"), ("fx", "vignette"),
    ]:
        p = os.path.join(ASSETS, folder, n + ".png")
        if os.path.exists(p):
            items.append((p, n))
    sheets.append(contact_sheet(items, os.path.join(PREVIEWS, "09_controls_fx.png"),
                                title="Tank Arena UI - Controls & FX", cols=5, cell=(280, 210), thumb=(250, 150), label_size=13))
    return [os.path.relpath(s, PROJECT).replace("\\", "/") for s in sheets]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--refs", default=REF_BG)
    ap.add_argument("--sheets-only", action="store_true")
    args = ap.parse_args()
    t0 = time.time()
    ensure_dir(PREVIEWS)

    cats = {}
    if not args.sheets_only:
        print("[1/11] panels..."); cats["panels"] = build_panels()
        print("[2/11] buttons..."); cats["buttons"] = build_buttons()
        print("[3/11] icons..."); cats["icons"] = build_icons()
        print("[4/11] logo + emblems..."); cats["main_menu"] = build_logo(); cats["main_menu"].update(build_emblems())
        print("[5/11] bars..."); cats["bars"] = build_bars()
        print("[6/11] levels..."); cats["levels"] = build_levels()
        print("[7/11] hud..."); cats["hud"] = build_hud()
        print("[8/11] mobile controls..."); cats["mobile_controls"] = build_mobile()
        print("[9/11] missions + shop..."); cats["missions"] = build_missions(); cats["shop"] = build_shop()
        print("[10/11] popups + controls + fx..."); cats["popups"] = build_popups(); cats["controls"] = build_controls(); cats["fx"] = build_fx()
        print("[11/11] backgrounds..."); cats["backgrounds"] = build_backgrounds(args.refs)

        manifest = {
            "schema": 1,
            "project": "Tank Arena",
            "design_direction": "Premium Military UI",
            "generated_at": datetime.datetime.now().isoformat(timespec="seconds"),
            "generated_by": "ui/tools/build_ui_assets.py",
            "generator": {"python": sys.version.split()[0], "pillow": Image.__version__},
            "asset_root": "res://ui/assets",
            "palette": PALETTE,
            "rules": {
                "transparent_backgrounds": "All panels, buttons, icons, bars, popups and controls are RGBA PNGs with transparent backgrounds.",
                "no_dynamic_text": "No dynamic values or labels are baked into images. game_logo.png / game_logo_small.png contain the fixed English brand wordmark only (documented brand exception).",
                "nine_patch": "Panels/buttons carry explicit nine-patch margins; all ornaments lie inside the declared margins.",
                "source_resolution": "Assets are generated at 1x-2x of their 960x540 logical size for crispness on 1080p and 20:9 displays.",
            },
            "counts": {k: len(v) for k, v in cats.items()},
            "total_assets": sum(len(v) for v in cats.values()),
            "categories": cats,
        }
        with open(os.path.join(PROJECT, "ui", "asset_manifest.json"), "w", encoding="utf-8") as f:
            json.dump(manifest, f, ensure_ascii=False, indent=2)
        print("manifest: %d assets" % manifest["total_assets"])

    if os.path.exists(os.path.join(PROJECT, "ui", "asset_manifest.json")):
        with open(os.path.join(PROJECT, "ui", "asset_manifest.json"), "r", encoding="utf-8") as f:
            manifest = json.load(f)
        manifest["contact_sheets"] = _mk_sheets(manifest["categories"])
        with open(os.path.join(PROJECT, "ui", "asset_manifest.json"), "w", encoding="utf-8") as f:
            json.dump(manifest, f, ensure_ascii=False, indent=2)
    print("done in %.1fs" % (time.time() - t0))


if __name__ == "__main__":
    main()
