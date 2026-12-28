#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""افزودن categoryKey (چهار دستهٔ دانشنامه) به شخصیت‌های characters.json.

دسته‌ها بر پایهٔ نقش هر شخصیت در شاهنامه:
  heroes — پهلوانان و شهریاران
  gods   — ایزدان و نیروهای مینوی (سیمرغ: پرورندهٔ مینوی زال و سیاوش)
  demons — دیوان، اژدهایان و دشمنان
  beasts — جانوران اساطیری (رخش)

همچنین در همین مرحلهٔ آماده‌سازی داده، پس‌زمینهٔ توپوگرافی اطلس نقشه
(assets/iran_terrain_map.png) با make_map_bg.py ساخته می‌شود — اینجا Pillow
در CI نصب شده و خروجی در مخزن ذخیره نمی‌شود تا حجم مخزن کد کم بماند.
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "characters.json")

DEMONS = {"zahhak", "akvan", "afrasiyab", "garsivaz", "shaghad"}
GODS = {"simorgh"}
BEASTS = {"rakhsh"}


def category_of(cid: str) -> str:
    if cid in GODS:
        return "gods"
    if cid in BEASTS:
        return "beasts"
    if cid in DEMONS:
        return "demons"
    return "heroes"


def generate_map_background() -> None:
    """ساخت پس‌زمینهٔ توپوگرافی اطلس (assets/iran_terrain_map.png)."""
    script = os.path.join(ROOT, "make_map_bg.py")
    if not os.path.exists(script):
        print("make_map_bg.py پیدا نشد — پس‌زمینهٔ نقشه ساخته نشد.")
        return
    root_added = False
    if ROOT not in sys.path:
        sys.path.insert(0, ROOT)
        root_added = True
    try:
        import make_map_bg  # noqa: E402  (هم‌پوشه در ریشهٔ مخزن)

        old = os.getcwd()
        os.chdir(ROOT)  # OUT_PATH در make_map_bg نسبی است
        try:
            make_map_bg.generate_map()
        finally:
            os.chdir(old)
    finally:
        if root_added:
            sys.path.remove(ROOT)
    out = os.path.join(ROOT, "assets", "iran_terrain_map.png")
    if not os.path.exists(out):
        raise SystemExit("FATAL: iran_terrain_map.png ساخته نشد.")
    print("پس‌زمینهٔ توپوگرافی اطلس آماده است.")


def main() -> None:
    with open(SRC, "r", encoding="utf-8") as f:
        data = json.load(f)

    # دسته‌های پایهٔ اپ + هر دستهٔ تازهٔ دانشنامهٔ پژوهشی (enemies/women/wise/
    # mythical/...) باید شمرده شوند — دادهٔ پژوهشی دسته‌های بیشتری دارد.
    BASE_KEYS = ["heroes", "gods", "demons", "beasts"]
    counts = {k: 0 for k in BASE_KEYS}
    for c in data["characters"]:
        if c.get("categoryKey"):
            # idempotent: دستهٔ تعیین‌شدهٔ پیشین (مثلاً ایزد سروش) دست‌نخورده می‌ماند
            counts[c["categoryKey"]] = counts.get(c["categoryKey"], 0) + 1
            continue
        key = category_of(c["id"])
        c["categoryKey"] = key
        c["category"] = key
        counts[key] = counts.get(key, 0) + 1

    # سازگاری: families/places/timeline دست‌نخورده می‌مانند.
    with open(SRC, "w", encoding="utf-8", newline="") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print("categoryKey counts:", counts)
    for c in data["characters"]:
        if c["categoryKey"] != "heroes":
            print(" ", c["id"], "→", c["categoryKey"])
    assert all(counts[k] > 0 for k in BASE_KEYS), "هر چهار دستهٔ پایه باید شخصیت داشته باشند"
    extra = {k: v for k, v in counts.items() if k not in BASE_KEYS}
    if extra:
        print("دسته‌های افزودهٔ دانشنامهٔ پژوهشی:", extra)
    generate_map_background()
    print("OK")


if __name__ == "__main__":
    main()
