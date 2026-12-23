#!/usr/bin/env python3
"""
تولید تصویر پس‌زمینه توپوگرافی باکیفیت از فلات ایران بزرگ (۱۴۰۰×۱۴۰۰ پیکسل)
با بافت کوهستان‌های البرز، زاگرس، هندوکش، پهنه‌های آبی و خطوط مختصات باستانی.
در مرحله بیلد گیت‌هاب اجرا می‌شود تا حجم مخزن کد کم بماند.
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

W, H = 1400, 1400
OUT_PATH = os.path.join("assets", "iran_terrain_map.png")

# مختصات جغرافیایی (طول و عرض) به پیکسل تصویر (در محدوده x: 0.05..0.95, y: 0.08..0.88)
# این تابع دقیقاً با مختصات فایل map_places.json هماهنگ است.
LON_MIN, LON_MAX = 43.0, 71.0
LAT_MIN, LAT_MAX = 23.0, 43.0

def geo_to_px(lon, lat):
    nx = (lon - LON_MIN) / (LON_MAX - LON_MIN)
    ny = 1.0 - (lat - LAT_MIN) / (LAT_MAX - LAT_MIN)
    px = (0.04 + nx * 0.92) * W
    py = (0.06 + ny * 0.84) * H
    return (px, py)

def generate_map():
    os.makedirs("assets", exist_ok=True)
    # رنگ پایه زمین: قهوه‌ای-خاکی تیره و گرم شبیه نقشه ماهواره‌ای شب/چرم
    base = Image.new("RGBA", (W, H), (28, 25, 19, 255))
    draw = ImageDraw.Draw(base, "RGBA")

    # 1. شبکه خطوط مختصات ظریف
    for lon in range(44, 72, 2):
        p1 = geo_to_px(lon, LAT_MIN)
        p2 = geo_to_px(lon, LAT_MAX)
        draw.line([p1, p2], fill=(212, 175, 55, 14), width=1)
    for lat in range(24, 44, 2):
        p1 = geo_to_px(LON_MIN, lat)
        p2 = geo_to_px(LON_MAX, lat)
        draw.line([p1, p2], fill=(212, 175, 55, 14), width=1)

    # 2. لایه برجستگی کوهستان‌ها (توپوگرافی سایه‌روشن)
    relief = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rdraw = ImageDraw.Draw(relief, "RGBA")

    rng = random.Random(42)
    # رشته‌کوه‌های کلیدی فلات ایران
    mountain_chains = [
        # البرز
        [(48.5, 37.5), (50.0, 36.6), (51.5, 36.1), (53.0, 36.2), (55.0, 36.8), (57.5, 37.4), (59.5, 36.8)],
        # زاگرس
        [(45.5, 37.5), (46.8, 35.5), (48.5, 33.8), (50.2, 32.0), (52.0, 30.2), (54.0, 28.6), (56.5, 27.6)],
        # هندوکش و پامیر
        [(62.0, 35.5), (64.5, 36.0), (67.0, 36.5), (69.5, 37.5), (71.0, 38.5)],
        # کوه‌های مرکزی و قفقاز
        [(44.0, 41.5), (46.5, 40.5), (48.5, 39.5)],
        [(53.0, 33.5), (55.5, 31.8), (58.0, 30.2), (60.5, 28.5)],
    ]

    for chain in mountain_chains:
        for i in range(len(chain) - 1):
            x1, y1 = geo_to_px(*chain[i])
            x2, y2 = geo_to_px(*chain[i + 1])
            steps = 28
            for s in range(steps):
                t = s / steps
                cx = x1 + (x2 - x1) * t + rng.uniform(-18, 18)
                cy = y1 + (y2 - y1) * t + rng.uniform(-18, 18)
                rad = rng.uniform(22, 52)
                # سایه سمت جنوب‌شرقی
                rdraw.ellipse([cx - rad + 5, cy - rad + 6, cx + rad + 5, cy + rad + 6], fill=(12, 10, 8, 55))
                # نور سمت شمال‌غربی (برجستگی قله)
                rdraw.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=(78, 69, 52, 42))
                rdraw.ellipse([cx - rad * 0.45, cy - rad * 0.45, cx + rad * 0.45, cy + rad * 0.45], fill=(108, 96, 72, 32))

    # دشت‌های کویری (کویر لوت و دشت کویر)
    dasht_kavir = [geo_to_px(53.0, 35.0), geo_to_px(56.5, 34.8), geo_to_px(57.2, 33.2), geo_to_px(53.5, 33.5)]
    dasht_lut = [geo_to_px(57.8, 32.0), geo_to_px(59.8, 31.5), geo_to_px(59.5, 29.2), geo_to_px(57.5, 29.8)]
    rdraw.polygon(dasht_kavir, fill=(46, 41, 31, 70))
    rdraw.polygon(dasht_lut, fill=(46, 41, 31, 70))

    relief = relief.filter(ImageFilter.GaussianBlur(radius=14))
    base = Image.alpha_composite(base, relief)

    # 3. پهنه‌های آبی (دریای خزر، خلیج فارس، دریای عمان، دریاچه آرال، هامون و ارومیه)
    water = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wdraw = ImageDraw.Draw(water, "RGBA")

    caspian = [
        geo_to_px(48.8, 43.0), geo_to_px(51.5, 43.0), geo_to_px(53.8, 41.2),
        geo_to_px(53.2, 39.5), geo_to_px(54.1, 38.2), geo_to_px(53.9, 36.8),
        geo_to_px(51.5, 36.6), geo_to_px(49.2, 37.4), geo_to_px(48.6, 39.2),
        geo_to_px(49.6, 40.5), geo_to_px(47.8, 42.2)
    ]
    persian_gulf_oman = [
        geo_to_px(47.8, 30.2), geo_to_px(49.5, 30.3), geo_to_px(51.2, 28.5),
        geo_to_px(53.5, 26.8), geo_to_px(56.3, 27.1), geo_to_px(58.5, 25.6),
        geo_to_px(62.0, 25.1), geo_to_px(66.5, 24.8), geo_to_px(68.0, 23.0),
        geo_to_px(59.5, 23.0), geo_to_px(56.4, 26.2), geo_to_px(54.5, 24.4),
        geo_to_px(51.6, 24.2), geo_to_px(50.8, 26.0), geo_to_px(49.2, 27.8),
        geo_to_px(47.6, 29.5)
    ]
    aral = [
        geo_to_px(58.5, 43.0), geo_to_px(61.5, 43.0), geo_to_px(61.2, 41.6),
        geo_to_px(58.8, 41.5)
    ]
    urmia = [geo_to_px(45.1, 38.2), geo_to_px(45.8, 38.1), geo_to_px(45.9, 37.1), geo_to_px(45.2, 37.2)]
    hamun = [geo_to_px(61.1, 31.4), geo_to_px(61.8, 31.3), geo_to_px(61.7, 30.6), geo_to_px(61.0, 30.7)]

    # هاله ساحلی کم‌عمق
    for poly in [caspian, persian_gulf_oman, aral, urmia, hamun]:
        wdraw.polygon(poly, fill=(38, 66, 78, 180))

    water_blur = water.filter(ImageFilter.GaussianBlur(radius=6))
    base = Image.alpha_composite(base, water_blur)

    # عمق آب با خط ساحلی ظریف
    water_core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wcdraw = ImageDraw.Draw(water_core, "RGBA")
    for poly in [caspian, persian_gulf_oman, aral, urmia, hamun]:
        wcdraw.polygon(poly, fill=(21, 39, 48, 245), outline=(82, 132, 148, 170))
    base = Image.alpha_composite(base, water_core)

    # 4. رودهای بزرگ (جیحون / آمودریـا، سیحون، دجله، فرات و هیرمند)
    rivers = [
        # جیحون (مرز ایران و توران)
        [(69.5, 37.2), (67.2, 37.3), (65.0, 38.2), (62.8, 39.8), (60.6, 41.4), (59.5, 42.3)],
        # دجله و فرات
        [(43.5, 37.0), (44.5, 34.5), (45.8, 32.5), (47.8, 30.2)],
        [(43.0, 35.0), (44.2, 33.2), (46.2, 31.2), (47.8, 30.2)],
        # هیرمند
        [(66.0, 33.5), (64.0, 32.0), (62.2, 31.1), (61.5, 31.0)],
    ]
    r_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rvdraw = ImageDraw.Draw(r_layer, "RGBA")
    for river in rivers:
        pts = [geo_to_px(*p) for p in river]
        rvdraw.line(pts, fill=(68, 118, 134, 165), width=3)
    base = Image.alpha_composite(base, r_layer)

    # 5. مرزهای طبیعی سرزمین‌های شاهنامه (خطوط نرم و محو)
    b_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(b_layer, "RGBA")
    iran_border = [
        geo_to_px(44.5, 39.5), geo_to_px(48.8, 38.8), geo_to_px(50.0, 36.8),
        geo_to_px(54.0, 37.2), geo_to_px(58.5, 37.8), geo_to_px(61.5, 36.5),
        geo_to_px(62.2, 32.5), geo_to_px(61.5, 29.5), geo_to_px(59.0, 25.5),
        geo_to_px(55.5, 26.8), geo_to_px(51.5, 28.2), geo_to_px(48.0, 30.2),
        geo_to_px(45.5, 34.0), geo_to_px(44.5, 39.5)
    ]
    bdraw.line(iran_border, fill=(212, 175, 55, 65), width=2)
    base = Image.alpha_composite(base, b_layer)

    # 6. وینیت (تیره‌شدن ملایم لبه‌های تصویر برای جلوه قاب نقشه)
    vignette = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    vdraw = ImageDraw.Draw(vignette, "RGBA")
    for i in range(60):
        alpha = int((i / 60) ** 2 * 130)
        pad = 60 - i
        vdraw.rectangle([pad, pad, W - pad, H - pad], outline=(14, 12, 9, alpha), width=2)
    base = Image.alpha_composite(base, vignette)

    base.convert("RGB").save(OUT_PATH, "PNG", optimize=True)
    print(f"Generated high-res terrain map at {OUT_PATH} ({W}x{H})")

if __name__ == "__main__":
    generate_map()
