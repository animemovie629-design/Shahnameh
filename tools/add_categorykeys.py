#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""افزودن categoryKey (چهار دستهٔ دانشنامه) به شخصیت‌های characters.json.

دسته‌ها بر پایهٔ نقش هر شخصیت در شاهنامه:
  heroes — پهلوانان و شهریاران
  gods   — ایزدان و نیروهای مینوی (سیمرغ: پرورندهٔ مینوی زال و سیاوش)
  demons — دیوان، اژدهایان و دشمنان
  beasts — جانوران اساطیری (رخش)
"""
import json
import os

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


def main() -> None:
    with open(SRC, "r", encoding="utf-8") as f:
        data = json.load(f)

    counts = {"heroes": 0, "gods": 0, "demons": 0, "beasts": 0}
    for c in data["characters"]:
        if c.get("categoryKey"):
            # idempotent: دستهٔ تعیین‌شدهٔ پیشین (مثلاً ایزد سروش) دست‌نخورده می‌ماند
            counts[c["categoryKey"]] += 1
            continue
        key = category_of(c["id"])
        c["categoryKey"] = key
        c["category"] = key
        counts[key] += 1

    # سازگاری: families/places/timeline دست‌نخورده می‌مانند.
    with open(SRC, "w", encoding="utf-8", newline="") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print("categoryKey counts:", counts)
    for c in data["characters"]:
        if c["categoryKey"] != "heroes":
            print(" ", c["id"], "→", c["categoryKey"])
    assert all(counts[k] > 0 for k in counts), "هر چهار دسته باید شخصیت داشته باشند"
    print("OK")


if __name__ == "__main__":
    main()
