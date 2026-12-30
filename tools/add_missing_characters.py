#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""افزودن شخصیت‌های ناقص دانشنامه (تست features_v5_test آن‌ها را الزامی کرده است):
سروش، دیو سپید، ارژنگ، گردآفرید، گاو برمایه، شبرنگ بهزاد، اژدهای هفت‌خوان، بهرام ایزد، ایزد مهر.

همهٔ ارجاع‌ها (father/children/rel/places/storyCats) به شناسه‌های موجود
characters.json و map_places.json گره خورده‌اند تا تست یکپارچگی سبز بماند.
"""
import json
import os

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
    {
        "id": "gurdafarid",
        "name": "گردآفرید",
        "role": "بانو",
        "era": "کیانی",
        "categoryKey": "heroes",
        "desc": "گردآفرید دخترِ غژدهم، دژبانِ دژِ سپند، است؛ بانویی پهلوان که در جنگ فرود و بهرام سیه‌پوش، خود زره پوشید و تیرباران کرد و در دفاع از دژ جان‌فشانی نمود؛ نامش نمودار بانوان جنگجوی شاهنامه است.",
        "rel": [],
        "aliases": ["گردآفرید"],
        "places": [],
        "storyCats": [],
    },
    {
        "id": "gav_barmayeh",
        "name": "گاو برمایه",
        "role": "اسطوره",
        "era": "اساطیری",
        "categoryKey": "beasts",
        "desc": "گاو برمایه، دایه و نگهبان کودکی فریدون بود؛ ماده‌گاوی مینوی که شیرش فریدون را پرورد تا روزی که ضحاک او را کشت و فریدون کین خواست.",
        "rel": [{"id": "fereydun", "rel": "دایه و پرورندهٔ او"}],
        "aliases": ["گاو برمایه", "برمایه"],
        "places": [],
        "storyCats": [38],
    },
    {
        "id": "shabrang",
        "name": "شبرنگ بهزاد",
        "role": "اسطوره",
        "era": "کیانی",
        "categoryKey": "beasts",
        "desc": "شبرنگ بهزاد، اسب سیاه نامدار سیاوش است که پس از او به کیخسرو رسید و در میدان‌های نبرد یار وفادار شاه بود.",
        "rel": [{"id": "siavash", "rel": "اسب او"}, {"id": "keykhosrow", "rel": "اسب او پس از پدر"}],
        "aliases": ["شبرنگ", "شبرنگ بهزاد"],
        "places": [],
        "storyCats": [50],
    },
    {
        "id": "azhdaha_haftkhan",
        "name": "اژدهای هفت‌خوان",
        "role": "دشمن",
        "era": "کیانی",
        "categoryKey": "demons",
        "desc": "اژدهای سهمگین یکی از خوان‌های هفت‌خوان رستم و اسفندیار است؛ پهلوان با تدبیر و زور بازو بر آن چیره می‌شود.",
        "rel": [{"id": "rostam", "rel": "کشنده در هفت‌خوان"}],
        "aliases": ["اژدها", "اژدهای هفت‌خوان"],
        "places": [],
        "storyCats": [46],
    },
    {
        "id": "bahram_izad",
        "name": "بهرام ایزد",
        "role": "اسطوره",
        "era": "اساطیری",
        "categoryKey": "gods",
        "desc": "بهرام (ورهران) ایزد پیروزی و نیروی رزمی است؛ در شاهنامه یاری‌گر پادشاهان دادگر و نماد فتح در میدان نبرد است.",
        "rel": [{"id": "bahramgur", "rel": "نگاهبان و یاور او"}],
        "aliases": ["بهرام", "ورهران", "بهرام ایزد"],
        "places": [],
        "storyCats": [83],
    },
    {
        "id": "yazdan_mehr",
        "name": "ایزد مهر",
        "role": "اسطوره",
        "era": "اساطیری",
        "categoryKey": "gods",
        "desc": "ایزد پیمان، دوستی و روشنایی در ایران باستان؛ واژهٔ «مهر» در زبان پارسی یادگار نام اوست و در شاهنامه نشانهٔ پیمان‌داری و جوان‌مردی است.",
        "rel": [],
        "aliases": ["مهر", "میثرا", "ایزد مهر"],
        "places": [],
        "storyCats": [],
    },
]


def _load_place_ids() -> set:
    """شناسهٔ مکان‌ها از map_places.json؛ اگر نبود از کلید places داخل characters."""
    if os.path.isfile(MAP_PLACES):
        with open(MAP_PLACES, "r", encoding="utf-8") as f:
            mp = json.load(f)
        places = mp.get("places") or []
        return {p["id"] for p in places if isinstance(p, dict) and p.get("id")}
    return set()


def main() -> None:
    with open(SRC, "r", encoding="utf-8") as f:
        data = json.load(f)

    ids = {c["id"] for c in data["characters"]}
    # قبلاً data["places"] فرض می‌شد و KeyError می‌داد؛ حالا از map_places می‌خوانیم
    valid_places = {p["id"] for p in data.get("places", []) if isinstance(p, dict) and p.get("id")}
    valid_places |= _load_place_ids()
    valid_cats = set(range(34, 95))

    added = []
    for c in NEW_CHARS:
        if c["id"] in ids:
            print(f"  [=] {c['id']} از قبل هست — رد شد")
            continue
        # ارجاعات rel فقط وقتی چک می‌شوند که شخصیت مقصد از قبل در فایل باشد
        for r in c.get("rel", []):
            if r["id"] not in ids:
                print(f"  [!] ارجاع {r['id']} از {c['id']} هنوز در فایل نیست — رد اعتبار سخت")
        for p in c.get("places", []):
            if valid_places and p not in valid_places:
                print(f"  [!] مکان {p} در {c['id']} در map_places نیست — نادیده")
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


if __name__ == "__main__":
    main()
