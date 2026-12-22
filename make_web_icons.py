# -*- coding: utf-8 -*-
"""
make_web_icons.py — ساخت آیکون‌های نسخهٔ وب (PWA) از آیکون اصلی اپلیکیشن
ورودی:  assets/icon/icon.png (خروجی make_icon.py — در CI پیش از این اسکریپت اجرا می‌شود)
خروجی:
  web/icons/icon-192.png          آیکون معمولی PWA
  web/icons/icon-512.png          آیکون معمولی PWA
  web/icons/maskable-512.png      آیکون maskable با حاشیهٔ امن
  web/icons/apple-touch-icon.png  ۱۸۰×۱۸۰ مات — برای «افزودن به صفحهٔ اصلی» در سافاری iOS
  web/icons/favicon-64.png        فوآیکون مرورگر
"""
import os
import sys

from PIL import Image

SRC = "assets/icon/icon.png"
OUT_DIR = "web/icons"
THEME = (27, 54, 93)  # #1B365D — سرمه‌ای تم اپلیکیشن


def main():
    if not os.path.exists(SRC):
        print(f"ERROR: source icon not found: {SRC} (run make_icon.py first)")
        sys.exit(1)
    os.makedirs(OUT_DIR, exist_ok=True)
    src = Image.open(SRC).convert("RGBA")

    def save(img, name):
        path = os.path.join(OUT_DIR, name)
        img.save(path, "PNG")
        print(f"saved: {path} ({img.size[0]}x{img.size[1]})")

    # آیکون‌های معمولی
    save(src.resize((192, 192), Image.LANCZOS), "icon-192.png")
    save(src.resize((512, 512), Image.LANCZOS), "icon-512.png")

    # maskable: کل بوم با رنگ تم پُر می‌شود و آیکون در ۸۰٪ مرکز می‌نشیند
    canvas = Image.new("RGBA", (512, 512), THEME + (255,))
    inner = src.resize((410, 410), Image.LANCZOS)
    canvas.paste(inner, ((512 - 410) // 2, (512 - 410) // 2), inner)
    save(canvas, "maskable-512.png")

    # apple-touch-icon: iOS پس‌زمینهٔ شفاف را سیاه نشان می‌دهد — پس کاملاً مات می‌سازیم
    apple = Image.new("RGBA", (180, 180), THEME + (255,))
    inner = src.resize((180, 180), Image.LANCZOS)
    apple.paste(inner, (0, 0), inner)
    save(apple.convert("RGB"), "apple-touch-icon.png")

    # فوآیکون
    save(src.resize((64, 64), Image.LANCZOS), "favicon-64.png")

    print("Web icons done.")


if __name__ == "__main__":
    main()
