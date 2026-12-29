#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""افزودن شناسهٔ ثابت گنجور (cats) به ارجاع‌های داستانی مکان‌های نقشه.

هر عضو «stories» از رشتهٔ ساده به شیء {"t": عنوان توصیفی, "cats": [catId]} تبدیل
می‌شود؛ اسکیمای قدیمی هم انتزامی پشتیبانی می‌شود. شناسه‌ها از فهرست واقعی فرزندان
دستهٔ ۳۳ گنجور گرفته شده‌اند (api.ganjoor.net/api/ganjoor/cat/33).

دو منشأ ارجاع:
- ۱۶ مکان دست‌ساز قدیمی: نگاشت دستیِ از پیش اعتبارسنجی‌شده (LEGACY_MAPPING)
  با عناوین توصیفیِ اختصاصی خود اپ.
- مکان‌های بستهٔ پژوهشی (research_v2): عناوین داستان‌شان عیناً عنوان بخش‌های
  گنجور است و با TITLE_TO_CAT نرمال‌سازی‌شده گره می‌خورند؛ مکان‌های بدون
  هیچ ذکری در شاهنامه هم مجازند (ارجاع خالی، بدون لینک داستان).
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "map_places.json")

# نگاشت دستی قدیمی: شناسهٔ مکان → [catId برای هر عنوان به ترتیب موجود در فایل]
# 45=کیقباد، 46=کیکاووس/مازندران (هفت‌خوان)، 41=منوچهر (ولادت رستم)
LEGACY_MAPPING = {
    "iranvij": [35, 36, 38],
    "alborz": [41, 41, 45],
    "damavand": [40, 40],
    "mazandaran_myth": [46, 46],
    "zabolestan": [41, 41, 62],
    "kabolestan": [41, 62],
    "samangan": [48, 48],
    "jayhoon": [41, 49, 50],
    "siyavashgerd": [49, 49, 57],
    "hamoun": [45, 62],
    "balkh": [58, 59, 59],
    "toos": [55, 34],
    "estakhr": [38, 66, 69],
    "ray": [88, 88],
    "tisfoon": [86, 86, 88],
    "jondishapur": [77, 77],
}

# جدول عنوان بخش → شناسهٔ ثابت گنجور؛ فرزندان دستهٔ ۳۳ گنجور، کامل تا ۹۶
TITLE_TO_CAT = {
    "آغاز کتاب": 34,
    "کیومرث": 35,
    "هوشنگ": 36,
    "طهمورث": 37,
    "جمشید": 38,
    "ضحاک": 39,
    "فریدون": 40,
    "منوچهر": 41,
    "پادشاهی نوذر": 42,
    "پادشاهی زوطهماسپ": 43,
    "پادشاهی گرشاسپ": 44,
    "کیقباد": 45,
    "پادشاهی کی‌کاووس و رفتن او به مازندران": 46,
    "رزم کاووس با شاه هاماوران": 47,
    "سهراب": 48,
    "داستان سیاوش": 49,
    "پادشاهی کیخسرو شصت سال بود": 50,
    "گفتار اندر داستان فرود سیاوش": 51,
    "داستان کاموس کشانی": 52,
    "داستان خاقان چین": 53,
    "داستان اکوان دیو": 54,
    "داستان بیژن و منیژه": 55,
    "داستان دوازده رخ": 56,
    "جنگ بزرگ کیخسرو با افراسیاب": 57,
    "پادشاهی لهراسپ": 58,
    "پادشاهی گشتاسپ صد و بیست سال بود": 59,
    "داستان هفتخوان اسفندیار": 60,
    "داستان رستم و اسفندیار": 61,
    "داستان رستم و شغاد": 62,
    "پادشاهی بهمن اسفندیار صد و دوازده سال بود": 63,
    "پادشاهی همای چهرزاد سی و دو سال بود": 64,
    "پادشاهی داراب دوازده سال بود": 65,
    "پادشاهی دارای داراب چهارده سال بود": 66,
    "پادشاهی اسکندر": 67,
    "پادشاهی اشکانیان": 68,
    "پادشاهی اردشیر": 69,
    "پادشاهی شاپور پسر اردشیر سی و یک سال بود": 70,
    "پادشاهی اورمزد": 71,
    "پادشاهی بهرام اورمزد": 72,
    "پادشاهی بهرام نوزده سال بود": 73,
    "پادشاهی بهرام بهرامیان": 74,
    "پادشاهی نرسی بهرام": 75,
    "پادشاهی اورمزد نرسی": 76,
    "پادشاهی شاپور ذوالاکتاف": 77,
    "پادشاهی اردشیر نکوکار": 79,
    "پادشاهی شاپور سوم": 80,
    "پادشاهی بهرام شاپور": 81,
    "پادشاهی یزدگرد بزه‌گر": 82,
    "پادشاهی بهرام گور": 83,
    "پادشاهی یزدگرد هجده سال بود": 84,
    "پادشاهی قباد چهل و سه سال بود": 85,
    "پادشاهی کسری نوشین روان چهل و هشت سال بود": 86,
    "پادشاهی هرمزد دوازده سال بود": 87,
    "پادشاهی خسرو پرویز": 88,
    "پادشاهی شیرویه": 89,
    "پادشاهی اردشیر شیروی": 90,
    "پادشاهی فرایین": 92,
    "پادشاهی پوران دخت": 93,
    "پادشاهی آزرم دخت": 94,
    "پادشاهی فرخ زاد": 95,
    "پادشاهی یزدگرد": 96,
}


def _norm(title: str) -> str:
    """نرمال‌سازی عنوان: حذف نیم‌فاصله، یکدست‌سازی ی/ک عربی، فشرده‌سازی فاصله."""
    t = str(title)
    t = t.replace("\u200c", " ").replace("\u200f", " ").replace("\u200e", " ")
    t = t.replace("\u064a", "\u06cc").replace("\u0643", "\u06a9")
    return " ".join(t.split())


_NORM_TITLE_TO_CAT = {_norm(k): v for k, v in TITLE_TO_CAT.items()}
VALID_GANJOOR_IDS = set(TITLE_TO_CAT.values())


def cats_for_place(place) -> list:
    """شناسه‌های گنجور یک مکان به ترتیب عناوین آن.

    مکان‌های قدیمی از نگاشت دستی، بقیه از جدول عنوان→شناسهٔ گنجور.
    """
    pid = place["id"]
    raw_stories = place.get("stories") or []
    if pid in LEGACY_MAPPING:
        cats = LEGACY_MAPPING[pid]
        if len(cats) != len(raw_stories):
            raise SystemExit(
                f"{pid}: تعداد نگاشت ({len(cats)}) با عناوین "
                f"({len(raw_stories)}) یکی نیست")
        return cats
    cats = []
    for item in raw_stories:
        title = item.get("t", "") if isinstance(item, dict) else str(item)
        cat = _NORM_TITLE_TO_CAT.get(_norm(title))
        if cat is None:
            raise SystemExit(f"{pid}: عنوان «{title}» در جدول گنجور نیست")
        cats.append(cat)
    return cats


def main() -> None:
    with open(SRC, "r", encoding="utf-8") as f:
        data = json.load(f)

    used = set()
    for place in data["places"]:
        pid = place["id"]
        raw_stories = place.get("stories") or []
        cats = cats_for_place(place)
        refs = []
        for i, item in enumerate(raw_stories):
            cat = cats[i]
            if cat not in VALID_GANJOOR_IDS:
                raise SystemExit(f"{pid}: catId نامعتبر {cat} در جایگاه {i}")
            if isinstance(item, dict):
                # idempotent: ارجاع شیءای موجود فقط با شناسهٔ درست هم‌سان می‌شود
                item.setdefault("t", "")
                item["cats"] = [cat]
                title = item["t"]
            else:
                title = str(item)
                item = {"t": title, "cats": [cat]}
            refs.append(item)
            used.add(cat)
        place["stories"] = refs
        place["storyCats"] = sorted(set(cats))
        if refs:
            print(f"{pid}: {list(zip([r['t'] for r in refs], cats))}")
        else:
            print(f"{pid}: بدون ذکر در شاهنامه — بدون ارجاع داستانی (مجاز)")

    unknown = used - VALID_GANJOOR_IDS
    if unknown:
        raise SystemExit(f"شناسه‌های بیرون از فهرست گنجور: {unknown}")

    with open(SRC, "w", encoding="utf-8", newline="") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"OK — {len(used)} دستهٔ گنجور به نقشه گره خورد.")


if __name__ == "__main__":
    main()
