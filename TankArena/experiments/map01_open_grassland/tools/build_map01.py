#!/usr/bin/env python3
"""
Map 01 "Open Grassland" POC asset builder.

Takes the untouched source concept image (source/map01_original.png) and builds:
  - separated RGBA sprites (trees, rocks, walls, props, water surface)
  - a reconstructed opaque ground layer
  - collision polygons/circles derived from the solid-object masks
  - a layout JSON consumed by the Godot scene builder
  - analysis + QA images

Only Pillow + numpy are used. All outputs stay inside this experiment folder
(debug/QA renders can be redirected with --debug-dir).
"""
from __future__ import annotations

import argparse
import json
import os
import time
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

# ----------------------------------------------------------------------------
# Paths / CLI
# ----------------------------------------------------------------------------
HERE = os.path.dirname(os.path.abspath(__file__))
EXP_ROOT = os.path.dirname(HERE)
SRC_PATH = os.path.join(EXP_ROOT, "source", "map01_original.png")
ASSETS_DIR = os.path.join(EXP_ROOT, "assets")
DATA_DIR = os.path.join(EXP_ROOT, "data")
ANALYSIS_DIR = os.path.join(EXP_ROOT, "analysis")

FONT_PATH = r"C:\Windows\Fonts\arialbd.ttf"


def font(size=14):
    try:
        return ImageFont.truetype(FONT_PATH, size)
    except Exception:
        return ImageFont.load_default()


# ----------------------------------------------------------------------------
# Object definitions (source-image pixel coordinates, 1672 x 941)
# ----------------------------------------------------------------------------
# Trees: (id, box, kind, options)
#   kind: "leafy" | "pine" | "autumn" | "small"
#   options: {"trunk": (cx, cy, r)} overrides automatic trunk detection
TREES = [
    ("tree_top_left",        (336, 0, 472, 82),    "autumn", {}),
    ("tree_pine_278",        (240, 84, 322, 216),  "pine",   {}),
    ("tree_pine_pond",       (16, 136, 128, 292),  "pine",   {}),
    ("tree_tc_690",          (658, 6, 701, 64),    "small",  {}),
    ("tree_pine_700",        (694, 0, 764, 126),   "pine",   {}),
    ("tree_tc_side_pine",    (886, 8, 956, 112),   "pine",   {}),
    ("tree_top_1035",        (990, 0, 1104, 74),   "leafy",  {}),
    ("tree_autumn_1095",     (1044, 24, 1142, 128), "autumn", {}),
    ("tree_arch_left_pine",  (956, 144, 1034, 258), "pine",  {}),
    ("tree_arch_right",      (1122, 82, 1242, 204), "leafy", {}),
    ("tree_tr_1350",         (1318, 8, 1384, 74),  "small",  {}),
    ("tree_rm_1360",         (1302, 248, 1410, 366), "leafy", {}),
    ("tree_right_1605",      (1542, 202, 1664, 308), "leafy", {}),
    ("tree_pine_edge_1640",  (1598, 322, 1672, 432), "pine", {}),
    ("tree_rightedge_small", (1614, 430, 1672, 518), "small", {}),
    ("tree_cl_632",          (572, 214, 678, 348), "leafy",  {}),
    ("tree_center_492",      (426, 426, 566, 566), "leafy",  {}),
    ("tree_ml_autumn",       (36, 530, 112, 660),  "autumn", {}),
    ("tree_ml_pine",         (104, 532, 180, 672), "pine",   {}),
    ("tree_left_low",        (0, 622, 96, 774),    "leafy",  {}),
    ("tree_bl_pine_edge",    (0, 796, 80, 941),    "pine",   {}),
    ("tree_bl_leafy",        (260, 796, 362, 908), "leafy",  {}),
    ("tree_bl_small",        (350, 858, 418, 941), "small",  {}),
    ("tree_center_pine",     (1050, 450, 1142, 606), "pine", {}),
    ("tree_bcl_leafy",       (596, 686, 674, 806), "leafy",  {}),
    ("tree_bcl_pine_big",    (712, 684, 802, 850), "pine",   {}),
    ("tree_bcl_pine_small",  (768, 726, 836, 876), "pine",   {}),
    ("tree_bottom_pine",     (836, 834, 916, 941), "pine",   {}),
    ("tree_bottom_green",    (918, 840, 1000, 941), "leafy", {}),
    ("tree_bottom_autumn",   (972, 856, 1072, 941), "autumn", {}),
    ("tree_br_autumn",       (1122, 630, 1224, 752), "autumn", {}),
    ("tree_br_green",        (1196, 642, 1304, 798), "leafy",  {}),
    ("tree_br_smallpine",    (1286, 764, 1358, 878), "pine",  {}),
    ("tree_br_arch_small",   (1496, 690, 1594, 806), "leafy",  {}),
    ("tree_br_bigpine",      (1564, 592, 1672, 760), "pine",  {}),
    ("tree_br_bigleafy",     (1444, 786, 1580, 918), "leafy",  {}),
]

# Props are simple manufactured shapes (barrels = capsules, crates = boxes).
# Hand-guided world-space polygons guarantee full silhouettes; sprites keep
# the exact source pixels, so recomposition stays pixel-identical to source.
PROPS = [
    ("crate_tl_group", "crate", [
        [(211, 98), (228, 85), (246, 93), (248, 124), (231, 131), (211, 124)],
        [(240, 88), (253, 81), (273, 90), (273, 120), (258, 124), (239, 100)],
    ]),
    ("crate_nw_ruin", "crate", [
        [(485, 143), (503, 135), (525, 143), (525, 170), (507, 180), (485, 172)],
    ]),
    ("barrel_nw_blue", "blue", [
        [(562, 142), (568, 136), (577, 132), (586, 131), (594, 133), (600, 137),
         (604, 142), (604, 166), (600, 172), (593, 177), (585, 180), (576, 178),
         (568, 173), (562, 163)],
    ]),
    ("crates_cl_group", "crate", [
        [(637, 330), (656, 319), (675, 329), (675, 352), (659, 367), (638, 352)],
        [(661, 321), (683, 310), (701, 320), (701, 344), (684, 360), (661, 349)],
    ]),
    ("barrel_center_red", "red", [
        [(1068, 307), (1074, 300), (1090, 295), (1104, 300), (1111, 307), (1111, 339),
         (1104, 346), (1090, 352), (1076, 346), (1068, 339)],
    ]),
    ("barrel_center_blue", "blue", [
        [(1099, 322), (1103, 315), (1118, 310), (1132, 314), (1139, 322), (1139, 348),
         (1133, 355), (1119, 359), (1105, 355), (1099, 348)],
    ]),
    ("crate_tr_wall", "crate", [
        [(1408, 163), (1426, 152), (1444, 162), (1444, 182), (1429, 191), (1409, 183)],
    ]),
    ("barrel_tr_wall_red", "red", [
        [(1433, 164), (1437, 160), (1449, 157), (1461, 160), (1467, 164), (1467, 185),
         (1462, 190), (1450, 194), (1438, 190), (1433, 184)],
    ]),
    ("barrel_rm_red", "red", [
        [(1427, 298), (1432, 292), (1443, 289), (1454, 292), (1460, 298), (1460, 324),
         (1455, 330), (1444, 335), (1433, 330), (1427, 324)],
    ]),
    ("crate_rm", "crate", [
        [(1451, 291), (1468, 281), (1486, 290), (1486, 315), (1470, 325), (1451, 316)],
    ]),
    ("barrel_ml_red", "red", [
        [(304, 630), (309, 622), (323, 617), (337, 622), (343, 630), (343, 653),
         (338, 660), (324, 665), (310, 660), (304, 653)],
    ]),
    ("barrel_ml_blue", "blue", [
        [(325, 644), (330, 637), (346, 632), (361, 637), (367, 644), (367, 660),
         (361, 667), (347, 672), (333, 667), (325, 660)],
    ]),
    ("barrel_bc_red", "red", [
        [(1097, 733), (1102, 726), (1116, 721), (1130, 726), (1135, 733), (1135, 768),
         (1129, 775), (1116, 781), (1103, 775), (1097, 768)],
    ]),
    ("barrel_bc_blue", "blue", [
        [(1129, 743), (1134, 737), (1146, 732), (1158, 736), (1164, 743), (1164, 768),
         (1159, 774), (1147, 779), (1135, 774), (1129, 768)],
    ]),
    ("crates_bottom_group", "crate", [
        [(504, 878), (528, 865), (548, 877), (548, 906), (530, 923), (504, 913)],
        [(532, 873), (556, 861), (580, 872), (580, 895), (559, 908), (531, 895)],
        [(559, 895), (582, 884), (593, 893), (593, 915), (576, 930), (557, 918)],
        [(540, 904), (558, 893), (579, 903), (579, 922), (560, 937), (539, 923)],
    ]),
]

# Stone objects: (id, category, [regions], options)
# A stone pixel belongs to an object when it lies inside one of the regions.
STONES = [
    ("rocks_tl_cliff",       "rocks", [(0, 0, 300, 182)],     {}),
    ("rocks_pond_top",       "rocks", [(116, 184, 240, 254)], {}),
    ("rocks_nw_ruin",        "rocks", [(426, 94, 566, 186)],  {}),
    ("rocks_top_570",        "rocks", [(556, 0, 630, 50)],    {}),
    ("rocks_top_635",        "rocks", [(626, 0, 682, 36)],    {}),
    ("rocks_top_1300",       "rocks", [(1270, 0, 1360, 80)],  {}),
    ("rocks_tc_pile",        "rocks", [(740, 0, 902, 152)],   {}),
    ("rock_tc_small",        "rocks", [(742, 146, 812, 192)], {}),
    ("rocks_rm_small",       "rocks", [(1262, 310, 1340, 362)], {}),
    ("rocks_rm_boulder",     "rocks", [(1374, 234, 1476, 326)], {}),
    ("rocks_central",        "rocks", [(928, 488, 1094, 614)], {}),
    ("rock_center_small",    "rocks", [(348, 492, 382, 528)], {}),
    ("rocks_bl_cliff",       "rocks", [(0, 740, 306, 941)],   {}),
    ("rocks_bcl_pile",       "rocks", [(552, 712, 790, 872)], {}),
    ("rock_bc_small",        "rocks", [(1168, 774, 1220, 818)], {}),
    ("rocks_bottom_mid",     "rocks", [(1068, 838, 1475, 941)], {}),
    ("rocks_br_cliff",       "rocks", [(1540, 788, 1672, 941)], {}),
    ("rocks_tr_cliff_a",     "rocks", [(1358, 0, 1562, 100)], {}),
    ("rocks_tr_cliff_b",     "rocks", [(1548, 0, 1672, 225)], {}),
    ("wall_w1_450",          "walls", [(438, 236, 600, 372)], {}),
    ("wall_arch_w2",         "walls", [(1002, 116, 1216, 258)], {}),
    ("wall_tr_w3",           "walls", [(1344, 96, 1510, 188)], {}),
    ("wall_rm_w4",           "walls", [(1456, 312, 1568, 414)], {}),
    ("wall_rc_w5",           "walls", [(1358, 470, 1540, 584)], {}),
    ("wall_ml_w6",           "walls", [(338, 568, 502, 714)], {}),
    ("wall_pillar_c",        "walls", [(560, 450, 622, 556)], {}),
    ("wall_arch_br_w8",      "walls", [(1372, 658, 1566, 818)], {}),
]

POND_BOX = (0, 246, 318, 474)


# ----------------------------------------------------------------------------
# Basic image helpers
# ----------------------------------------------------------------------------
def load_source():
    im = Image.open(SRC_PATH).convert("RGB")
    return im, np.asarray(im).astype(np.float32) / 255.0


def hsv_maps(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = rgb.max(axis=2)
    mn = rgb.min(axis=2)
    d = mx - mn
    v = mx
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0.0)
    h = np.zeros_like(mx)
    m = d > 1e-6
    idx = (mx == r) & m
    h[idx] = ((g - b)[idx] / d[idx]) % 6
    idx = (mx == g) & m
    h[idx] = ((b - r)[idx] / d[idx]) + 2
    idx = (mx == b) & m
    h[idx] = ((r - g)[idx] / d[idx]) + 4
    h *= 60.0
    return h, s, v


def build_classes(rgb):
    h, s, v = hsv_maps(rgb)
    cls = {}
    cls["grass"] = (h >= 48) & (h <= 120) & (s > 0.42) & (v > 0.14)
    cls["dirt"] = (h > 10) & (h < 52) & (s > 0.24) & (s < 0.82) & (v > 0.32)
    cls["water"] = (h > 150) & (h < 245) & (s > 0.22) & (v > 0.14)
    cls["stone"] = (s < 0.44) & (v > 0.18) & ~((h > 55) & (h < 280) & (s > 0.24))
    cls["red"] = ((h < 24) | (h > 335)) & (s > 0.38) & (v > 0.18)
    cls["blue"] = (h > 175) & (h < 268) & (s > 0.22) & (v > 0.16)
    cls["h"], cls["s"], cls["v"] = h, s, v
    return cls


def dilate(mask, r):
    if r <= 0:
        return mask
    im = Image.fromarray((mask.astype(np.uint8)) * 255)
    return np.asarray(im.filter(ImageFilter.MaxFilter(2 * r + 1))) > 0


def erode(mask, r):
    if r <= 0:
        return mask
    im = Image.fromarray((mask.astype(np.uint8)) * 255)
    return np.asarray(im.filter(ImageFilter.MinFilter(2 * r + 1))) > 0


def close(mask, r):
    return erode(dilate(mask, r), r)


def open_(mask, r):
    return dilate(erode(mask, r), r)


def fill_holes(mask):
    """Fill background regions that are not 4-connected to the border."""
    h, w = mask.shape
    inv = ~mask
    seen = np.zeros_like(mask)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if inv[y, x] and not seen[y, x]:
                seen[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if inv[y, x] and not seen[y, x]:
                seen[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and inv[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                dq.append((ny, nx))
    holes = inv & ~seen
    return mask | holes


def fill_small_holes(mask, max_area):
    """Fill enclosed holes whose area is <= max_area (keeps arches / doorways open)."""
    filled = fill_holes(mask)
    holes = filled & ~mask
    if not holes.any():
        return mask
    comps, lab = components(holes, min_area=1)
    out = mask.copy()
    for c in comps:
        if c["area"] <= max_area:
            out |= lab == c["label"]
    return out


def flood_from_border(passable):
    """Visited mask of passable pixels connected to the box border (4-conn)."""
    h, w = passable.shape
    seen = np.zeros((h, w), bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if passable[y, x] and not seen[y, x]:
                seen[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if passable[y, x] and not seen[y, x]:
                seen[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and passable[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                dq.append((ny, nx))
    return seen


def components(mask, min_area=1, connectivity=4):
    """Connected components of a 2D bool array -> list of dicts sorted by area desc."""
    h, w = mask.shape
    lab = np.zeros((h, w), np.int32)
    out = []
    ys, xs = np.nonzero(mask)
    nbrs = ((1, 0), (-1, 0), (0, 1), (0, -1)) if connectivity == 4 else (
        (1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1))
    cur = 0
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        if lab[y0, x0]:
            continue
        cur += 1
        dq = deque([(y0, x0)])
        lab[y0, x0] = cur
        minx = maxx = x0
        miny = maxy = y0
        cnt = 0
        sumx = sumy = 0
        while dq:
            y, x = dq.popleft()
            cnt += 1
            sumx += x
            sumy += y
            if x < minx: minx = x
            if x > maxx: maxx = x
            if y < miny: miny = y
            if y > maxy: maxy = y
            for dy, dx in nbrs:
                ny, nx = y + dy, x + dx
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = cur
                    dq.append((ny, nx))
        if cnt >= min_area:
            out.append({
                "label": cur, "area": cnt,
                "bbox": (minx, miny, maxx, maxy),
                "centroid": (sumx / cnt, sumy / cnt),
            })
    out.sort(key=lambda c: -c["area"])
    return out, lab


# ----------------------------------------------------------------------------
# Contour tracing + simplification
# ----------------------------------------------------------------------------
_DIRS4 = [(1, 0), (0, 1), (-1, 0), (0, -1)]  # E, S, W, N (y down, clockwise)


def boundary_loops(mask):
    """Directed crack-following boundary loops of a padded binary mask (pixel-corner lattice).

    Each solid pixel emits its exposed edges (solid kept on the right); at
    diagonal-touch vertices the walk turns right first, so 4-connected solids
    bound separate clockwise loops.
    """
    h, w = mask.shape
    out = {}
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if y == 0 or not mask[y - 1, x]:
            out.setdefault((x, y), []).append((x + 1, y))          # top -> E
        if x == w - 1 or not mask[y, x + 1]:
            out.setdefault((x + 1, y), []).append((x + 1, y + 1))  # right -> S
        if y == h - 1 or not mask[y + 1, x]:
            out.setdefault((x + 1, y + 1), []).append((x, y + 1))  # bottom -> W
        if x == 0 or not mask[y, x - 1]:
            out.setdefault((x, y + 1), []).append((x, y))          # left -> N
    didx = {d: i for i, d in enumerate(_DIRS4)}
    loops = []
    for s in sorted(out.keys()):
        while out.get(s):
            cur_end = out[s].pop(0)
            loop = [s]
            prev, cur = s, cur_end
            d = (cur[0] - prev[0], cur[1] - prev[1])
            guard = 0
            while cur != s:
                loop.append(cur)
                cand = out.get(cur)
                if not cand:
                    break
                di = didx[d]
                chosen = None
                for o in ((di + 1) % 4, di, (di - 1) % 4, (di + 2) % 4):
                    want = _DIRS4[o]
                    nxt = (cur[0] + want[0], cur[1] + want[1])
                    if nxt in cand:
                        chosen = nxt
                        break
                if chosen is None:
                    break
                cand.remove(chosen)
                prev, cur = cur, chosen
                d = (cur[0] - prev[0], cur[1] - prev[1])
                guard += 1
                if guard > 4 * mask.sum() + 16:
                    break
            loops.append(loop)
    return loops


def rdp_open(points, eps):
    if len(points) < 3:
        return list(points)
    pts = np.asarray(points, dtype=np.float64)
    keep = np.zeros(len(pts), bool)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        if b <= a + 1:
            continue
        pa, pb = pts[a], pts[b]
        ab = pb - pa
        lab = np.hypot(*ab)
        seg = pts[a + 1:b]
        if lab < 1e-9:
            dist = np.hypot(seg[:, 0] - pa[0], seg[:, 1] - pa[1])
        else:
            dist = np.abs(ab[0] * (seg[:, 1] - pa[1]) - ab[1] * (seg[:, 0] - pa[0])) / lab
        k = int(np.argmax(dist))
        if dist[k] > eps:
            idx = a + 1 + k
            keep[idx] = True
            stack.append((a, idx))
            stack.append((idx, b))
    return [tuple(p) for p in pts[keep]]


def simplify_closed(points, eps):
    pts = list(points)
    if len(pts) < 4:
        return pts
    dedup = [pts[0]]
    for p in pts[1:]:
        if p != dedup[-1]:
            dedup.append(p)
    if len(dedup) > 1 and dedup[0] == dedup[-1]:
        dedup.pop()
    pts = dedup
    if len(pts) < 4:
        return pts
    p0 = np.array(pts[0], float)
    arr = np.array(pts, float)
    far = int(np.argmax(np.hypot(arr[:, 0] - p0[0], arr[:, 1] - p0[1])))
    if far == 0:
        return pts
    a = rdp_open(pts[:far + 1], eps)
    b = rdp_open(pts[far:] + [pts[0]], eps)
    return a[:-1] + b[:-1]


def poly_area(poly):
    s = 0.0
    n = len(poly)
    for i in range(n):
        x0, y0 = poly[i]
        x1, y1 = poly[(i + 1) % n]
        s += x0 * y1 - x1 * y0
    return abs(s) * 0.5


def mask_to_polygons(mask, offset=(0, 0), eps=1.6, min_area=45, min_poly_area=40.0):
    """Extract simplified outer polygons (world coords) from a binary mask."""
    comps, lab = components(mask, min_area=min_area)
    polys = []
    for c in comps:
        cm = lab == c["label"]
        pad = np.zeros((mask.shape[0] + 2, mask.shape[1] + 2), bool)
        pad[1:-1, 1:-1] = cm
        loops = boundary_loops(pad)
        if not loops:
            continue
        # outer loop = largest absolute area
        best = max(loops, key=lambda lp: poly_area([(p[0], p[1]) for p in lp]))
        simp = simplify_closed([(float(p[0]), float(p[1])) for p in best], eps)
        if len(simp) < 3:
            continue
        poly = [(p[0] - 1 + offset[0], p[1] - 1 + offset[1]) for p in simp]
        if poly_area(poly) >= min_poly_area:
            polys.append([[round(x, 1), round(y, 1)] for x, y in poly])
    return polys


def rasterize_polys(polys, h, w):
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for poly in polys:
        d.polygon([(float(x), float(y)) for x, y in poly], fill=255)
    return np.asarray(im) > 0


# ----------------------------------------------------------------------------
# Inpainting (push-pull pyramid)
# ----------------------------------------------------------------------------
def _down2(arr):
    h, w = arr.shape[:2]
    if h % 2:
        arr = np.concatenate([arr, arr[-1:]], axis=0)
    if w % 2:
        arr = np.concatenate([arr, arr[:, -1:]], axis=1)
    h2, w2 = arr.shape[0] // 2, arr.shape[1] // 2
    if arr.ndim == 2:
        return arr.reshape(h2, 2, w2, 2).sum(axis=(1, 3))
    return arr.reshape(h2, 2, w2, 2, arr.shape[2]).sum(axis=(1, 3))


def _up2(arr, target_shape):
    h, w = arr.shape[:2]
    th, tw = target_shape
    yy = (np.arange(th) + 0.5) * (h / th) - 0.5
    xx = (np.arange(tw) + 0.5) * (w / tw) - 0.5
    y0 = np.floor(yy).astype(int)
    x0 = np.floor(xx).astype(int)
    fy = (yy - y0).astype(np.float32)
    fx = (xx - x0).astype(np.float32)
    y0c = np.clip(y0, 0, h - 1)
    y1c = np.clip(y0 + 1, 0, h - 1)
    x0c = np.clip(x0, 0, w - 1)
    x1c = np.clip(x0 + 1, 0, w - 1)
    if arr.ndim == 3:
        fy = fy[:, None, None]
        fx = fx[None, :, None]
    else:
        fy = fy[:, None]
        fx = fx[None, :]
    a = arr[y0c][:, x0c]
    b = arr[y0c][:, x1c]
    c = arr[y1c][:, x0c]
    d = arr[y1c][:, x1c]
    top = a * (1 - fx) + b * fx
    bot = c * (1 - fx) + d * fx
    return (top * (1 - fy) + bot * fy).astype(np.float32)


def inpaint_pyramid(rgb, hole):
    valid = (~hole).astype(np.float32)
    levels = []
    c = rgb * valid[..., None]
    w = valid
    while True:
        levels.append((c, w, c.shape[:2]))
        if min(c.shape[0], c.shape[1]) <= 6:
            break
        c = _down2(c)
        w = _down2(w)
    sc, sw, shp = levels[-1]
    tot_w = sw.sum()
    mean = sc.reshape(-1, 3).sum(axis=0) / max(tot_w, 1e-6)
    base = np.where(sw[..., None] > 1e-6, sc / np.maximum(sw[..., None], 1e-6), mean)
    for li in range(len(levels) - 2, -1, -1):
        sc, sw, shp = levels[li]
        up = _up2(base, shp)
        base = np.where(sw[..., None] > 1e-6, sc / np.maximum(sw[..., None], 1e-6), up)
    out = rgb.copy()
    out[hole] = np.clip(base[hole], 0.0, 1.0)
    return out


# ----------------------------------------------------------------------------
# Mask builders
# ----------------------------------------------------------------------------
def bg_mask_for_kind(h, s, v, kind):
    # Core-object model: confident ground colours become background. Canopies
    # have bright yellow-green lobes that look like grass, so the resulting
    # core is only used as a seed; the final silhouette is its convex hull
    # (trees are convex blobs, the hull recovers eaten highlight lobes).
    grass = (h >= 48) & (h <= 120) & (s > 0.42) & (v > 0.30)
    dirt = (h > 10) & (h < 52) & (s > 0.24) & (s < 0.82) & (v > 0.40)
    water = (h > 150) & (h < 245) & (s > 0.22) & (v > 0.24)
    if kind == "autumn":
        dirt = dirt & (s < 0.74)  # autumn leaves are more saturated than dirt
    if kind == "pine":
        water = water & (s > 0.30)
    if kind == "small":
        water = water & (s > 0.28)
    bg = grass | dirt | water
    bg &= ~(v < 0.14)  # never treat dark outlines as background
    return bg


def convex_hull(points):
    pts = sorted(set(points))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower = []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    upper = []
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def hull_mask_of(mask, pad=2):
    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return np.zeros_like(mask)
    # subsample hull candidates from boundary pixels only for speed
    pts = list(zip(xs.tolist(), ys.tolist()))
    if len(pts) > 4000:
        # keep convex hull of all points via monotone chain (cheap enough)
        pass
    hull = convex_hull(pts)
    if len(hull) < 3:
        out = np.zeros_like(mask)
        out[ys, xs] = True
        return out
    im = Image.new("L", (mask.shape[1], mask.shape[0]), 0)
    ImageDraw.Draw(im).polygon(hull, fill=255)
    hm = np.asarray(im) > 0
    return dilate(hm, pad)


def object_mask_from_box(hv, box, kind):
    """Foreground silhouette in a local box via border flood of background classes."""
    x0, y0, x1, y1 = box
    h, s, v = hv[0][y0:y1, x0:x1], hv[1][y0:y1, x0:x1], hv[2][y0:y1, x0:x1]
    bg = bg_mask_for_kind(h, s, v, kind)
    visited = flood_from_border(bg)
    return ~visited


def keep_large_components(mask, min_area=45, rel=0.0):
    comps, lab = components(mask, min_area=max(1, min_area))
    if not comps:
        return np.zeros_like(mask)
    largest = comps[0]["area"]
    out = np.zeros_like(mask)
    for c in comps:
        if c["area"] >= min_area and c["area"] >= rel * largest:
            out |= lab == c["label"]
    return out


def build_water_mask(hv, box):
    x0, y0, x1, y1 = box
    h, s, v = hv[0][y0:y1, x0:x1], hv[1][y0:y1, x0:x1], hv[2][y0:y1, x0:x1]
    water = (h > 150) & (h < 245) & (s > 0.22) & (v > 0.16)
    pond = water & (s > 0.28) & (v > 0.16)
    pond = close(pond, 3)
    comps, lab = components(pond, min_area=200)
    if not comps:
        return np.zeros((y1 - y0, x1 - x0), bool)
    pond = lab == comps[0]["label"]
    pond = fill_holes(pond)
    pond = close(pond, 2)
    pond = fill_holes(pond)
    stone = (s < 0.34) & (v > 0.3) & ~water
    pond &= ~stone
    pond = fill_holes(pond)
    return pond


def tree_trunk_auto(mask, hv, box):
    """Detect the trunk base (world coords) & collision radius from a tree mask."""
    x0, y0, x1, y1 = box
    h = hv[0][y0:y1, x0:x1]
    s = hv[1][y0:y1, x0:x1]
    v = hv[2][y0:y1, x0:x1]
    ys, xs = np.nonzero(mask)
    if len(ys) == 0:
        return (x0, y0, 10.0)
    top, bot = int(ys.min()), int(ys.max())
    hm = bot - top + 1
    # brownish trunk pixels in the lower 60% of the silhouette
    brown = mask & (h > 4) & (h < 50) & (s > 0.20) & (s < 0.86) & (v > 0.10) & (v < 0.80)
    low = np.zeros_like(mask)
    low[int(top + 0.42 * hm):bot + 1, :] = True
    cand = open_(brown & low, 1)
    comps, lab = components(cand, min_area=24)
    if comps:
        c = comps[0]
        cm = lab == c["label"]
        ys2, xs2 = np.nonzero(cm)
        yb = int(ys2.max())
        sel = ys2 >= yb - 3
        tx = float(np.median(xs2[sel]))
        ty = float(yb)
        row = max(int(ys2.min()), yb - 10)
        rx = xs2[ys2 == row]
        wdt = float(rx.max() - rx.min() + 1) if len(rx) else 14.0
        rad = float(np.clip(wdt * 0.55, 8.0, 15.0))
    else:
        sel = ys >= bot - 4
        tx = float(np.median(xs[sel]))
        ty = float(bot)
        rad = 10.0
    cx = x0 + tx
    cy = y0 + ty - rad + 0.5
    return (round(cx, 1), round(cy, 1), round(rad, 1))


# ----------------------------------------------------------------------------
# Builder
# ----------------------------------------------------------------------------
class Builder:
    def __init__(self, debug_dir):
        self.debug_dir = debug_dir
        os.makedirs(debug_dir, exist_ok=True)
        self.im, self.rgb = load_source()
        self.H, self.W = self.rgb.shape[:2]
        self.cls = build_classes(self.rgb)
        self.hv = (self.cls["h"], self.cls["s"], self.cls["v"])
        self.objects = []
        self.masks = {}
        self.occupied = np.zeros((self.H, self.W), bool)
        self.qa = {}

    # -- sprite saving -------------------------------------------------------
    def save_sprite(self, subdir, sid, full_mask):
        ys, xs = np.nonzero(full_mask)
        if len(ys) == 0:
            return None
        box = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)
        rgba = np.zeros((box[3] - box[1], box[2] - box[0], 4), np.uint8)
        rgba[..., :3] = np.clip(self.rgb[box[1]:box[3], box[0]:box[2]] * 255.0 + 0.5, 0, 255).astype(np.uint8)
        rgba[..., 3] = full_mask[box[1]:box[3], box[0]:box[2]].astype(np.uint8) * 255
        sub = os.path.join(ASSETS_DIR, subdir)
        os.makedirs(sub, exist_ok=True)
        rel = f"assets/{subdir}/{sid}.png"
        Image.fromarray(rgba, "RGBA").save(os.path.join(EXP_ROOT, rel))
        return {"path": rel, "box": [box[0], box[1], box[2], box[3]]}

    # -- phases --------------------------------------------------------------
    def build_water(self):
        x0, y0, x1, y1 = POND_BOX
        local = build_water_mask(self.hv, POND_BOX)
        full = np.zeros((self.H, self.W), bool)
        full[y0:y1, x0:x1] = local
        spr = self.save_sprite("water", "pond_water", full)
        water_like = full
        st = self.cls["stone"] & dilate(water_like, 28)
        zone = water_like | close(st, 2)
        zone = close(zone, 2)
        zone = fill_small_holes(zone, 900)
        keep = np.zeros_like(zone)
        keep[max(0, y0 - 8):min(self.H, y1 + 6), max(0, x0):min(self.W, x1 + 6)] = True
        zone &= keep
        zone = fill_small_holes(zone, 4000)
        self.pond_zone = zone
        polys = mask_to_polygons(zone, offset=(0, 0), eps=1.6, min_area=2000, min_poly_area=1500)
        self.objects.append({
            "id": "pond_water", "category": "water", "sprite": spr["path"], "box": spr["box"],
            "collision": {"type": "polygons", "polygons": polys, "style": "forbidden"},
        })
        self.masks["pond_water"] = full
        self.occupied |= full
        self.pond_zone = zone
        print(f"[water] sprite box={spr['box']} area={int(full.sum())} zone={int(zone.sum())} polys={len(polys)}")

    def build_props(self):
        for (pid, kind, polys) in PROPS:
            mask = rasterize_polys(polys, self.H, self.W)
            mask &= ~self.occupied
            if mask.sum() < 30:
                print(f"[warn] prop {pid} empty after raster")
                continue
            self.occupied |= mask
            spr = self.save_sprite("props", pid, mask)
            cpolys = mask_to_polygons(mask, offset=(0, 0), eps=1.0, min_area=40, min_poly_area=35)
            self.objects.append({
                "id": pid, "category": "props", "kind": kind, "sprite": spr["path"], "box": spr["box"],
                "collision": {"type": "polygons", "polygons": cpolys, "style": "solid"},
            })
            self.masks[pid] = mask
        print(f"[props] built {sum(1 for o in self.objects if o['category'] == 'props')} sprites")

    def build_stones(self):
        # global foreground (anything that is not confident ground / water)
        bg_global = bg_mask_for_kind(self.hv[0], self.hv[1], self.hv[2], "default")
        fg_global = ~flood_from_border(bg_global)
        h, s, v = self.hv
        plant = (h > 55) & (h < 170) & (s > 0.32) & (v > 0.14)
        warm = (h > 10) & (h < 46) & (s > 0.58) & (v > 0.22)
        stone_frac_px = (s < 0.46) & (v > 0.16) & ~plant
        for (sid, cat, regions, opt) in STONES:
            rx0 = min(r[0] for r in regions); ry0 = min(r[1] for r in regions)
            rx1 = max(r[2] for r in regions); ry1 = max(r[3] for r in regions)
            rx0 = max(0, rx0 - 2); ry0 = max(0, ry0 - 2)
            rx1 = min(self.W, rx1 + 2); ry1 = min(self.H, ry1 + 2)
            regmask = np.zeros((self.H, self.W), bool)
            for (a, b, c, d) in regions:
                regmask[max(0, b):min(self.H, d), max(0, a):min(self.W, c)] = True
            raw = fg_global & regmask
            solid = raw & ~plant & ~warm
            solid &= ~self.occupied
            # local crop for morphology
            loc = solid[ry0:ry1, rx0:rx1]
            if loc.sum() < 30:
                print(f"[warn] stone {sid} has no pixels")
                continue
            # seal moss / foliage bites inside the silhouette, then drop tiny
            # specks and keep components with enough stone evidence
            loc_clean = close(loc, 2)
            comps, lab = components(loc_clean, min_area=45)
            keep = np.zeros_like(loc_clean)
            sf = stone_frac_px[ry0:ry1, rx0:rx1]
            for c in comps:
                cm = lab == c["label"]
                frac = float((sf & cm).sum()) / max(1, c["area"])
                if frac >= 0.28 and c["area"] >= 55:
                    keep |= cm
            if keep.sum() < 40:
                print(f"[warn] stone {sid} vanished after filtering")
                continue
            keep = fill_small_holes(keep, 1400)
            keep = keep & ~self.occupied[ry0:ry1, rx0:rx1]
            full_col = np.zeros((self.H, self.W), bool)
            full_col[ry0:ry1, rx0:rx1] = keep
            # collision: solid core (seal AA pinholes; keep arches open)
            col_full = full_col.copy()
            col_full = keep_large_components(col_full, min_area=50)
            # sprite: collision solid + 1px outline bloom
            spr_mask = dilate(col_full, 1) & ~self.occupied
            if spr_mask.sum() < 50:
                print(f"[warn] stone {sid} empty sprite")
                continue
            self.occupied |= spr_mask
            self.occupied |= col_full
            spr = self.save_sprite("rocks" if cat == "rocks" else "walls", sid, spr_mask)
            polys = mask_to_polygons(col_full, offset=(0, 0), eps=opt.get("eps", 1.5), min_area=50, min_poly_area=45)
            self.objects.append({
                "id": sid, "category": cat, "sprite": spr["path"], "box": spr["box"],
                "collision": {"type": "polygons", "polygons": polys, "style": "solid"},
            })
            self.masks[sid] = spr_mask
        # report unassigned stone clusters (left as ground decoration)
        rem = stone_frac_px & fg_global & ~self.occupied
        rem = open_(rem, 1)
        comps, lab = components(rem, min_area=160)
        leftovers = []
        for c in comps[:20]:
            leftovers.append({"area": c["area"], "bbox": [int(x) for x in c["bbox"]]})
        self.qa["unassigned_stone_clusters"] = leftovers
        print(f"[stones] built {sum(1 for o in self.objects if o['category'] in ('rocks', 'walls'))} sprites; "
              f"unassigned stone clusters>=160px: {len(leftovers)}")
        for c in leftovers[:8]:
            print("   leftover", c)

    def build_trees(self):
        hv = self.hv
        for (tid, box, kind, opt) in TREES:
            x0, y0, x1, y1 = box
            x1 = min(x1, self.W); y1 = min(y1, self.H)
            box = (x0, y0, x1, y1)
            opaque = object_mask_from_box(hv, box, kind)
            core = close(opaque, 3)
            core = fill_holes(core)
            core &= ~self.occupied[y0:y1, x0:x1]
            comps, lab = components(core, min_area=45)
            if not comps:
                print(f"[warn] tree {tid} empty core")
                continue
            largest = comps[0]["area"]
            core_keep = np.zeros_like(core)
            for c in comps:
                if c["area"] >= max(45, int(0.22 * largest)):
                    core_keep |= lab == c["label"]
            core_keep = fill_holes(core_keep)
            hull = hull_mask_of(core_keep, pad=2)
            m = hull & ~self.occupied[y0:y1, x0:x1]
            m = keep_large_components(m, min_area=60)
            full = np.zeros((self.H, self.W), bool)
            full[y0:y1, x0:x1] = m
            if full.sum() < 60:
                print(f"[warn] tree {tid} mask too small ({int(full.sum())} px)")
                continue
            if "trunk" in opt:
                trunk = opt["trunk"]
            else:
                trunk = tree_trunk_auto(core_keep, hv, box)
            self.occupied |= full
            spr = self.save_sprite("trees", tid, full)
            self.objects.append({
                "id": tid, "category": "trees", "kind": kind, "sprite": spr["path"], "box": spr["box"],
                "trunk": list(trunk),
                "collision": {"type": "circle", "center": [trunk[0], trunk[1]], "radius": trunk[2], "style": "trunk"},
            })
            self.masks[tid] = full
        print(f"[trees] built {sum(1 for o in self.objects if o['category'] == 'trees')} sprites")

    # -- ground --------------------------------------------------------------
    def build_ground(self):
        hole = np.zeros((self.H, self.W), bool)
        for oid, m in self.masks.items():
            hole |= m
        self.hole_mask = hole
        ground = inpaint_pyramid(self.rgb, hole)
        os.makedirs(os.path.join(ASSETS_DIR, "ground"), exist_ok=True)
        ground_path = os.path.join(ASSETS_DIR, "ground", "map01_ground.png")
        Image.fromarray(np.clip(ground * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB").save(ground_path)
        self.ground_rgb = ground
        comp = ground.copy()
        for oid, m in self.masks.items():
            comp[m] = self.rgb[m]
        diff = float(np.abs(comp - self.rgb).max())
        self.qa["recomposition_max_abs_diff"] = diff
        self.qa["recomposition_mean_abs_diff"] = float(np.abs(comp - self.rgb).mean())
        self.qa["ground_hole_fraction"] = float(hole.mean())
        print(f"[ground] hole fraction={hole.mean():.3f}")
        print(f"[qa] recomposition max abs diff = {diff:.6f}")

    # -- debug / analysis renders -------------------------------------------
    def debug_renders(self):
        dbg = self.debug_dir
        cat_colors = {
            "trees": (1.0, 0.25, 0.75), "rocks": (0.2, 0.8, 1.0), "walls": (1.0, 0.55, 0.1),
            "props": (1.0, 0.9, 0.1), "water": (0.1, 0.45, 1.0),
        }
        # 1) mask overlay
        vis = self.rgb.copy()
        for o in self.objects:
            m = self.masks[o["id"]]
            col = np.array(cat_colors.get(o["category"], (1, 1, 1)), np.float32)
            vis[m] = vis[m] * 0.25 + col * 0.75
        Image.fromarray((np.clip(vis, 0, 1) * 255).astype(np.uint8)).save(os.path.join(dbg, "dbg_mask_overlay.png"))

        # 2) boxes + ids + trunk circles
        im2 = self.im.copy()
        dr = ImageDraw.Draw(im2, "RGBA")
        for o in self.objects:
            x0, y0, x1, y1 = o["box"]
            col = cat_colors.get(o["category"], (1, 1, 1))
            c = tuple(int(v * 255) for v in col) + (255,)
            dr.rectangle([x0 - 1, y0 - 1, x1, y1], outline=c, width=1)
            if o["category"] == "trees" and o.get("trunk"):
                tx, ty, tr = o["trunk"]
                dr.ellipse([tx - tr, ty - tr, tx + tr, ty + tr], outline=(0, 255, 255, 255), width=2)
                dr.ellipse([tx - 1.5, ty - 1.5, tx + 1.5, ty + 1.5], fill=(255, 255, 255, 255))
        im2.save(os.path.join(dbg, "dbg_boxes.png"))

        # 3) collision render over faint source
        col_im = Image.fromarray((np.clip(self.rgb * 0.35 + 0.65, 0, 1) * 255).astype(np.uint8)).copy()
        dc = ImageDraw.Draw(col_im, "RGBA")
        for o in self.objects:
            coll = o.get("collision") or {}
            st = coll.get("style")
            if st == "trunk":
                x, y, r = coll["center"][0], coll["center"][1], coll["radius"]
                dc.ellipse([x - r, y - r, x + r, y + r], fill=(255, 40, 40, 150), outline=(120, 0, 0, 255))
            elif st in ("solid", "forbidden"):
                col = (255, 140, 0, 140) if coll.get("type") == "polygons" and o["category"] in ("rocks", "walls") else (
                    (30, 120, 255, 150) if st == "forbidden" else (255, 220, 0, 150))
                if o["category"] == "rocks": col = (0, 190, 255, 150)
                if o["category"] == "walls": col = (255, 130, 0, 160)
                for poly in coll["polygons"]:
                    dc.polygon([(p[0], p[1]) for p in poly], fill=col, outline=(0, 0, 0, 255))
        col_im.save(os.path.join(dbg, "dbg_collision.png"))

        # 4) contact sheets on checkerboard
        def make_sheet(cat, fname, max_w=1280, scale=1.0):
            objs = [o for o in self.objects if o["category"] == cat]
            tiles = []
            for o in objs:
                tex = Image.open(os.path.join(EXP_ROOT, o["sprite"])).convert("RGBA")
                if scale != 1.0:
                    tex = tex.resize((max(1, int(tex.width * scale)), max(1, int(tex.height * scale))), Image.LANCZOS)
                tiles.append((o["id"], tex))
            pad = 8
            fnt = font(12)
            x = pad; y = pad; row_h = 0; pos = []
            for tid, tex in tiles:
                tw = max(tex.width, 90)
                if x + tw + pad > max_w:
                    x = pad; y += row_h + pad + 16; row_h = 0
                pos.append((x, y, tex, tid))
                row_h = max(row_h, tex.height)
                x += tw + pad
            sheet = Image.new("RGB", (max_w, y + row_h + pad + 20), (40, 42, 46))
            ds = ImageDraw.Draw(sheet)
            for (px, py, tex, tid) in pos:
                for cy in range(py, py + tex.height, 8):
                    for cx in range(px, px + tex.width, 8):
                        col = (150, 150, 150) if ((cx // 8 + cy // 8) % 2 == 0) else (110, 110, 110)
                        ds.rectangle([cx, cy, min(cx + 7, px + tex.width - 1), min(cy + 7, py + tex.height - 1)], fill=col)
                sheet.paste(tex, (px, py), tex)
                ds.text((px, py + tex.height + 1), tid, fill=(255, 255, 255), font=fnt)
            sheet.save(os.path.join(dbg, fname))

        make_sheet("trees", "sheet_trees.png", max_w=1280)
        make_sheet("rocks", "sheet_rocks.png", max_w=1280)
        make_sheet("walls", "sheet_walls.png", max_w=1280)
        make_sheet("props", "sheet_props.png", max_w=1280)
        make_sheet("water", "sheet_water.png", max_w=1280)

        # 5) ground preview + hole mask
        Image.fromarray(np.clip(self.ground_rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(dbg, "ground_preview.png"))
        Image.fromarray((self.hole_mask * 255).astype(np.uint8)).save(os.path.join(dbg, "hole_mask.png"))

    def save_layout(self):
        os.makedirs(DATA_DIR, exist_ok=True)
        layout = {
            "map": "map01_open_grassland",
            "source": "source/map01_original.png",
            "source_size": [self.W, self.H],
            "ground": "assets/ground/map01_ground.png",
            "objects": self.objects,
            "qa": self.qa,
        }
        with open(os.path.join(DATA_DIR, "map01_layout.json"), "w", encoding="utf-8") as f:
            json.dump(layout, f, indent=1)
        print("[layout] wrote data/map01_layout.json, objects:", len(self.objects))

    def run(self):
        for sub in ("ground", "water", "trees", "rocks", "walls", "props"):
            p = os.path.join(ASSETS_DIR, sub)
            os.makedirs(p, exist_ok=True)
            for fn in os.listdir(p):
                if fn.endswith(".png") or fn.endswith(".png.import"):
                    os.remove(os.path.join(p, fn))
        self.build_water()
        self.build_props()
        self.build_stones()
        self.build_trees()
        self.build_ground()
        self.debug_renders()
        self.save_layout()
        counts = {}
        for o in self.objects:
            counts[o["category"]] = counts.get(o["category"], 0) + 1
        print("[summary]", counts)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--debug-dir", default=os.path.join(EXP_ROOT, "tools", "_debug"))
    args = ap.parse_args()
    t0 = time.time()
    Builder(args.debug_dir).run()
    print(f"[done] elapsed {time.time() - t0:.1f}s")


if __name__ == "__main__":
    main()
