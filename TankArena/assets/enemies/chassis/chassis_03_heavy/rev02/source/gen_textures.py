"""Generate tileable PBR textures (albedo / roughness / normal) for Vanguard Heavy Chassis Rev02.

Outputs 512x512 PNGs into Heavy_Rev02_Work/textures/.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = r"D:\TANK_ARENA_\Heavy_Rev02_Work\textures"
os.makedirs(OUT, exist_ok=True)
N = 512
rng = np.random.default_rng(20261222)


def periodic_noise(scale, seed):
    """Tileable smooth noise in 0..1 (scale = feature size in pixels)."""
    r = np.random.default_rng(seed)
    w = r.standard_normal((N, N))
    f = np.fft.fft2(w)
    fy = np.fft.fftfreq(N)[:, None]
    fx = np.fft.fftfreq(N)[None, :]
    g = np.exp(-(fx * fx + fy * fy) * (scale * scale) * 6.0)
    out = np.real(np.fft.ifft2(f * g))
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def scratch_layer(seed, count, length_px, width, horizontal_bias=0.6):
    """Tileable-ish scratch mask 0..1 drawn with PIL and wrapped."""
    r = np.random.default_rng(seed)
    img = Image.new("L", (N, N), 0)
    dr = ImageDraw.Draw(img)
    for _ in range(count):
        x = r.uniform(0, N)
        y = r.uniform(0, N)
        ang = r.uniform(0, np.pi)
        if r.random() < horizontal_bias:
            ang = r.normal(0.0, 0.35) if r.random() < 0.5 else r.normal(np.pi, 0.35)
        ln = r.uniform(length_px * 0.3, length_px)
        x2 = x + np.cos(ang) * ln
        y2 = y + np.sin(ang) * ln
        val = int(r.uniform(90, 200))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                dr.line([(x + ox, y + oy), (x2 + ox, y2 + oy)], fill=val, width=width)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    return np.asarray(img, dtype=np.float32) / 255.0


OUT_N = 256  # stored resolution (generated at 512, then downsampled)


def _resize_down(img):
    if OUT_N != N:
        img = img.resize((OUT_N, OUT_N), Image.LANCZOS)
    return img


def save_rgb(name, arr):
    arr = np.clip(arr, 0, 1)
    _resize_down(Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8), "RGB")).save(os.path.join(OUT, name))


def save_gray(name, arr):
    arr = np.clip(arr, 0, 1)
    _resize_down(Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8), "L")).save(os.path.join(OUT, name))


def normal_from_height(height, strength):
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    nx = -dx
    ny = dy  # OpenGL-style (+Y up in image space -> flip for UV v down)
    nz = np.ones_like(height)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([(nx / ln) * 0.5 + 0.5, (ny / ln) * 0.5 + 0.5, (nz / ln) * 0.5 + 0.5], axis=-1)


def make_painted(name, base_rgb, seed, rough_base=0.74, metallic_tint=(0.0, 0.0, 0.0),
                 dust_amt=0.22, scratch_amt=0.30, chip_amt=0.5, normal_strength=1.6, dust_rgb=(0.47, 0.42, 0.31),
                 scratch_rgb=(0.46, 0.48, 0.40)):
    low = periodic_noise(70, seed)
    mid = periodic_noise(18, seed + 1)
    fine = periodic_noise(2.2, seed + 2)
    dust = periodic_noise(34, seed + 3)
    dust_mask = np.clip((dust - 0.52) * 2.6, 0.0, 1.0) ** 1.4
    scr = scratch_layer(seed + 4, 70, 90, 1)
    scr += scratch_layer(seed + 5, 24, 40, 1) * 0.8
    scr = np.clip(scr, 0, 1)
    # paint chips / wear spots: sparse high-contrast patches
    chip_n = periodic_noise(5, seed + 6)
    chips = np.clip((chip_n - 0.80) * 9.0, 0.0, 1.0) * chip_amt

    base = np.array(base_rgb, dtype=np.float32)[None, None, :]
    col = base * (0.86 + 0.26 * low[:, :, None]) * (0.94 + 0.12 * fine[:, :, None])
    col = col + (np.array(metallic_tint, dtype=np.float32)[None, None, :] * (low[:, :, None] - 0.5) * 0.15)
    col = col * (1.0 - dust_amt * dust_mask[:, :, None]) + np.array(dust_rgb, dtype=np.float32)[None, None, :] * (dust_amt * dust_mask[:, :, None])
    col = col * (1.0 - scratch_amt * 0.55 * scr[:, :, None]) + np.array(scratch_rgb, dtype=np.float32)[None, None, :] * (scratch_amt * 0.55 * scr[:, :, None])
    col = col * (1.0 - 0.35 * chips[:, :, None]) + np.array(scratch_rgb, dtype=np.float32)[None, None, :] * (0.35 * chips[:, :, None])
    save_rgb(name + "_albedo.png", col)

    rough = rough_base + (0.5 - low) * 0.22 + (dust_mask * 0.16) - scr * 0.24 - chips * 0.20 + (fine - 0.5) * 0.06
    save_gray(name + "_rough.png", np.clip(rough, 0.28, 0.97))

    height = low * 0.45 + mid * 0.25 + fine * 0.30
    save_rgb(name + "_normal.png", normal_from_height(height, normal_strength))


def make_metal(name, base_rgb, seed, rough_base=0.55, dust_amt=0.15, scratch_amt=0.5, normal_strength=1.2):
    low = periodic_noise(60, seed)
    streak = periodic_noise(14, seed + 1)
    fine = periodic_noise(2.0, seed + 2)
    dust = periodic_noise(30, seed + 3)
    dust_mask = np.clip((dust - 0.55) * 2.6, 0.0, 1.0) ** 1.5
    scr = np.clip(scratch_layer(seed + 4, 90, 110, 1) + scratch_layer(seed + 5, 30, 55, 1) * 0.7, 0, 1)
    # directional brushed look
    brush = periodic_noise(1.6, seed + 6)
    brush = np.repeat(brush.mean(axis=1, keepdims=True), N, axis=1) * 0.5 + brush * 0.5
    base = np.array(base_rgb, dtype=np.float32)[None, None, :]
    col = base * (0.80 + 0.30 * low[:, :, None]) * (0.92 + 0.16 * brush[:, :, None])
    col = col * (1.0 - dust_amt * dust_mask[:, :, None]) + np.array((0.40, 0.35, 0.26), dtype=np.float32)[None, None, :] * (dust_amt * dust_mask[:, :, None])
    col = np.clip(col + scr[:, :, None] * 0.16, 0, 1)
    save_rgb(name + "_albedo.png", col)
    rough = rough_base + (0.5 - low) * 0.20 + dust_mask * 0.22 + scr * 0.10 + (fine - 0.5) * 0.08
    save_gray(name + "_rough.png", np.clip(rough, 0.25, 0.95))
    height = low * 0.4 + streak * 0.3 + fine * 0.3
    save_rgb(name + "_normal.png", normal_from_height(height, normal_strength))


def make_rubber(name, seed):
    low = periodic_noise(50, seed)
    fine = periodic_noise(2.5, seed + 1)
    dust = periodic_noise(28, seed + 2)
    dust_mask = np.clip((dust - 0.45) * 2.0, 0.0, 1.0)
    base = np.array((0.085, 0.090, 0.086), dtype=np.float32)[None, None, :]
    col = base * (0.8 + 0.35 * low[:, :, None]) + (fine[:, :, None] - 0.5) * 0.02
    col = col * (1.0 - 0.35 * dust_mask[:, :, None]) + np.array((0.33, 0.29, 0.22), dtype=np.float32)[None, None, :] * (0.35 * dust_mask[:, :, None])
    save_rgb(name + "_albedo.png", col)
    rough = 0.90 + (0.5 - low) * 0.10 + dust_mask * 0.06
    save_gray(name + "_rough.png", np.clip(rough, 0.70, 0.99))
    height = low * 0.5 + fine * 0.5
    save_rgb(name + "_normal.png", normal_from_height(height, 2.4))


def make_simple(name, base_rgb, seed, rough_base, rough_var=0.10, dust_amt=0.12, scratch_amt=0.2):
    low = periodic_noise(55, seed)
    dust = periodic_noise(30, seed + 1)
    dust_mask = np.clip((dust - 0.5) * 2.4, 0.0, 1.0) ** 1.5
    scr = scratch_layer(seed + 2, 40, 70, 1) * scratch_amt
    base = np.array(base_rgb, dtype=np.float32)[None, None, :]
    col = base * (0.85 + 0.28 * low[:, :, None])
    col = col * (1.0 - dust_amt * dust_mask[:, :, None]) + np.array((0.36, 0.32, 0.24), dtype=np.float32)[None, None, :] * (dust_amt * dust_mask[:, :, None])
    col = np.clip(col + scr[:, :, None] * 0.12, 0, 1)
    save_rgb(name + "_albedo.png", col)
    rough = rough_base + (0.5 - low) * rough_var + dust_mask * 0.10 - scr * 0.15
    save_gray(name + "_rough.png", np.clip(rough, 0.2, 0.98))


# dark olive military paint (hull)
make_painted("hull_paint", (0.195, 0.225, 0.118), 101, rough_base=0.76, dust_amt=0.24, chip_amt=0.7, scratch_amt=0.22)
# layered armour paint (a bit lighter / greener)
make_painted("armor_paint", (0.220, 0.255, 0.128), 202, rough_base=0.73, dust_amt=0.18, chip_amt=0.6, scratch_amt=0.20)
# light armour paint (top highlights / blocks)
make_painted("armor_light_paint", (0.250, 0.285, 0.145), 303, rough_base=0.70, dust_amt=0.15, chip_amt=0.55, scratch_amt=0.18)
# dark parkerised metal
make_metal("dark_metal", (0.115, 0.125, 0.110), 404, rough_base=0.52, dust_amt=0.14)
# machined steel (bolts / hinges / bright tool steel)
make_metal("machined_steel", (0.42, 0.44, 0.40), 505, rough_base=0.42, dust_amt=0.08, scratch_amt=0.35)
# track steel
make_metal("track_steel", (0.17, 0.18, 0.19), 606, rough_base=0.62, dust_amt=0.28)
# rubber tyres / trim
make_rubber("rubber", 707)
# black seal
make_simple("seal_black", (0.055, 0.060, 0.058), 808, rough_base=0.80, dust_amt=0.08)
# worn edges
make_metal("edge_wear", (0.56, 0.58, 0.52), 909, rough_base=0.40, dust_amt=0.10, scratch_amt=0.3)
# identification paint
make_simple("id_paint", (0.52, 0.20, 0.13), 1010, rough_base=0.72, dust_amt=0.18, scratch_amt=0.35)
# dirt / mud
make_simple("dirt", (0.34, 0.29, 0.20), 1111, rough_base=0.95, dust_amt=0.0, rough_var=0.05, scratch_amt=0.05)

print("textures written to", OUT)
print(sorted(os.listdir(OUT)))
