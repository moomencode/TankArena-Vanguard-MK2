#!/usr/bin/env python3
"""Generalized map analysis script for Tank Arena collision generation."""
import cv2
import numpy as np
import json
import os
import sys
from PIL import Image

def analyze_map(map_num, map_name, src_path, out_base):
    """Analyze a single map and generate collision data."""
    OUT = os.path.join(out_base, f"Map_{map_num:02d}")
    
    # Load image
    img = cv2.imread(src_path, cv2.IMREAD_UNCHANGED)
    if img is None:
        print(f"ERROR: Could not load {src_path}")
        return False
    
    if img.shape[2] == 4:
        b, g, r, a = cv2.split(img)
        rgb = cv2.merge([r, g, b])
        alpha = a
    else:
        rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        alpha = np.full(rgb.shape[:2], 255, dtype=np.uint8)
    
    h, w = rgb.shape[:2]
    print(f"\n=== Map {map_num:02d}: {map_name} ({w}x{h}) ===")
    
    r, g, b = rgb[:,:,0].astype(int), rgb[:,:,1].astype(int), rgb[:,:,2].astype(int)
    valid = alpha > 128
    
    # Segmentation
    water = (b > r + 40) & (abs(b - g) < 70) & (g > 60) & (b > 60) & valid
    trees = (g > r + 30) & (g > b + 30) & (g > 70) & valid
    rocks = (abs(r-g) < 30) & (abs(g-b) < 30) & (r > 70) & (r < 200) & ~trees & valid
    walls = (abs(r-g) < 20) & (abs(g-b) < 20) & (r > 150) & (r < 240) & ~trees & valid
    grass = (g > r + 20) & (g > b + 20) & (g > 100) & ~trees & ~water & valid
    paths = (r > g + 15) & (g > b + 5) & (r > 100) & ~water & valid
    cliffs = (abs(r-g) < 15) & (abs(g-b) < 15) & (r < 100) & (g < 100) & (b < 100) & ~water & ~trees & valid
    
    obstacles = trees | rocks | walls | cliffs
    traversable = (grass | paths) & ~obstacles
    
    # Report coverage
    total = w * h
    for name, mask in [("water", water), ("trees", trees), ("rocks", rocks), 
                        ("walls", walls), ("cliffs", cliffs), ("grass", grass), 
                        ("paths", paths), ("obstacles", obstacles), ("traversable", traversable)]:
        pct = (mask > 0).sum() / total * 100
        print(f"  {name}: {(mask > 0).sum()} px ({pct:.1f}%)")
    
    # Save masks
    mask_dir = os.path.join(OUT, "Masks")
    os.makedirs(mask_dir, exist_ok=True)
    for name, mask in [("obstacle", obstacles), ("water", water), ("trees", trees),
                        ("rocks", rocks), ("walls", walls), ("cliffs", cliffs),
                        ("traversable", traversable)]:
        cv2.imwrite(os.path.join(mask_dir, f"{name}_mask.png"), mask.astype(np.uint8) * 255)
    
    # Create final collision mask (overlay colors)
    overlay = np.zeros((h, w, 3), dtype=np.uint8)
    overlay[traversable > 0] = [0, 255, 0]   # green: traversable
    overlay[obstacles > 0] = [255, 0, 0]     # red: obstacles
    overlay[water > 0] = [0, 0, 255]         # blue: water
    
    # Extract polygons with convex hull
    def extract_polygons(mask, min_area=200, simplify_eps=3.0):
        contours, _ = cv2.findContours(mask.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        polygons = []
        for cnt in contours:
            area = cv2.contourArea(cnt)
            if area < min_area:
                continue
            hull = cv2.convexHull(cnt)
            peri = cv2.arcLength(hull, True)
            approx = cv2.approxPolyDP(hull, simplify_eps, True)
            pts = [(float(p[0][0]), float(p[0][1])) for p in approx]
            if len(pts) >= 3:
                polygons.append(pts)
        return polygons
    
    obs_polys = extract_polygons(obstacles.astype(np.uint8))
    wat_polys = extract_polygons(water.astype(np.uint8))
    
    print(f"  Obstacle polygons: {len(obs_polys)}")
    print(f"  Water polygons: {len(wat_polys)}")
    
    # Save overlay
    preview_dir = os.path.join(OUT, "Preview")
    os.makedirs(preview_dir, exist_ok=True)
    cv2.imwrite(os.path.join(preview_dir, "collision_overlay.png"), cv2.cvtColor(overlay, cv2.COLOR_RGB2BGR))
    
    # Copy source
    source_dir = os.path.join(OUT, "Source")
    os.makedirs(source_dir, exist_ok=True)
    Image.open(src_path).save(os.path.join(source_dir, f"Map_{map_num:02d}.png"))
    
    # Save collision data JSON
    collision_dir = os.path.join(OUT, "Collision")
    os.makedirs(collision_dir, exist_ok=True)
    collision_data = {
        "map_id": f"Map_{map_num:02d}",
        "map_name": map_name,
        "source_file": os.path.basename(src_path),
        "dimensions": {"width": w, "height": h},
        "coordinate_system": "image_pixels_origin_top_left",
        "collision_layers": {"world": 1, "player": 2, "enemy": 3, "destructible": 4},
        "obstacle_polygons": obs_polys,
        "water_polygons": wat_polys,
        "obstacle_count": len(obs_polys),
        "water_count": len(wat_polys),
    }
    with open(os.path.join(collision_dir, "collision_data.json"), "w", encoding="utf-8") as f:
        json.dump(collision_data, f, indent=2, ensure_ascii=False)
    
    print(f"  Output saved to: {OUT}")
    return True

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python analyze_map.py <map_num>")
        sys.exit(1)
    
    map_num = int(sys.argv[1])
    maps = {
        1: ("Lake_Island", "Map_01_Lake_Island.png"),
        2: ("Open_Meadow_Ruins", "Map_02_Open_Meadow_Ruins.png"),
        3: ("River_Gorge_Bridge", "Map_03_River_Gorge_Bridge.png"),
        4: ("Impact_Crater_Field", "Map_04_Impact_Crater_Field.png"),
        5: ("River_Twin_Bridges", "Map_05_River_Twin_Bridges.png"),
        6: ("Open_Grassland_No_Props", "Map_06_Open_Grassland_No_Props.png"),
        7: ("Forest_Stream_Bridge", "Map_07_Forest_Stream_Bridge.png"),
        8: ("Ruined_Stone_Building", "Map_08_Ruined_Stone_Building.png"),
        9: ("Multi_Crater_Battlefield", "Map_09_Multi_Crater_Battlefield.png"),
        10: ("River_Crossing_Props", "Map_10_River_Crossing_Props.png"),
    }
    
    if map_num not in maps:
        print(f"Unknown map number: {map_num}")
        sys.exit(1)
    
    map_name, src_filename = maps[map_num]
    src_path = os.path.join(r"D:\TANK_ARENA_\Map\extracted\TankArena_Maps_10", src_filename)
    out_base = r"D:\TANK_ARENA_\TankArena\Map_Collision_Output"
    
    analyze_map(map_num, map_name, src_path, out_base)
