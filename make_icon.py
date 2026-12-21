# -*- coding: utf-8 -*-
"""
make_icon.py — ساخت آیکون اپلیکیشن شاهنامه (شمسه هشت‌پر ایرانی)
خروجی: assets/icon/icon.png (۱۰۲۴×۱۰۲۴) و assets/icon/icon_foreground.png
این فایل در CI اجرا می‌شود تا فایل باینری آیکون در ریپو ذخیره نشود.
"""
import math
import os

from PIL import Image, ImageDraw

os.makedirs("assets/icon", exist_ok=True)

NAVY = (20, 33, 61)
NAVY_DARK = (13, 22, 41)
GOLD = (212, 175, 55)
GOLD_LIGHT = (243, 220, 130)
GOLD_DARK = (156, 122, 32)


def eight_point_star(cx, cy, r_outer, r_inner_ratio=0.42, rotation=0.0):
    """مختصات شمسه هشت‌پر (اشتراک دو مربع ۴۵ درجه چرخیده)."""
    pts = []
    n = 16
    for i in range(n):
        angle = rotation + (math.pi * i) / (n / 2)
        if i % 2 == 0:
            r = r_outer
        else:
            r = r_outer * r_inner_ratio * 1.55
        pts.append((cx + r * math.sin(angle), cy - r * math.cos(angle)))
    return pts


def make_base(size, transparent_bg=False):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0) if transparent_bg else NAVY + (255,))
    d = ImageDraw.Draw(img)
    c = size / 2

    if not transparent_bg:
        # پس‌زمینه با سایه‌روشن شعاعی نرم
        for i in range(int(c), 0, -1):
            t = 1 - i / c
            col = tuple(int(NAVY[k] + (NAVY_DARK[k] - NAVY[k]) * (1 - t)) for k in range(3)) + (255,)
            d.ellipse([c - i, c - i, c + i, c + i], fill=col)

        # حلقه‌های تزیینی طلایی
        ring1 = size * 0.415
        ring2 = size * 0.365
        d.ellipse([c - ring1, c - ring1, c + ring1, c + ring1], outline=GOLD_DARK + (255,), width=max(2, size // 90))
        d.ellipse([c - ring2, c - ring2, c + ring2, c + ring2], outline=GOLD + (255,), width=max(2, size // 60))

    # شمسه بیرونی
    outer = eight_point_star(c, c, size * 0.30)
    d.polygon(outer, fill=GOLD + (255,), outline=GOLD_DARK + (255,), width=max(2, size // 110))

    # شمسه میانی (۴۵ درجه چرخیده، روشن‌تر)
    inner = eight_point_star(c, c, size * 0.185, rotation=math.pi / 8)
    d.polygon(inner, fill=GOLD_LIGHT + (255,), outline=GOLD_DARK + (255,), width=max(2, size // 130))

    # هسته مرکزی
    core_r = size * 0.055
    d.ellipse([c - core_r, c - core_r, c + core_r, c + core_r], fill=GOLD_DARK + (255,))
    core_r2 = size * 0.03
    d.ellipse([c - core_r2, c - core_r2, c + core_r2, c + core_r2], fill=GOLD_LIGHT + (255,))

    # چهار نقطه تزیینی اطراف
    for ang in (0, math.pi / 2, math.pi, 3 * math.pi / 2):
        x = c + size * 0.335 * math.sin(ang)
        y = c - size * 0.335 * math.cos(ang)
        r = size * 0.014
        d.ellipse([x - r, y - r, x + r, y + r], fill=GOLD + (255,))

    return img


def main():
    icon = make_base(1024)
    icon.save("assets/icon/icon.png")

    # آیکون foreground اندروید adaptive: محتوا در ناحیه امن (۶۶٪) با پس‌زمینه شفاف
    fg = make_base(1024, transparent_bg=True)
    scale = 0.82
    fg = fg.resize((int(1024 * scale), int(1024 * scale)), Image.LANCZOS)
    canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    off = (1024 - fg.size[0]) // 2
    canvas.paste(fg, (off, off), fg)
    canvas.save("assets/icon/icon_foreground.png")

    print("Icons saved: assets/icon/icon.png, assets/icon/icon_foreground.png")


if __name__ == "__main__":
    main()
