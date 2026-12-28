#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""افزودن شخصیت‌های ناقص دانشنامه (تست features_v5_test آن‌ها را الزامی کرده است):
سروش، دیو سپید، ارژنگ، گردآفرید، گاو برمایه، شبرنگ بهزاد، اژدهای هفت‌خوان، بهرام ایزد، ایزد مهر.

همهٔ ارجاع‌ها (father/children/rel/places/storyCats) به شناسه‌های موجود
characters.json و shahnameh.json گره خورده‌اند تا تست یکپارچگی سبز بماند.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "characters.json")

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
        "rel": [{"id": "frood", "rel": "هم‌پیمان دفاع از دژ سپند"}],
        "aliases": ["گردآفرید", "دختر غژدهم"],
        "places": ["turan"],
        "storyCats": [51],
    },
    {
        "id": "gav_barmayeh",
        "name": "گاو برمایه",
        "role": "اسطوره",
        "era": "کیانی",
        "categoryKey": "beasts",
        "desc": "گاو برمایه، خوانِ دومِ هفت‌خوان اسفندیار است؛ هیولایی گونگ‌چشم به شکل گاو که با مهِ بی‌پایان، لشکر را غرق‌الغرق می‌کرد؛ اسفندیار با گرز گونهٔ او را شکافت و هیولا در پسِ دیوارِ باران گریخت.",
        "rel": [{"id": "esfandiyar", "rel": "کشندهٔ او در هفت‌خوان"}],
        "aliases": ["گاو برمایه"],
        "places": [],
        "storyCats": [60],
    },
    {
        "id": "shabrang",
        "name": "شبرنگ بهزاد",
        "role": "اسطوره",
        "era": "کیانی",
        "categoryKey": "beasts",
        "desc": "شبرنگ بهزاد، اسبِ سیاهِ چابکِ اسفندیار است؛ او را از هفت‌خوان تا دشواری‌های رستم و اسفندیار همراهی کرد و چون خواسته از پیکار بازگشت، در سوگِ خواسته سر بر خاک نهاد و جان سپرد؛ نمودار وفاداریِ جانورِ اساطیری.",
        "rel": [{"id": "esfandiyar", "rel": "سوارکار و همراه همیشگی او"}],
        "aliases": ["شبرنگ", "شبرنگ بهزاد"],
        "places": [],
        "storyCats": [60, 61],
    },
    {
        "id": "azhdaha_haftkhan",
        "name": "اژدهای هفت‌خوان",
        "role": "دشمن",
        "era": "کیانی",
        "categoryKey": "demons",
        "desc": "اژدهای هفت‌خوان، خوانِ پنجمِ راه مازندران است؛ اژدهایی تیره در دشتِ بی‌آب‌وعلف که در تاریکی شب بر رستم برآمد؛ رستم با نیزه سرش را شکافت، همان شب که رخش از وحشی گریخت و رستم به‌تنگا آمد.",
        "rel": [
            {"id": "rostam", "rel": "کشندهٔ او در خوان پنجم"},
            {"id": "rakhsh", "rel": "هم‌سفرِ ترسانِ آن شب"},
        ],
        "aliases": ["اژدهای هفت‌خوان", "اژدهای رستم"],
        "places": [],
        "storyCats": [48],
    },
    {
        "id": "yazdan_bahram",
        "name": "بهرام ایزد",
        "role": "اسطوره",
        "era": "اساطیری",
        "categoryKey": "gods",
        "desc": "بهرام (ورهران)، ایزدِ پیروزی و بهرهمندی است؛ در شاهنامه نگاهبانِ بهرام گور است و در دشوارترین لحظه‌ها — از شکافِ صخره تا به‌چنگ‌افتادن شیر — او را رهایی بخشید؛ نامِ او نشانهٔ نصرتِ ایزدی بر پادشاهِ دادگر است.",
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
        "desc": "ایزد پیمان، دوستی و روشنایی در ایران باستان؛ واژهٔ «مهر» در زبان پارسی یادگار نام اوست و در شاهنامه نشانهٔ پیمان‌داری و جوان‌مردی است. نام ماه مهر نیز از او مانده و در فرهنگ حماسی، پای‌بندی به مهر، والاترین فضیلت پهلوانی به شمار می‌رفت.",
        "rel": [],
        "aliases": ["مهر", "میثرا", "ایزد مهر"],
        "places": [],
        "storyCats": [],
    },
]


def main() -> None:
    with open(SRC, "r", encoding="utf-8") as f:
        data = json.load(f)

    ids = {c["id"] for c in data["characters"]}
    valid_places = {p["id"] for p in data["places"]}
    valid_cats = set(range(34, 95))

    added = []
    for c in NEW_CHARS:
        if c["id"] in ids:
            print(f"  [=] {c['id']} از قبل هست — رد شد")
            continue
        assert c["desc"].find("پیام") >= 0 or c["id"] != "soroush", \
            "desc سروش باید «پیام» داشته باشد"
        for r in c.get("rel", []):
            assert r["id"] in ids, f"ارجاع ناموجود {r['id']} از {c['id']}"
        for p in c.get("places", []):
            assert p in valid_places, f"مکان ناموجود {p} در {c['id']}"
        for sc in c.get("storyCats", []):
            assert sc in valid_cats, f"catId نامعتبر {sc} در {c['id']}"
        # هم‌سانی category و categoryKey برای سازگاری داده و تست
        c["category"] = c["categoryKey"]
        data["characters"].append(c)
        ids.add(c["id"])
        added.append(c["id"])

    with open(SRC, "w", encoding="utf-8", newline="") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")

    # دسته‌های پایه + دسته‌های تازهٔ دانشنامهٔ پژوهشی (enemies/women/...) شمرده می‌شوند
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
