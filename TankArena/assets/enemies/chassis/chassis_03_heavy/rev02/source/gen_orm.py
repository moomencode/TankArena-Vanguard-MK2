"""Pack roughness (G) + metallic (B) into glTF ORM textures (R=occlusion=1)."""
import os
import numpy as np
from PIL import Image

TEX = r"D:\TANK_ARENA_\Heavy_Rev02_Work\textures"
METALLIC = {
    "hull_paint": 0.05, "armor_paint": 0.05, "armor_light_paint": 0.05,
    "dark_metal": 0.80, "machined_steel": 0.88, "track_steel": 0.82,
    "rubber": 0.0, "seal_black": 0.15, "edge_wear": 0.72, "id_paint": 0.05,
}
for name, metal in METALLIC.items():
    rough = np.asarray(Image.open(os.path.join(TEX, name + "_rough.png")).convert("L"), dtype=np.float32) / 255.0
    h, w = rough.shape
    orm = np.zeros((h, w, 3), dtype=np.float32)
    orm[:, :, 0] = 1.0
    orm[:, :, 1] = rough
    orm[:, :, 2] = metal
    Image.fromarray((np.clip(orm, 0, 1) * 255.0 + 0.5).astype(np.uint8), "RGB").save(os.path.join(TEX, "orm_" + name + ".png"))
print("orm textures written")
