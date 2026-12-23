#!/usr/bin/env python3
"""Map 01 Lake Island - Image analysis and collision segmentation."""
import cv2
import numpy as np
import json
import os
from PIL import Image

SRC = r"D:\TANK_ARENA_\Map\extracted\TankArena_Maps_10\Map_01_Lake_Island.png"
OUT = r"D:\TANK_ARENA_\TankArena\Map_Collision_Output\Map_01"

def load_image(path):
    img = cv2.imread(path, cv2.IMREAD_UNCHANGED)
    if img is None:
        raise FileNotFoundError(path)
    if img.shape[2] == 4:
        b, g, r, a = cv2.split(img)
        rgb = cv2.merge([r, g, b])
        alpha = a
    else:
        rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        alpha = np.full(rgb.shape[:2], 255, dtype=np.uint8)
    return rgb, alpha, img.shape

def analyze_colors(rgb):
    """Print dominant colors to understand the image palette."""
    h, w = rgb.shape[:2]
    pixels = rgb.reshape(-1, 3)
    # Sample every 10th pixel for speed
    sample = pixels[::10]
    # Quantize to 16 colors per channel
    q = (sample // 16) * 16
    colors, counts = np.unique(q, axis=0, return_counts=True)
    order = np.argsort(-counts)
    print(f"Image size: {w}x{h}")
    print("Top 20 quantized colors (R,G,B) -> count:")
    for i in order[:20]:
        print(f"  {colors[i].tolist()} -> {counts[i]}")

def segment_map(rgb, alpha):
    h, w = rgb.shape[:2]
    r, g, b = rgb[:,:,0].astype(int), rgb[:,:,1].astype(int), rgb[:,:,2].astype(int)

    # Water: blue/teal-cyan where B dominates R significantly, G and B are close
    water = (b > r + 40) & (abs(b - g) < 70) & (g > 60) & (b > 60)

    # Trees: green-dominant (G > R and G > B), not too dark
    trees = (g > r + 30) & (g > b + 30) & (g > 70)

    # Rocks: gray/brown (R~G~B, mid-range, not green-dominant)
    rocks = (abs(r-g) < 30) & (abs(g-b) < 30) & (r > 70) & (r < 200) & ~trees

    # Walls/buildings: light gray/stone (R~G~B, lighter than rocks)
    walls = (abs(r-g) < 20) & (abs(g-b) < 20) & (r > 150) & (r < 240) & ~trees

    # Grass: bright green (G dominant, not dark)
    grass = (g > r + 20) & (g > b + 20) & (g > 100) & ~trees & ~water

    # Paths/dirt: brown/orange (R > G > B, R dominant)
    paths = (r > g + 15) & (g > b + 5) & (r > 100) & ~water

    # Cliffs/boundaries: dark gray where R~G~B (true gray, not dark green)
    cliffs = (abs(r-g) < 15) & (abs(g-b) < 15) & (r < 100) & (g < 100) & (b < 100) & ~water & ~trees

    # Combine obstacles: trees + rocks + walls + cliffs
    obstacles = trees | rocks | walls | cliffs

    # Traversable: grass + paths (not overlapping obstacles)
    traversable = (grass | paths) & ~obstacles

    # Apply alpha (ignore fully transparent)
    valid = alpha > 128
    water &= valid
    trees &= valid
    rocks &= valid
    walls &= valid
    grass &= valid
    paths &= valid
    cliffs &= valid
    obstacles &= valid
    traversable &= valid

    return {
        "water": water.astype(np.uint8) * 255,
        "trees": trees.astype(np.uint8) * 255,
        "rocks": rocks.astype(np.uint8) * 255,
        "walls": walls.astype(np.uint8) * 255,
        "cliffs": cliffs.astype(np.uint8) * 255,
        "grass": grass.astype(np.uint8) * 255,
        "paths": paths.astype(np.uint8) * 255,
        "obstacles": obstacles.astype(np.uint8) * 255,
        "traversable": traversable.astype(np.uint8) * 255,
    }

def save_masks(masks, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for name, mask in masks.items():
        cv2.imwrite(os.path.join(out_dir, f"{name}_mask.png"), mask)

def extract_polygons(mask, min_area=100, simplify_eps=2.0):
    """Extract simplified convex polygons from a binary mask."""
    contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    polygons = []
    for cnt in contours:
        area = cv2.contourArea(cnt)
        if area < min_area:
            continue
        # Use convex hull to ensure Godot convex decomposition succeeds
        hull = cv2.convexHull(cnt)
        # Simplify the hull
        peri = cv2.arcLength(hull, True)
        approx = cv2.approxPolyDP(hull, simplify_eps, True)
        pts = [(float(p[0][0]), float(p[0][1])) for p in approx]
        if len(pts) >= 3:
            polygons.append(pts)
    return polygons

def build_overlay(rgb, masks):
    """Create color overlay: red=obstacle, blue=water, orange=special, green=traversable."""
    h, w = rgb.shape[:2]
    overlay = rgb.copy().astype(np.uint8)
    # Start with traversable = green tint
    trav = masks["traversable"] > 0
    obs = masks["obstacles"] > 0
    wat = masks["water"] > 0
    overlay[trav] = [0, 255, 0]  # green
    overlay[obs] = [255, 0, 0]   # red
    overlay[wat] = [0, 0, 255]   # blue
    return overlay

def main():
    rgb, alpha, shape = load_image(SRC)
    print(f"Loaded {SRC}: {shape}")
    analyze_colors(rgb)

    masks = segment_map(rgb, alpha)

    # Report coverage
    total = rgb.shape[0] * rgb.shape[1]
    for name, mask in masks.items():
        pct = (mask > 0).sum() / total * 100
        print(f"  {name}: {(mask > 0).sum()} px ({pct:.1f}%)")

    # Save masks
    mask_dir = os.path.join(OUT, "Masks")
    save_masks(masks, mask_dir)

    # Extract polygons for obstacles
    obs_polys = extract_polygons(masks["obstacles"], min_area=200, simplify_eps=3.0)
    wat_polys = extract_polygons(masks["water"], min_area=200, simplify_eps=3.0)

    # Save overlay
    overlay = build_overlay(rgb, masks)
    os.makedirs(os.path.join(OUT, "Preview"), exist_ok=True)
    cv2.imwrite(os.path.join(OUT, "Preview", "collision_overlay.png"),
                cv2.cvtColor(overlay, cv2.COLOR_RGB2BGR))

    # Copy source
    os.makedirs(os.path.join(OUT, "Source"), exist_ok=True)
    Image.open(SRC).save(os.path.join(OUT, "Source", "Map_01.png"))

    # Save collision data JSON
    collision_data = {
        "map_id": "Map_01",
        "source_file": "Map_01_Lake_Island.png",
        "dimensions": {"width": shape[1], "height": shape[0]},
        "coordinate_system": "image_pixels_origin_top_left",
        "collision_layers": {"world": 1, "player": 2, "enemy": 3, "destructible": 4},
        "obstacle_polygons": obs_polys,
        "water_polygons": wat_polys,
        "obstacle_count": len(obs_polys),
        "water_count": len(wat_polys),
    }
    os.makedirs(os.path.join(OUT, "Collision"), exist_ok=True)
    with open(os.path.join(OUT, "Collision", "collision_data.json"), "w", encoding="utf-8") as f:
        json.dump(collision_data, f, indent=2, ensure_ascii=False)

    print(f"\nObstacle polygons: {len(obs_polys)}")
    print(f"Water polygons: {len(wat_polys)}")
    print(f"\nMap 01 analysis complete. Output: {OUT}")

if __name__ == "__main__":
    main()
