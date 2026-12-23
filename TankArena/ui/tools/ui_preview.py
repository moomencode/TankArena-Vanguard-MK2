"""Contact-sheet helpers for asset previews (previews are documentation, not game UI)."""
from __future__ import annotations

import os
from PIL import Image, ImageDraw, ImageFont

from ui_palette import ASSETS, ROOT, ensure_dir


def _font(size=14):
    for name in ("Tajawal-Bold.ttf", "arial.ttf"):
        for base in (os.path.join(os.path.dirname(ROOT), "assets", "fonts"), "C:/Windows/Fonts"):
            p = os.path.join(base, name)
            if os.path.exists(p):
                try:
                    return ImageFont.truetype(p, size)
                except Exception:
                    pass
    return ImageFont.load_default()


def checker(size, a=(30, 38, 50, 255), b=(22, 28, 38, 255), step=12):
    img = Image.new("RGBA", size, a)
    d = ImageDraw.Draw(img)
    for y in range(0, size[1], step):
        for x in range(0, size[0], step):
            if ((x // step) + (y // step)) % 2 == 0:
                d.rectangle([x, y, x + step - 1, y + step - 1], fill=b)
    return img


def contact_sheet(items, out_path, *, title="", cols=5, cell=(240, 200), thumb=(200, 150), bg=(14, 20, 30, 255), label_size=14):
    """items: list of (abs_path, label)."""
    rows = (len(items) + cols - 1) // cols
    pad = 16
    header = 54 if title else 0
    w = cols * cell[0] + pad * 2
    h = rows * cell[1] + pad * 2 + header
    sheet = Image.new("RGBA", (w, h), bg)
    d = ImageDraw.Draw(sheet)
    if title:
        f_title = _font(26)
        d.text((pad, 12), title, font=f_title, fill=(250, 206, 112, 255))
    f_label = _font(label_size)
    for idx, (path, label) in enumerate(items):
        col = idx % cols
        row = idx // cols
        x = pad + col * cell[0]
        y = header + pad + row * cell[1]
        # cell background
        d.rounded_rectangle([x + 2, y + 2, x + cell[0] - 2, y + cell[1] - 2], radius=10, fill=(20, 28, 40, 255), outline=(46, 60, 80, 255))
        try:
            img = Image.open(path).convert("RGBA")
        except Exception:
            img = Image.new("RGBA", (10, 10), (255, 0, 0, 255))
        tw, th = thumb
        scale = min(tw / img.width, th / img.height, 1.0)
        if scale < 1.0:
            img = img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.Resampling.LANCZOS)
        px = x + (cell[0] - img.width) // 2
        py = y + 8 + (th - img.height) // 2
        # checker only behind the thumbnail area
        chk = checker((max(img.width, 1), max(img.height, 1)))
        sheet.alpha_composite(chk, (px, py))
        sheet.alpha_composite(img, (px, py))
        # label (truncate)
        text = label if len(label) <= 34 else label[:31] + "..."
        bbox = d.textbbox((0, 0), text, font=f_label)
        d.text((x + (cell[0] - (bbox[2] - bbox[0])) // 2, y + cell[1] - 28), text, font=f_label, fill=(214, 224, 238, 255))
    ensure_dir(os.path.dirname(out_path))
    sheet.convert("RGB").save(out_path, "PNG")
    return out_path
