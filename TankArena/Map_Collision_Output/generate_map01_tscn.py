#!/usr/bin/env python3
"""Generate Godot 4.7.2 collision scene (.tscn) from Map 01 collision data."""
import json
import os

JSON_PATH = r"D:\TANK_ARENA_\TankArena\Map_Collision_Output\Map_01\Collision\collision_data.json"
TS_CN_OUT = r"D:\TANK_ARENA_\TankArena\Map_Collision_Output\Map_01\Collision\Map_01_Collision.tscn"
SOURCE_TEXTURE = "res://Map_Collision_Output/Map_01/Source/Map_01.png"

def godot_polystring(pts):
    items = [f"Vector2({x:.1f}, {y:.1f})" for x, y in pts]
    return "PackedVector2Array(" + ", ".join(items) + ")"

def main():
    with open(JSON_PATH, "r", encoding="utf-8") as f:
        data = json.load(f)

    width = data["dimensions"]["width"]
    height = data["dimensions"]["height"]

    lines = []
    lines.append("[gd_scene load_steps=2 format=3]")
    lines.append("")
    lines.append(f'[ext_resource path="{SOURCE_TEXTURE}" type="Texture2D" id="1"]')
    lines.append("")
    lines.append('[node name="Map_01_Collision" type="Node2D"]')
    lines.append("")
    lines.append('[node name="Background" type="Sprite2D" parent="."]')
    lines.append("texture = ExtResource(\"1\")")
    lines.append("")
    lines.append('[node name="CollisionWorld" type="StaticBody2D" parent="."]')
    lines.append("collision_layer = 1")
    lines.append("collision_mask = 2")
    lines.append("")

    poly_idx = 0
    for poly in data["obstacle_polygons"]:
        if len(poly) < 3:
            continue
        lines.append(f'[node name="Obstacle_{poly_idx}" type="CollisionPolygon2D" parent="."]')
        lines.append(f"polygon = {godot_polystring(poly)}")
        lines.append("")
        poly_idx += 1

    for poly in data["water_polygons"]:
        if len(poly) < 3:
            continue
        lines.append(f'[node name="Water_{poly_idx}" type="CollisionPolygon2D" parent="."]')
        lines.append(f"polygon = {godot_polystring(poly)}")
        lines.append("")
        poly_idx += 1

    out_dir = os.path.dirname(TS_CN_OUT)
    os.makedirs(out_dir, exist_ok=True)
    with open(TS_CN_OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(f"Generated {TS_CN_OUT} with {poly_idx} collision polygons")

if __name__ == "__main__":
    main()
