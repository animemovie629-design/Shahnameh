#!/usr/bin/env python3
"""
تولید نقشه توپوگرافی باکیفیت و واقع‌گرایانه ایران بزرگ برای اطلس جغرافیایی شاهنامه
خروجی: assets/iran_terrain_map.png (رزولوشن 2048x2048 با سایه‌روشن کوهستان‌ها و پهنه‌های آبی)
دارای تابع generate_map() برای سازگاری کامل با tools/add_categorykeys.py
"""
import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 2048, 2048
OUT_PATH = os.path.join("assets", "iran_terrain_map.png")

def to_px(nx, ny):
    return (nx * W, ny * H)

def generate_map():
    os.makedirs("assets", exist_ok=True)
    rng = np.random.default_rng(42)

    # ۱) پایه توپوگرافی چندمقیاسی فلات ایران
    elevation = np.zeros((H, W), dtype=np.float32)
    for scale, weight in [(16, 0.35), (32, 0.25), (64, 0.20), (128, 0.12), (256, 0.08)]:
        small = rng.normal(0.0, 1.0, (scale, scale)).astype(np.float32)
        img_n = Image.fromarray(((small - small.min()) / (small.max() - small.min() + 1e-6) * 255).astype(np.uint8))
        img_n = img_n.resize((W, H), Image.Resampling.BICUBIC)
        elevation += (np.asarray(img_n, dtype=np.float32) / 255.0) * weight

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32) / W

    def add_ridge(x1, y1, x2, y2, width, height):
        nonlocal elevation
        dx, dy = x2 - x1, y2 - y1
        length_sq = dx * dx + dy * dy + 1e-8
        t = np.clip(((xx - x1) * dx + (yy - y1) * dy) / length_sq, 0.0, 1.0)
        proj_x = x1 + t * dx
        proj_y = y1 + t * dy
        dist = np.sqrt((xx - proj_x) ** 2 + (yy - proj_y) ** 2)
        ridge = np.exp(-(dist ** 2) / (2.0 * (width ** 2))) * height
        detail = np.sin(xx * 95.0 + yy * 70.0) * 0.15 + np.cos(xx * 140.0 - yy * 110.0) * 0.15
        elevation += ridge * (1.0 + detail)

    # رشته‌کوه البرز
    add_ridge(0.32, 0.33, 0.46, 0.36, 0.022, 0.65)
    add_ridge(0.46, 0.36, 0.58, 0.35, 0.020, 0.55)
    # قله دماوند
    add_ridge(0.465, 0.365, 0.475, 0.372, 0.012, 0.45)

    # رشته‌کوه زاگرس
    add_ridge(0.28, 0.28, 0.37, 0.48, 0.032, 0.62)
    add_ridge(0.37, 0.48, 0.52, 0.69, 0.034, 0.60)
    add_ridge(0.52, 0.69, 0.62, 0.75, 0.025, 0.45)

    # رشته‌کوه هندوکش و پامیر
    add_ridge(0.76, 0.45, 0.87, 0.34, 0.032, 0.78)
    add_ridge(0.84, 0.36, 0.96, 0.25, 0.038, 0.85)

    # کوه‌های خراسان و کپه‌داغ
    add_ridge(0.57, 0.34, 0.68, 0.38, 0.020, 0.45)

    # کوه‌های قفقاز و آناتولی
    add_ridge(0.16, 0.14, 0.34, 0.24, 0.030, 0.65)

    def add_basin(cx, cy, rx, ry, depth):
        nonlocal elevation
        d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
        elevation -= np.exp(-d * 1.5) * depth

    add_basin(0.52, 0.48, 0.09, 0.07, 0.25)
    add_basin(0.61, 0.58, 0.07, 0.08, 0.25)
    add_basin(0.24, 0.48, 0.08, 0.12, 0.30)
    add_basin(0.66, 0.22, 0.14, 0.12, 0.22)

    # سایه‌روشن سه‌بعدی ارتفاعات (Hillshade)
    dy_e, dx_e = np.gradient(elevation * 18.0)
    azimuth = math.radians(315.0)
    altitude = math.radians(42.0)
    slope = np.pi / 2.0 - np.arctan(np.sqrt(dx_e ** 2 + dy_e ** 2))
    aspect = np.arctan2(-dx_e, dy_e)
    shaded = (
        np.sin(altitude) * np.sin(slope)
        + np.cos(altitude) * np.cos(slope) * np.cos(azimuth - aspect)
    )
    shaded = np.clip((shaded + 0.3) / 1.3, 0.15, 1.0)

    elev_norm = np.clip((elevation - 0.15) / 1.15, 0.0, 1.0)

    r_land = (34 + elev_norm * 48) * shaded + (elev_norm ** 2.2) * 32
    g_land = (30 + elev_norm * 40) * shaded + (elev_norm ** 2.2) * 24
    b_land = (22 + elev_norm * 24) * shaded + (elev_norm ** 2.2) * 10

    land_rgb = np.stack([
        np.clip(r_land, 16, 145),
        np.clip(g_land, 14, 125),
        np.clip(b_land, 10, 88),
    ], axis=-1).astype(np.uint8)

    # ۲) پهنه‌های آبی واقعی
    water_mask = Image.new("L", (W, H), 0)
    draw_w = ImageDraw.Draw(water_mask)

    def poly_norm(pts):
        return [to_px(x, y) for x, y in pts]

    # دریای کاسپین (دریای گیلان)
    caspian = [
        (0.325, 0.11), (0.365, 0.10), (0.395, 0.13), (0.405, 0.18),
        (0.390, 0.22), (0.425, 0.23), (0.415, 0.26), (0.405, 0.31),
        (0.418, 0.345), (0.385, 0.352), (0.355, 0.335), (0.345, 0.295),
        (0.355, 0.260), (0.332, 0.220), (0.320, 0.165),
    ]
    draw_w.polygon(poly_norm(caspian), fill=255)

    # خلیج فارس و تنگه هرمز و دریای عمان
    persian_gulf = [
        (0.285, 0.565), (0.320, 0.585), (0.365, 0.625), (0.415, 0.675),
        (0.465, 0.715), (0.515, 0.742), (0.555, 0.735), (0.578, 0.752),
        (0.615, 0.778), (0.680, 0.795), (0.760, 0.815), (0.830, 0.840),
        (0.830, 0.990), (0.530, 0.990), (0.545, 0.835), (0.562, 0.785),
        (0.525, 0.788), (0.470, 0.782), (0.420, 0.748), (0.365, 0.715),
        (0.315, 0.655), (0.280, 0.595),
    ]
    draw_w.polygon(poly_norm(persian_gulf), fill=255)

    # دریاچه آرال
    aral = [
        (0.555, 0.085), (0.605, 0.080), (0.620, 0.125),
        (0.595, 0.165), (0.550, 0.155), (0.545, 0.115),
    ]
    draw_w.polygon(poly_norm(aral), fill=255)

    # دریاچه هامون (کیانسه)
    draw_w.ellipse([to_px(0.675, 0.635), to_px(0.702, 0.668)], fill=230)

    # دریاچه ارومیه
    draw_w.ellipse([to_px(0.295, 0.275), to_px(0.318, 0.312)], fill=235)

    # دریای سیاه و مدیترانه
    black_sea = [(0.01, 0.06), (0.19, 0.08), (0.21, 0.15), (0.08, 0.17), (0.01, 0.14)]
    draw_w.polygon(poly_norm(black_sea), fill=255)
    med_sea = [(0.01, 0.34), (0.12, 0.35), (0.11, 0.52), (0.01, 0.55)]
    draw_w.polygon(poly_norm(med_sea), fill=255)

    water_soft = water_mask.filter(ImageFilter.GaussianBlur(radius=9))
    water_arr = np.asarray(water_soft, dtype=np.float32) / 255.0

    coastal_glow = np.sin(water_arr * np.pi) * 0.35
    r_sea = 14 + coastal_glow * 38
    g_sea = 34 + coastal_glow * 62
    b_sea = 52 + coastal_glow * 78

    sea_rgb = np.stack([
        np.clip(r_sea, 10, 95),
        np.clip(g_sea, 24, 130),
        np.clip(b_sea, 38, 165),
    ], axis=-1).astype(np.uint8)

    alpha = water_arr[:, :, None]
    combined = (land_rgb.astype(np.float32) * (1.0 - alpha) + sea_rgb.astype(np.float32) * alpha).astype(np.uint8)
    final_img = Image.fromarray(combined, mode="RGB")

    # ۳) خط ساحلی ظریف
    contour = water_mask.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.GaussianBlur(radius=1.2))
    contour_arr = np.asarray(contour, dtype=np.float32) / 255.0
    img_arr = np.asarray(final_img, dtype=np.float32)
    img_arr[:, :, 0] = np.clip(img_arr[:, :, 0] + contour_arr * 55, 0, 255)
    img_arr[:, :, 1] = np.clip(img_arr[:, :, 1] + contour_arr * 72, 0, 255)
    img_arr[:, :, 2] = np.clip(img_arr[:, :, 2] + contour_arr * 78, 0, 255)
    final_img = Image.fromarray(img_arr.astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(final_img)

    # ۴) رودهای شاهنامه
    rivers = [
        [(0.86, 0.33), (0.81, 0.33), (0.76, 0.335), (0.71, 0.34), (0.66, 0.27), (0.61, 0.21), (0.585, 0.155)],
        [(0.88, 0.21), (0.79, 0.18), (0.71, 0.15), (0.61, 0.115)],
        [(0.80, 0.52), (0.75, 0.58), (0.715, 0.635), (0.692, 0.652)],
        [(0.21, 0.28), (0.235, 0.39), (0.25, 0.49), (0.285, 0.565)],
        [(0.16, 0.32), (0.20, 0.44), (0.245, 0.52), (0.285, 0.565)],
        [(0.36, 0.51), (0.34, 0.56), (0.315, 0.60)],
    ]

    for rv in rivers:
        pts = poly_norm(rv)
        draw.line(pts, fill=(48, 108, 134), width=5, joint="curve")
        draw.line(pts, fill=(76, 152, 182), width=2, joint="curve")

    # ۵) شبکه مختصات ظریف
    grid_overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    g_draw = ImageDraw.Draw(grid_overlay)
    step = W // 12
    for i in range(1, 12):
        g_draw.line([(i * step, 0), (i * step, H)], fill=(212, 175, 55, 22), width=1)
        g_draw.line([(0, i * step), (W, i * step)], fill=(212, 175, 55, 22), width=1)

    # ۶) وینیت لبه‌ها
    vignette = np.sqrt(((xx - 0.5) * 1.35) ** 2 + ((yy - 0.5) * 1.35) ** 2)
    vig_factor = np.clip(1.15 - vignette * 0.45, 0.58, 1.0)[:, :, None]
    final_arr = (np.asarray(final_img, dtype=np.float32) * vig_factor).astype(np.uint8)
    final_rgba = Image.fromarray(final_arr, mode="RGB").convert("RGBA")
    final_rgba = Image.alpha_composite(final_rgba, grid_overlay)

    final_rgba.convert("RGB").save(OUT_PATH, "PNG", optimize=True)
    print(f"Generated high-detail 2048x2048 topographic map at {OUT_PATH}")

if __name__ == "__main__":
    generate_map()
