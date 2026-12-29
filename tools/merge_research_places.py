# -*- coding: utf-8 -*-
"""ادغام مکان‌های پژوهشی (locations.json) در assets/map_places.json.

نقشهٔ اپ از نسخهٔ اطلس جغرافیایی (flutter_map با lat/lng واقعی) استفاده می‌کند،
بنابراین مکان‌های پژوهش با مختصات WGS84 مستقیماً قابل افزودن‌اند.

قواعد:
  - ۱۶ مکان دست‌ساز فعلی دست‌نخورده می‌مانند (حتی idهای مشترک).
  - مکان‌های پژوهشی که idشان در نقشه نیست اضافه می‌شوند (۶۶ مورد).
  - لایهٔ دوره از متن era پژوهش استخراج می‌شود:
      پیشدادی → mythological | ساسانی → historical | بقیه → heroic
  - storyCats هر مکان از ردیف‌های ذکر همان مکان (mentions_by_poem) غنی می‌شود
    تا دکمهٔ «داستان‌های مرتبط» در کارت نقشه بی‌درنگ کار کند.
  - x/y قدیمی فقط برای سازگاری است؛ با برازش خطی روی ۱۶ مکان موجود تقریب زده
    می‌شود و نقش نمایشی دارد.
"""
import argparse
import json
import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

TYPE_LABELS = {
    "city_region": "شهر و سرزمین",
    "fortress": "دژ و قلعه",
    "mountain": "کوه",
    "river_sea": "رود و دریا",
    "battlefield": "میدان نبرد",
}

LAYER_LABELS = {
    "mythological": ("دوره اساطیری", "اساطیری"),
    "heroic": ("دوره پهلوانی", "پهلوانی"),
    "historical": ("دوره تاریخی", "تاریخی"),
}

# تکمیل شرح‌های خیلی کوتاه پژوهش با افزودنی جغرافیایی دقیق —
# فقط برای خوانایی کارت نقشه؛ محتوای پژوهشی دست‌نخورده می‌ماند.
DESC_EXTENSIONS = {
    "babel": "بابل تاریخی در بین‌النهرین (عراق کنونی).",
    "bishapur": "خرابه‌های آن نزدیک کازرون امروزی در استان فارس.",
    "jahrom": "جهرم کنونی در جنوب استان فارس.",
    "samarqand": "سمرقند کنونی در ازبکستان، بر راه ابریشم.",
}


def layer_of(era: str) -> str:
    e = era or ""
    if "پیشدادی" in e:
        return "mythological"
    if "ساسانی" in e:
        return "historical"
    return "heroic"


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def fit_xy(places):
    """برازش خطی ساده lng→x و lat→y روی مکان‌های موجود (سازگاری قدیمی)."""
    pts = [p for p in places if p.get("lat") and p.get("lng")
           and p.get("x") is not None and p.get("y") is not None]
    if len(pts) < 2:
        return lambda lat, lng: (0.5, 0.5)

    def fit(values, keys):
        xs = [p[keys[0]] for p in pts]
        ys = [p[keys[1]] for p in pts]
        n = len(xs)
        mx, my = sum(xs) / n, sum(ys) / n
        num = sum((xs[i] - mx) * (ys[i] - my) for i in range(n))
        den = sum((xs[i] - mx) ** 2 for i in range(n))
        a = num / den if den else 0.0
        return my - a * mx, a  # b, a  →  y = a * x + b

    bx, ax = fit(None, ("lng", "x"))
    by, ay = fit(None, ("lat", "y"))
    return lambda lat, lng: (ax * lng + bx, ay * lat + by)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--research", required=True,
                    help="مسیر پوشهٔ بستهٔ پژوهشی (شامل locations.json و mentions_by_poem.json)")
    ap.add_argument("--map", default=os.path.join(REPO, "assets", "map_places.json"))
    args = ap.parse_args()

    mp = load(args.map)
    existing = {p["id"]: p for p in mp["places"]}
    res = args.research
    locs = load(os.path.join(res, "locations.json"))["locations"]
    men = load(os.path.join(res, "mentions_by_poem.json"))["mentions"]

    # ردیف‌های ذکر به تفکیک موجودیت — برای غنی‌سازی storyCats
    rows_by_ent = {}
    for r in men:
        rows_by_ent.setdefault(r["entityId"], set()).add(int(r["catId"]))
    cat_only = {}
    for l in locs:
        m = l.get("mentions") or {}
        if m.get("catIds"):
            cat_only[l["id"]] = {int(x) for x in m["catIds"]}

    xy = fit_xy(mp["places"])
    added, skipped = [], []

    # شناسه‌ها و عنوان داستان‌های واقعی اپ — برای پیوند دقیق ارجاع‌ها
    story_cats, story_titles = set(), {}
    try:
        sh = load(os.path.join(REPO, "assets", "shahnameh.json"))
        story_cats = {s["catId"] for s in sh}
        story_titles = {s["catId"]: s.get("title") or "" for s in sh}
    except (FileNotFoundError, json.JSONDecodeError):
        print("هشدار: assets/shahnameh.json نیست؛ پیوند داستان‌ها فقط از ذکرها")

    source_fa = {"part3": "پژوهش بخش ۳", "part4": "پژوهش بخش ۴",
                 "mine_v2": "پژوهش مستقل نسخهٔ ۲"}
    for l in locs:
        lid = l["id"]
        if lid in existing:
            skipped.append(lid)
            continue
        layer = layer_of(l.get("era", ""))
        era_label, cat = LAYER_LABELS[layer]
        name = l.get("name") or lid
        title = name.split(" (")[0].strip()
        desc = l.get("description", "")
        extra = DESC_EXTENSIONS.get(lid)
        if extra and len(desc) < 30:
            desc = f"{desc} {extra}"
        # پیوند داستان: فقط catIdهایی که واقعاً به یک داستان اپ می‌رسند
        scats = sorted((rows_by_ent.get(lid, set()) | cat_only.get(lid, set()))
                       & story_cats)
        stories = [{"t": story_titles.get(c, ""), "cats": [c]} for c in scats]
        x, y = xy(l.get("lat", 0.0), l.get("lng", 0.0))
        x = min(max(x, 0.02), 0.98)
        y = min(max(y, 0.02), 0.98)
        src = l.get("source", "")
        place = {
            "id": lid,
            "name": name,
            "title": title,
            "subtitle": TYPE_LABELS.get(l.get("type", ""), "مکان شاهنامه"),
            "era": layer,
            "category": cat,
            "eraLabel": era_label,
            "x": round(x, 3),
            "y": round(y, 3),
            "lat": l.get("lat", 0.0),
            "lng": l.get("lng", 0.0),
            "modernLocation": "",
            "description": desc,
            "scholarNote":
                "مکان‌یابی و شرح بر پایهٔ بستهٔ پژوهشی ذکر شاهنامه (v2)"
                f" — منبع: {source_fa.get(src, src or 'پژوهش اختصاصی')}.",
            "characters": [],
            "stories": stories,
            "storyCats": scats,
            "source": "research_v2",
        }
        mp["places"].append(place)
        added.append(lid)

    # راستی‌آزمایی
    ids = [p["id"] for p in mp["places"]]
    assert len(ids) == len(set(ids)), "id تکراری در مکان‌ها!"
    for p in mp["places"]:
        assert isinstance(p.get("lat"), (int, float)), f"lat خراب: {p['id']}"
        assert p["era"] in LAYER_LABELS, f"era ناشناخته: {p['id']} {p['era']}"
    with open(args.map, "w", encoding="utf-8", newline="\n") as f:
        json.dump(mp, f, ensure_ascii=False, indent=1)
        f.write("\n")

    print(f"map_places.json: {len(existing)} → {len(mp['places'])} مکان "
          f"(+{len(added)} از پژوهش)")
    layers = {}
    for p in mp["places"]:
        layers[p["era"]] = layers.get(p["era"], 0) + 1
    print("لایه‌ها:", layers)
    with_scats = sum(1 for p in mp["places"] if p.get("storyCats"))
    print(f"مکان‌های دارای storyCats: {with_scats}")
    if skipped:
        print(f"مشترک با نقشه (دست‌نخورده): {len(skipped)} → {skipped}")
    new_scats = sum(1 for a in added
                    if next(p for p in mp["places"] if p["id"] == a)["storyCats"])
    print(f"از مکان‌های تازه، دارای داستان مرتبط: {new_scats}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
