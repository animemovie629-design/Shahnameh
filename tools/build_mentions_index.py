# -*- coding: utf-8 -*-
"""ساخت assets/mentions_index.json از بستهٔ پژوهشی ذکرها (v1.2).

ورودی: بستهٔ پژوهشی کاربر (shahnameh_app_data_v2) شامل:
  - mentions_by_poem.json : ۵٬۵۳۹ ردیف ذکر (entityId, poemId, catId, catTitle, surface, count)
  - meta.json             : نقشهٔ نگاشت researchIdMap (اپ → پژوهش)
  - characters.json       : نام‌ها و آمار ذکر ۲۴۴ شخصیت پژوهش
  - locations.json        : نام‌ها و آمار ذکر ۷۵ مکان پژوهش

کاری که این اسکریپت می‌کند:
  ۱) یکدست‌سازی شناسه‌ها به شناسه‌های خود اپ (characters.json / map_places.json)
     با نگاشت معکوس researchIdMap + رفع حفرهٔ شناخته‌شدهٔ gordafarid → gurdafarid.
  ۲) تجمیع ردیف‌ها بر اساس (catId, poemId) و شمارش واریانت‌های املا.
  ۳) خروجی فشردهٔ «mentions_index.json» برای lazy-load در اپ.

خروجی به مخزن کامیت می‌شود و CI به دادهٔ خام پژوهشی نیاز ندارد.
مصرف‌کننده‌ها: صفحهٔ شخصیت (بیت‌های مرتبط) و کارت مکان در نقشه.
"""
import argparse
import json
import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# حفرهٔ شناخته‌شدهٔ نگاشت پژوهش: گُردآفرید در researchIdMap جامانده بود.
# (تاییدشده با تطبیق نرم نامی: «گردآفرید» در پژوهش = «گوردآفرید» در اپ)
ID_OVERRIDES = {
    "gordafarid": "gurdafarid",
}

# نام فارسی برای موجودیت‌هایی که فقط در ردیف‌های ذکر آمده‌اند و رکورد
# کامل در characters/locations پژوهش ندارند.
NAME_OVERRIDES = {
    "pourandokht": "پوراندخت",
    "khazarvan": "خزروان",
    "bukhara": "بخارا",
    "samarkand": "سمرقند",
    "gang_dezh": "گنج دژ",
    "yazdegerd": "یزدگرد",
    "zoroaster": "زردشت",
    "arash": "آرش",
    "ashkbus": "اشکبوس",
    "zangah": "زنگه",
    "aghriras": "اغریرث",
    "tokhwar": "توخوار",
    "bostor": "بُستور",
    "qaydafeh": "قیده‌فه",
    "gorazeh": "گراوزه",
    "kolbad": "کلباد",
}


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--research", required=True,
                    help="مسیر پوشهٔ بستهٔ پژوهشی (شامل mentions_by_poem.json و meta.json)")
    ap.add_argument("--out", default=os.path.join(REPO, "assets", "mentions_index.json"))
    args = ap.parse_args()
    res = args.research

    # --- دادهٔ اپ ---
    app_chars = load(os.path.join(REPO, "assets", "characters.json"))["characters"]
    app_ids = {c["id"] for c in app_chars}
    app_names = {c["id"]: c.get("name", c["id"]) for c in app_chars}
    try:
        places = load(os.path.join(REPO, "assets", "map_places.json"))["places"]
        place_ids = {p["id"] for p in places}
        place_names = {p["id"]: p.get("name") or p["id"] for p in places}
    except FileNotFoundError:
        place_ids, place_names = set(), {}

    # --- دادهٔ پژوهش ---
    men = load(os.path.join(res, "mentions_by_poem.json"))["mentions"]
    meta = load(os.path.join(res, "meta.json"))
    rim = meta.get("researchIdMap", {})
    res_chars = load(os.path.join(res, "characters.json"))["characters"]
    res_locs = load(os.path.join(res, "locations.json"))["locations"]
    res_names = {c["id"]: c.get("name", c["id"]) for c in res_chars}
    res_mentions = {c["id"]: (c.get("mentions") or {}) for c in res_chars}
    loc_names = {l["id"]: l.get("name", l["id"]) for l in res_locs}
    loc_mentions = {l["id"]: (l.get("mentions") or {}) for l in res_locs}

    # نگاشت معکوس: پژوهش → اپ (فقط جفت‌های واقعاً تغییرنامی)
    reverse = {v: k for k, v in rim.items() if k != v}

    def resolve(eid):
        """شناسهٔ نهایی + نوع آن. (شخصیت اپ / مکان اپ / پژوهشی بی‌معادل)"""
        if eid in ID_OVERRIDES:
            return ID_OVERRIDES[eid], "app"
        if eid in app_ids:
            return eid, "app"
        if eid in place_ids:
            return eid, "place"
        if eid in reverse:
            tgt = reverse[eid]
            if tgt in ID_OVERRIDES:
                tgt = ID_OVERRIDES[tgt]
            if tgt in app_ids:
                return tgt, "app"
            if tgt in place_ids:
                return tgt, "place"
        return eid, "research"  # بی‌معادل — با نام پژوهش نگه داشته می‌شود

    # --- تجمیع ردیف‌ها ---
    entities = {}
    cats = {}
    for row in men:
        eid = row["entityId"]
        fid, kind = resolve(eid)
        e = entities.setdefault(fid, {
            "name": "", "kind": kind, "total": 0,
            "rows": [], "rowmap": {}, "variants": {},
        })
        c, p, n = int(row["catId"]), int(row["poemId"]), int(row.get("count", 1))
        e["rowmap"][(c, p)] = e["rowmap"].get((c, p), 0) + n
        surf = (row.get("surface") or "").strip()
        if surf:
            e["variants"][surf] = e["variants"].get(surf, 0) + n
        cats.setdefault(str(c), row.get("catTitle") or "")
        e["total"] += n

    # آمار مرجع پژوهش برای موجودیت‌هایی که ردیف سطربه‌سطر ندارند
    stats = {}
    for src, kind_hint in ((res_mentions, "app"), (loc_mentions, "place")):
        for rid, m in src.items():
            if m.get("mentionCount"):
                stats[rid] = m

    unresolved = []
    skipped_stubs = []
    for rid, m in sorted(stats.items(), key=lambda kv: -kv[1].get("mentionCount", 0)):
        fid, kind = resolve(rid)
        if fid in entities:
            continue
        # حذف استاب تکراری: اگر موجودیتی از ردیف‌ها با همین (مجموع ذکر، شمار شعر)
        # از قبل هست، این رکورد آماری همان موجودیت است با شناسهٔ دیگر
        # (نمونه‌ها: chin/china_chin، gostaham/gostaham_sasanian، arjasp/arjasb)
        dup = False
        dup_fid = None
        for efid, e in entities.items():
            if e["total"] == m.get("mentionCount") and \
                    len(e["rowmap"]) == m.get("poemCount"):
                dup = True
                dup_fid = efid
                break
        if dup:
            skipped_stubs.append(f"{rid}→{dup_fid}")
            # انتقال نام فارسی از رکورد همتا وقتی موجودیت مقصد هنوز نام
            # لاتینِ پیش‌فرض دارد (نمونه: chin ← china_chin، arjasp ← arjasb)
            target = entities[dup_fid]
            if target["name"] == dup_fid or not target["name"]:
                pretty = res_names.get(rid) or loc_names.get(rid)
                if pretty:
                    target["name"] = pretty
            continue
        if fid in app_ids or fid in place_ids:
            kind = "app" if fid in app_ids else "place"
        else:
            kind = "research"
        entities[fid] = {
            "name": "", "kind": kind, "total": int(m.get("mentionCount") or 0),
            "rows": [], "rowmap": {},
            "variants": {}, "stub": True,
            "poemCount": int(m.get("poemCount") or 0),
            "catIds": [int(x) for x in (m.get("catIds") or [])],
        }
        unresolved.append(f"{rid}→{fid} ({entities[fid]['total']} ذکر)")

    # --- نهایی‌سازی ---
    mismatches = []
    ordered = {}
    for eid, e in sorted(entities.items(), key=lambda kv: -kv[1]["total"]):
        if e["name"]:
            # نام از پیش منتقل‌شده (انتقال از رکورد همتای استاب حذف‌شده)
            name = e["name"]
        elif e["kind"] == "app" and eid in app_names:
            name = app_names[eid]
        elif e["kind"] == "place" and eid in place_names:
            name = place_names[eid]
        elif eid in res_names:
            name = res_names[eid]
        elif eid in loc_names:
            name = loc_names[eid]
        elif eid in NAME_OVERRIDES:
            name = NAME_OVERRIDES[eid]
        else:
            name = eid
        rows = [{"c": c, "p": p, "n": n} for (c, p), n in e["rowmap"].items()]
        rows.sort(key=lambda r: (-r["n"], r["c"], r["p"]))
        out_e = {
            "name": name,
            "kind": e["kind"],
            "total": e["total"],
            "poems": e.get("poemCount", len(rows)),
            "rows": rows,
        }
        variants = [{"s": s, "n": n} for s, n in
                    sorted(e["variants"].items(), key=lambda kv: -kv[1])]
        if len(variants) > 1:
            out_e["variants"] = variants
        if e.get("stub") and e.get("catIds"):
            out_e["catIdsOnly"] = e["catIds"]
        # راستی‌آزمایی: جمع ردیف‌ها باید با شمار مرجع پژوهش برابر باشد
        if not e.get("stub") and rows:
            row_sum = sum(r["n"] for r in rows)
            ref_id = eid
            if ref_id not in stats:
                rev = [k for k, v in reverse.items() if v == eid]
                if rev and rev[0] in stats:
                    ref_id = rev[0]
            if ref_id in stats and stats[ref_id].get("mentionCount"):
                if row_sum != stats[ref_id]["mentionCount"]:
                    mismatches.append((eid, row_sum, stats[ref_id]["mentionCount"]))
        ordered[eid] = out_e

    total_mentions = sum(e["total"] for e in ordered.values())
    total_rows = sum(len(e["rows"]) for e in ordered.values())
    out = {
        "meta": {
            "version": meta.get("version", "1.2.0"),
            "title": "نمایهٔ ذکر نام‌ها — تطبیق دقیق توکن روی متن کامل شاهنامه",
            "source": "پژوهش اختصاصی روی ۴۹٬۶۱۰ بیت گنجور",
            "corpusCouplets": meta.get("corpusCouplets", 49610),
            "entities": len(ordered),
            "rows": total_rows,
            "mentionTotal": total_mentions,
            "idOverrides": ID_OVERRIDES,
        },
        "cats": {k: cats[k] for k in sorted(cats, key=int)},
        "entities": ordered,
    }

    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")

    kb = os.path.getsize(args.out) / 1024
    kinds = {}
    for e in ordered.values():
        kinds[e["kind"]] = kinds.get(e["kind"], 0) + 1
    print(f"mentions_index.json نوشته شد: {kb:.0f} کیلوبایت")
    print(f"موجودیت‌ها: {len(ordered)} {kinds}")
    print(f"ردیف‌ها: {total_rows} | مجموع ذکر: {total_mentions}")
    for eid, e in list(ordered.items())[:5]:
        print(f"  {eid}: {e['total']} ذکر در {e['poems']} شعر")
    if "gurdafarid" in ordered:
        print(f"رفع حفرهٔ gordafarid → gurdafarid: {ordered['gurdafarid']['total']} ذکر ✓")
    if unresolved:
        print(f"موجودیت‌های بدون ردیف (استاب واقعی از آمار پژوهش): {len(unresolved)}")
        for u in unresolved[:10]:
            print(f"   {u}")
    if skipped_stubs:
        print(f"استاب‌های تکراری حذف‌شده: {len(skipped_stubs)}")
        for s in skipped_stubs[:10]:
            print(f"   {s}")
    if mismatches:
        print(f"ناهم‌خوانی جمع ردیف با مرجع: {len(mismatches)}")
        for m in mismatches[:8]:
            print(f"   {m}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
