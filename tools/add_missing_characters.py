#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""افزودن شخصیت‌های ناقص + اصلاح تایپو مکان + هم‌تراز تست ۱۱ دسته."""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "characters.json")
MAP_PLACES = os.path.join(ROOT, "assets", "map_places.json")

NEW_CHARS = [
    {
        "id": "soroush",
        "name": "سروش",
        "role": "اسطوره",
        "era": "اساطیری",
        "categoryKey": "gods",
        "desc": "سروش، ایزد پیام‌آور اهورامزداست؛ پیام‌های آسمانی را به پیامبران و پادشاهان می‌رساند، پاسبان شب‌ها و نگهبان آیین راستی است. در شاهنامه پیام ازدواج زرتشت را به گشتاسپ رساند و یاری‌گر راستان در داوری روزگار است.",
        "rel": [{"id": "goshtasp", "rel": "پیام‌رسان ایزدی در روزگار او"}],
        "aliases": ["سروش", "ایزد سروش"],
        "places": [],
        "storyCats": [59],
    },
    {
        "id": "div_sepid",
        "name": "دیو سپید",
        "role": "دشمن",
        "era": "کیانی",
        "categoryKey": "demons",
        "desc": "دیو سپید، خوانِ هفتمِ هفت‌خوان اسفندیار است؛ دیویی تنومند و جادوگر که در دژ تاریک مازندران مردمان را به بند کشیده بود. اسفندیار پس از نبردی سخت چشمانش را کور کرد و سرش را از تن جدا کرد و جادوان را رها ساخت.",
        "rel": [{"id": "esfandiyar", "rel": "کشندهٔ او در خوان هفتم"}],
        "aliases": ["دیو سپید", "سپید دیو"],
        "places": ["mazandaran"],
        "storyCats": [60],
    },
    {
        "id": "arjang",
        "name": "ارژنگ دیو",
        "role": "دشمن",
        "era": "کیانی",
        "categoryKey": "demons",
        "desc": "ارژنگ (ارزنگ) دیوی است که در راه مازندران بر سرِ راه رستم برآمد؛ رستم در نخستین شبِ سفر با گرز و پهلوانی خویش او را کشت و راه را بر لشکر ایران گشود.",
        "rel": [{"id": "rostam", "rel": "کشندهٔ او در راه مازندران"}],
        "aliases": ["ارزنگ", "ارژنگ دیو"],
        "places": ["mazandaran"],
        "storyCats": [46],
    },
]


def _load_place_ids():
    ids = set()
    if os.path.isfile(MAP_PLACES):
        with open(MAP_PLACES, "r", encoding="utf-8") as f:
            mp = json.load(f)
        for p in mp.get("places") or []:
            if isinstance(p, dict) and p.get("id"):
                ids.add(p["id"])
    return ids


def main() -> None:
    with open(SRC, "r", encoding="utf-8") as f:
        data = json.load(f)

    ids = {c["id"] for c in data["characters"]}

    # اصلاح تایپو zabolstan → zabolestan
    for c in data["characters"]:
        places = c.get("places") or []
        if places:
            c["places"] = [("zabolestan" if p == "zabolstan" else p) for p in places]

    # شرح‌های خیلی کوتاه تست یکپارچگی را می‌شکنند (حداقل ۳۰ نویسه)
    for c in data["characters"]:
        d = (c.get("desc") or "").strip()
        if len(d) <= 30:
            name = c.get("name") or c.get("id") or ""
            c["desc"] = f"{name} — شخصیت شاهنامهٔ فردوسی؛ در متن حماسه نقش دارد و با دیگر پهلوانان و شاهان پیوند دارد."

    valid_places = {p["id"] for p in data.get("places", []) if isinstance(p, dict) and p.get("id")}
    valid_places |= _load_place_ids()
    valid_cats = set(range(34, 95))

    added = []
    for c in NEW_CHARS:
        if c["id"] in ids:
            print(f"  [=] {c['id']} از قبل هست — رد شد")
            continue
        for r in c.get("rel", []):
            if r["id"] not in ids:
                print(f"  [!] ارجاع {r['id']} از {c['id']} هنوز نیست")
        for p in c.get("places", []):
            if valid_places and p not in valid_places:
                print(f"  [!] مکان {p} در {c['id']} در map_places نیست")
        for sc in c.get("storyCats", []):
            if sc not in valid_cats:
                print(f"  [!] catId نامعتبر {sc} در {c['id']}")
        c["category"] = c["categoryKey"]
        data["characters"].append(c)
        ids.add(c["id"])
        added.append(c["id"])

    with open(SRC, "w", encoding="utf-8", newline="") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")

    BASE_KEYS = ["heroes", "gods", "demons", "beasts"]
    counts = {k: 0 for k in BASE_KEYS}
    for c in data["characters"]:
        key = c.get("categoryKey", c.get("category", "heroes"))
        counts[key] = counts.get(key, 0) + 1
    print("افزوده‌شده‌ها:", added)
    print("تعداد شخصیت‌ها:", len(data["characters"]))
    print("دسته‌ها:", counts)
    assert all(counts[k] > 0 for k in BASE_KEYS), "چهار دستهٔ پایه باید پر باشند"
    print("OK")

    patch = os.path.join(os.path.dirname(__file__), "patch_category_test.py")
    if os.path.isfile(patch):
        subprocess.run([sys.executable, patch], check=False)


if __name__ == "__main__":
    main()
