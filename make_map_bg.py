#!/usr/bin/env python3
"""
محافظت از نقشه آماده باکیفیت (assets/iran_terrain_map.png) در مرحله بیلد گیت‌هاب
"""
import os
from PIL import Image

OUT_PATH = os.path.join("assets", "iran_terrain_map.png")

def generate_map():
    os.makedirs("assets", exist_ok=True)
    if os.path.exists(OUT_PATH) and os.path.getsize(OUT_PATH) > 50000:
        print(f"Using pre-made high-res map at {OUT_PATH} ({os.path.getsize(OUT_PATH)} bytes)")
        return
    # فقط در صورتی که تصویر آماده وجود نداشته باشد یک پس‌زمینه تیره می‌سازد
    img = Image.new("RGB", (1024, 1024), (21, 19, 14))
    img.save(OUT_PATH, "PNG")
    print("Created fallback dark map.")

if __name__ == "__main__":
    generate_map()
