# -*- coding: utf-8 -*-
"""
build_dehkhoda_dict.py — لایهٔ لغت‌نامه دهخدا برای شاهنامه
=====================================================================
این اسکریپت بعد از fetch_shahnameh.py در CI اجرا می‌شود و واژه‌نامهٔ
آفلاین اپ را با لایهٔ «لغت‌نامه دهخدا» (دیتاست SQLite آزاد) غنی می‌کند.

منبع داده: github.com/M-Rajabi-dev/persian-dictionaries-sqlite (رلیز رسمی)
  جدول: words(id, word, meaning) — ۳۱۲٬۵۰۷ مدخل

لایه‌بندی نهایی واژه‌نامه:
  ۱) مدخل‌های دستی شاهنامه‌ای داخل fetch_shahnameh.py (اولویت مطلق)
  ۲) معانی دهخدا برای واژگان واقعی متن شاهنامه
  ۳) معانی فرهنگ معین (خروجی fetch_shahnameh.py) برای بقیهٔ واژه‌ها

هماهنگی دو مسیر CI: توابع سنگین (پاک‌سازی HTML، انتخاب بهترین مدخل،
دانلود با کنترل sha256، استخراج واژگان متن) مستقیماً از fetch_shahnameh.py
import می‌شوند — تا منطق ادغام فقط یک نسخه داشته باشد و دو مسیر هرگز
از هم جدا نشوند.

هر خطا فقط باعث می‌شود این لایه رد شود و واژه‌نامهٔ معین سر جایش بماند؛
بیلد CI هرگز به خاطر این اسکریپت نمی‌شکند.
"""
import ast
import json
import re
import sqlite3
import time

from fetch_shahnameh import (
    DEHKHODA_MAXLEN,
    build_shahnameh_vocab,
    download_dehkhoda,
    pick_dehkhoda_meaning,
)

MAXLEN = DEHKHODA_MAXLEN
DB_PATH = "/tmp/dehkhoda.sqlite"  # پیش‌فرض download_dehkhoda()


def extract_curated():
    """استخراج مدخل‌های دستی شاهنامه‌ای از سورس fetch_shahnameh.py."""
    src = open("fetch_shahnameh.py", encoding="utf-8").read()
    m = re.search(r"def build_dictionary\(\):.*?dictionary = (\{.*?\n    \})\n", src, re.S)
    if not m:
        raise RuntimeError("curated glossary not found in fetch_shahnameh.py")
    return ast.literal_eval(m.group(1))


def main():
    t0 = time.time()
    print("== Dehkhoda layer for Shahnameh dictionary ==")

    curated = extract_curated()
    cur_dict = json.load(open("assets/dictionary.json", encoding="utf-8"))
    vocab = build_shahnameh_vocab()
    print(f"curated: {len(curated)} | current dictionary: {len(cur_dict)} | "
          f"shahnameh vocab: {len(vocab)} unique words")

    if not download_dehkhoda(DB_PATH):
        print("Dehkhoda dataset unavailable — keeping current dictionary untouched.")
        return

    con = sqlite3.connect(DB_PATH)
    deh = {}
    for w, c in vocab:
        if w in curated:
            continue
        rows = [r[0] for r in con.execute(
            "SELECT meaning FROM words WHERE word = ?", (w,)).fetchall()]
        if not rows:
            rows = [r[0] for r in con.execute(
                "SELECT meaning FROM words WHERE word = ?",
                (w.replace("\u200c", ""),)).fetchall()]
        if rows:
            ref = curated.get(w) or cur_dict.get(w)
            m = pick_dehkhoda_meaning(rows, maxlen=MAXLEN, ref_meaning=ref,
                                      allow_proper=(c >= 4 and len(w) >= 4))
            if m:
                deh[w] = m
    con.close()
    print(f"Dehkhoda meanings matched: {len(deh)} "
          f"({time.time() - t0:.0f}s total)")

    final = {}
    final.update(curated)
    for w, _ in vocab:
        if w in final:
            continue
        if w in deh:
            final[w] = deh[w]
    for w, m in cur_dict.items():
        if w not in final:
            final[w] = m

    with open("assets/dictionary.json", "w", encoding="utf-8") as f:
        json.dump(final, f, ensure_ascii=False)
    size = len(open("assets/dictionary.json", "rb").read())
    print(f"Dictionary upgraded: {len(final)} entries, {size / 1e6:.2f} MB "
          f"(dehkhoda layer: {len(deh)})")


if __name__ == "__main__":
    main()
